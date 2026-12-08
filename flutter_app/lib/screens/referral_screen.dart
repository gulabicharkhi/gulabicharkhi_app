import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../services/referral_service.dart';
import '../widgets/hub_widgets.dart';
import '../utils/app_theme.dart';

// ═══════════════════════════════════════════════════════════════════════════
// Menu > Refer & Earn
//   Share my code -> friend joins with it -> I get points, friend gets welcome points.
//   1 point = Rs 1 discount in the shop (use them on the checkout page).
// ═══════════════════════════════════════════════════════════════════════════

class ReferralScreen extends StatefulWidget {
  const ReferralScreen({super.key});
  @override
  State<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends State<ReferralScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _d = {};
  final _codeCtrl = TextEditingController();
  bool _applying = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final res = await ReferralService.me();
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res['success'] == true) {
        _error = null;
        _d = res;
      } else {
        _error = (res['message'] ?? 'Could not load').toString();
      }
    });
  }

  String get _code => (_d['code'] ?? '').toString();
  int get _points => (_d['points'] as num?)?.toInt() ?? 0;
  Map<String, dynamic> get _cfg => _asMap(_d['config']);
  int get _refReward => (_cfg['referrerReward'] as num?)?.toInt() ?? 50;
  int get _newBonus => (_cfg['newUserBonus'] as num?)?.toInt() ?? 25;
  int get _maxPct => (_cfg['maxRedeemPercent'] as num?)?.toInt() ?? ReferralConfig.maxRedeemPercent;

  static Map<String, dynamic> _asMap(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

  void _copy() {
    Clipboard.setData(ClipboardData(text: _code));
    Hub.toast(context, 'Code copied');
  }

  void _share() {
    final text = (_d['shareText'] ?? 'Join me on Gulabi Charkhi! Use my referral code $_code').toString();
    Share.share(text);
  }

  Future<void> _apply() async {
    final code = _codeCtrl.text.trim();
    if (code.isEmpty || _applying) return;
    FocusScope.of(context).unfocus();
    setState(() => _applying = true);
    final res = await ReferralService.apply(code);
    if (!mounted) return;
    setState(() => _applying = false);
    if (res['success'] == true) {
      _codeCtrl.clear();
      Hub.toast(context, (res['message'] ?? 'Code applied').toString());
      _load();
    } else {
      Hub.toast(context, (res['message'] ?? 'Could not apply the code').toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return HubScaffold(
      title: 'Refer & Earn',
      subtitle: 'Invite friends, get shop discounts',
      body: HubState(
        loading: _loading,
        error: _error,
        empty: false,
        emptyText: '',
        emptyIcon: Icons.card_giftcard_rounded,
        onRetry: _load,
        child: RefreshIndicator(
          color: Hub.pink,
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
            children: [
              _codeCard(),
              const SizedBox(height: 14),
              _statsRow(),
              const SizedBox(height: 14),
              if (_d['canApplyCode'] == true) ...[
                _applyCard(),
                const SizedBox(height: 14),
              ],
              _howItWorks(),
              const SizedBox(height: 14),
              _history(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _codeCard() => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Hub.pink, Hub.purple], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          boxShadow: [BoxShadow(color: Hub.pink.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 6))],
        ),
        child: Column(children: [
          const Text('Your referral code', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 13)),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: _copy,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: const BorderRadius.all(Radius.circular(12))),
              child: Text(_code, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 4)),
            ),
          ),
          const SizedBox(height: 6),
          Text('Friend gets $_newBonus points  •  You get $_refReward points',
              textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white70),
                  minimumSize: const Size.fromHeight(46),
                  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
                ),
                onPressed: _copy,
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('Copy', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppPal.card,
                  foregroundColor: Hub.pink,
                  minimumSize: const Size.fromHeight(46),
                  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
                ),
                onPressed: _share,
                icon: const Icon(Icons.share_rounded, size: 18),
                label: const Text('Share', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
          ]),
        ]),
      );

  Widget _stat(String value, String label, IconData icon) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: Hub.card(),
          child: Column(children: [
            Icon(icon, color: Hub.pink, size: 22),
            const SizedBox(height: 6),
            Text(value, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Hub.dark)),
            const SizedBox(height: 2),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Hub.grey, fontWeight: FontWeight.w700)),
          ]),
        ),
      );

  Widget _statsRow() => Row(children: [
        _stat('$_points', 'Points (₹$_points)', Icons.stars_rounded),
        const SizedBox(width: 10),
        _stat('${(_d['invited'] as num?)?.toInt() ?? 0}', 'Friends joined', Icons.group_add_rounded),
        const SizedBox(width: 10),
        _stat('${(_d['totalEarned'] as num?)?.toInt() ?? 0}', 'Total earned', Icons.emoji_events_rounded),
      ]);

  Widget _applyCard() => Container(
        padding: const EdgeInsets.all(14),
        decoration: Hub.card(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Have a friend\'s code?', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 2),
          Text('Enter it now and get $_newBonus points.', style: const TextStyle(color: Hub.grey, fontSize: 12.5)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _codeCtrl,
                textCapitalization: TextCapitalization.characters,
                maxLength: 12,
                decoration: Hub.field('Referral code', hint: 'e.g. GCAB12CD', icon: Icons.card_giftcard_rounded).copyWith(counterText: ''),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              height: 54,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Hub.pink,
                  foregroundColor: Colors.white,
                  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
                ),
                onPressed: _applying ? null : _apply,
                child: _applying
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Apply', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
          ]),
        ]),
      );

  Widget _step(String n, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: Hub.pink, shape: BoxShape.circle),
            child: Text(n, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(fontSize: 13.5, height: 1.4, color: AppPal.textSub))),
        ]),
      );

  Widget _howItWorks() => Container(
        padding: const EdgeInsets.all(16),
        decoration: Hub.card(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('How it works', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          const SizedBox(height: 12),
          _step('1', 'Share your code with friends who are not on Gulabi Charkhi yet.'),
          _step('2', 'They enter it while registering (or within 7 days after) and verify their email.'),
          _step('3', 'You get $_refReward points, and your friend gets $_newBonus points.'),
          _step('4', '1 point = ₹1. Use points at shop checkout to pay up to $_maxPct% of the cart value.'),
        ]),
      );

  Widget _history() {
    final list = (_d['history'] is List)
        ? (_d['history'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: Hub.card(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Points history', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 8),
        if (list.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Text('No points yet. Share your code to start earning!', style: TextStyle(color: Hub.grey)),
          ),
        for (final h in list)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text((h['note'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  Text(Hub.dateTime(h['createdAt']), style: const TextStyle(color: Hub.grey, fontSize: 11.5)),
                ]),
              ),
              Text(
                '${((h['points'] as num?) ?? 0) > 0 ? '+' : ''}${(h['points'] as num?)?.toInt() ?? 0}',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: ((h['points'] as num?) ?? 0) > 0 ? const Color(0xFF16A34A) : const Color(0xFFEF4444),
                ),
              ),
            ]),
          ),
      ]),
    );
  }
}
