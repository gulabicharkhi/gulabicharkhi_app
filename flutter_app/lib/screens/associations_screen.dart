import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../services/association_service.dart';
import '../widgets/team_widgets.dart';
import '../widgets/match_card.dart' show MatchFmt;

/// Associations tab: YOUR STANDING + AFFILIATED ASSOCIATIONS + TOURNAMENTS + RULE BOOK
/// Data: GET /api/associations/page/home and /tournaments/all
class AssociationsScreen extends StatefulWidget {
  final double bottomPadding;
  const AssociationsScreen({super.key, this.bottomPadding = 24});

  @override
  State<AssociationsScreen> createState() => _AssociationsScreenState();
}

class _AssociationsScreenState extends State<AssociationsScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _standing = {};
  List<Map<String, dynamic>> _assocs = [];
  List<Map<String, dynamic>> _rules = [];
  List<Map<String, dynamic>> _tournaments = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    final res = await Future.wait([AssociationService.home(), AssociationService.tournaments()]);
    if (!mounted) return;
    final home = res[0], tour = res[1];
    setState(() {
      _loading = false;
      if (home['success'] == true) {
        _standing = home['myStanding'] is Map ? Map<String, dynamic>.from(home['myStanding']) : {};
        _assocs = AssociationService.asList(home['associations']);
        _rules = AssociationService.asList(home['ruleBook']);
        _error = null;
      } else {
        _error = (home['message'] ?? 'Could not load associations').toString();
      }
      if (tour['success'] == true) _tournaments = AssociationService.asList(tour['tournaments']);
    });
  }

  Future<void> _registerTournament(Map<String, dynamic> t) async {
    final res = await AssociationService.registerTournament(t['id'].toString());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: res['success'] == true ? AppPal.text : AppColors.error,
      content: Text((res['message'] ?? (res['success'] == true ? 'Registered' : 'Failed')).toString()),
    ));
    if (res['success'] == true) _load(silent: true);
  }

  Future<void> _becomeMember(Map<String, dynamic> a) async {
    final name = TextEditingController(text: (_standing['name'] ?? '').toString());
    final phone = TextEditingController();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          decoration: BoxDecoration(
            color: AppPal.card,
            borderRadius: const BorderRadius.all(Radius.circular(16)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Join ${a['name']}',
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text('You get a Federation ID once the association approves you.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textGrey)),
              const SizedBox(height: 16),
              TextField(controller: name, decoration: const InputDecoration(hintText: 'Full name')),
              const SizedBox(height: 10),
              TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(hintText: 'Phone number')),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: () => Navigator.pop(ctx, true),
                child: Container(
                  height: 50,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(colors: kTeamHeaderColors),
                    borderRadius: BorderRadius.all(Radius.circular(14)),
                  ),
                  child: const Text('Submit request',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final res = await AssociationService.becomeMember(
      a['id'].toString(),
      fullName: name.text.trim(),
      phone: phone.text.trim(),
      city: (a['city'] ?? '').toString(),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: res['success'] == true ? AppPal.text : AppColors.error,
      content: Text((res['message'] ?? 'Done').toString()),
    ));
    if (res['success'] == true) _load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kTeamPageBg,
      body: Stack(
        children: [
          DefaultTextStyle.merge(
            style: TextStyle(color: AppPal.text),
            child: Column(
            children: [
              const GradientHeader(
                title: 'Associations',
                subtitle: 'Federations, tournaments & rules',
                showBack: false,
              ),
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.primaryPink,
                  onRefresh: () => _load(silent: true),
                  child: _loading
                      ? ListView(children: const [
                          SizedBox(height: 160),
                          Center(child: CircularProgressIndicator(color: AppColors.primaryPink)),
                        ])
                      : _error != null && _assocs.isEmpty
                          ? ListView(padding: const EdgeInsets.all(30), children: [
                              const SizedBox(height: 80),
                              Text(_error!,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: AppPal.muted, fontSize: 14)),
                              TextButton(
                                  onPressed: _load,
                                  child: const Text('Retry', style: TextStyle(color: AppColors.primaryPink))),
                            ])
                          : ListView(
                              padding: EdgeInsets.fromLTRB(16, 8, 16, widget.bottomPadding),
                              children: [
                                _standingCard(),
                                const SectionLabel('Affiliated associations'),
                                if (_assocs.isEmpty) _empty('No associations added yet'),
                                ..._assocs.map(_assocTile),
                                const SectionLabel('Sanctioned tournaments'),
                                if (_tournaments.isEmpty) _empty('No tournaments scheduled'),
                                ..._tournaments.map(_tournamentTile),
                                const SectionLabel('Official rule book'),
                                ..._rules.map(_ruleTile),
                              ],
                            ),
                ),
              ),
            ],
          ),
          ),
          // ── Coming Soon overlay ──────────────────────────────────
          Positioned.fill(
            child: Container(
              color: Colors.black.withValues(alpha: 0.55),
              child: Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 32),
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
                  decoration: BoxDecoration(
                    color: AppPal.card,
                    borderRadius: const BorderRadius.all(Radius.circular(16)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 30,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 72, height: 72,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFFDD7BDF), Color(0xFFB3BFFF)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.all(Radius.circular(14)),
                        ),
                        child: const Icon(Icons.rocket_launch_rounded,
                            color: Colors.white, size: 36),
                      ),
                      const SizedBox(height: 20),
                      Text('Coming Soon',
                          style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              color: AppPal.text)),
                      const SizedBox(height: 10),
                      const Text(
                        'Associations',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF333333)),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Official federations, certified tournaments & rule books will be listed here soon.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 13.5,
                            color: Color(0xFF888888),
                            height: 1.4),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppPal.tint,
                          borderRadius: const BorderRadius.all(Radius.circular(12)),
                        ),
                        child: const Text(
                          '🪁  Stay tuned!',
                          style: TextStyle(
                              color: Color(0xFFDD7BDF),
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty(String t) => Container(
        padding: const EdgeInsets.all(18),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.all(Radius.circular(16))),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.primaryPurple),
            const SizedBox(width: 8),
            Flexible(
              child: Text(t,
                  style: TextStyle(
                      color: AppPal.muted, fontSize: 13.5, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );

  Widget _standingCard() {
    final registered = _standing['isRegistered'] == true;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [Color(0xFFB3BFFF), Color(0xFFDD7BDF)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: const BorderRadius.all(Radius.circular(20)),
        boxShadow: [BoxShadow(color: AppColors.primaryPink.withValues(alpha: 0.25), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: const BorderRadius.all(Radius.circular(15))),
            child: const Icon(Icons.verified_user_rounded, color: Colors.white, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('YOUR STANDING',
                    style: TextStyle(color: Colors.white70, fontSize: 10.5, letterSpacing: 1, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text((_standing['name'] ?? 'Player').toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                Text(
                  registered
                      ? 'Federation ID: ${_standing['federationId']}'
                      : 'Not registered with a federation yet',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _assocTile(Map<String, dynamic> a) {
    final loc = [a['city'], a['state']].where((e) => (e ?? '').toString().isNotEmpty).join(', ');
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppPal.card,
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: AppPal.tintPurple, borderRadius: const BorderRadius.all(Radius.circular(13))),
            child: const Icon(Icons.account_balance_rounded, color: Color(0xFFB3BFFF)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text((a['name'] ?? '').toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppPal.text)),
                if (loc.isNotEmpty)
                  Text(loc, style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
                const SizedBox(height: 3),
                Text('${a['memberCount'] ?? 0} members • ${a['sanctionedEvents'] ?? 0} events',
                    style: TextStyle(fontSize: 11.5, color: AppPal.muted)),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => _becomeMember(a),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: AppPal.tint, borderRadius: const BorderRadius.all(Radius.circular(12))),
              child: const Text('Join',
                  style: TextStyle(color: AppColors.primaryPink, fontWeight: FontWeight.w800, fontSize: 12.5)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tournamentTile(Map<String, dynamic> t) {
    final status = (t['registrationStatus'] ?? '').toString();
    final open = status == 'registrations_open';
    final label = {
      'registrations_open': 'Open',
      'invite_only': 'Invite only',
      'waitlist': 'Waitlist',
      'closed': 'Closed',
    }[status] ?? status;
    final color = open ? const Color(0xFF16A34A) : const Color(0xFFD97706);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.all(Radius.circular(16))),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 52,
            decoration: BoxDecoration(color: AppPal.tint, borderRadius: const BorderRadius.all(Radius.circular(16))),
            child: const Icon(Icons.emoji_events_rounded, color: AppColors.primaryPink),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text((t['title'] ?? '').toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14.5, fontWeight: FontWeight.w800, color: AppPal.text)),
                Text(
                  [MatchFmt.when(t['date']), (t['venue'] ?? '').toString()]
                      .where((e) => e.isNotEmpty)
                      .join(' • '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
                ),
                const SizedBox(height: 4),
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12), borderRadius: const BorderRadius.all(Radius.circular(8))),
                    child: Text(label,
                        style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 8),
                  Text('${t['registeredCount'] ?? 0} teams',
                      style: TextStyle(fontSize: 11.5, color: AppPal.muted)),
                ]),
              ],
            ),
          ),
          if (open)
            GestureDetector(
              onTap: () => _registerTournament(t),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(colors: kTeamHeaderColors),
                  borderRadius: BorderRadius.all(Radius.circular(14)),
                ),
                child: const Text('Register',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _ruleTile(Map<String, dynamic> r) {
    final content = (r['content'] ?? '').toString();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.all(Radius.circular(16))),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          iconColor: AppColors.primaryPink,
          textColor: AppPal.text,
          collapsedTextColor: AppPal.text,
          collapsedIconColor: AppColors.textGrey,
          tilePadding: const EdgeInsets.symmetric(horizontal: 14),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          leading: const Icon(Icons.menu_book_rounded, color: AppColors.primaryPurple, size: 20),
          title: Text((r['title'] ?? '').toString(),
              style: TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w700, color: AppPal.text)),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                content.isEmpty ? 'Rules will be published by the association soon.' : content,
                style: const TextStyle(fontSize: 13.5, height: 1.5, color: Color(0xFF4B4453)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
