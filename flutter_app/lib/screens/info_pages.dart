import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/hub_service.dart';
import '../services/page_content_service.dart';
import '../widgets/hub_widgets.dart';
import 'page_editor_screen.dart';
import '../utils/app_theme.dart';

// ═══════════════════════════════════════════════════════════════════════════
// Information pages of the Menu.
// The TEXT of Rules, Scoring Rules, Getting Started and Insurance comes from the
// database (GET /api/hub/pages/:key). Admins edit it with the pencil button on
// each page - no app rebuild is needed for a text change.
// ═══════════════════════════════════════════════════════════════════════════

String _s(dynamic v) => (v ?? '').toString();

/// Loads one editable page + whether the user is an admin, and shows the
/// header, loading / error state and the admin "edit" button.
class _ContentPage extends StatefulWidget {
  final String pageKey;
  final String fallbackTitle;
  final Widget Function(Map<String, dynamic> data) builder;
  const _ContentPage({required this.pageKey, required this.fallbackTitle, required this.builder});

  @override
  State<_ContentPage> createState() => _ContentPageState();
}

class _ContentPageState extends State<_ContentPage> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _data = {};
  bool _admin = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final contentF = PageContentService.load(widget.pageKey);
    final meF = HubService.me();
    final content = await contentF;
    final me = await meF;
    if (!mounted) return;
    setState(() {
      _loading = false;
      _admin = me['isAdmin'] == true;
      if (content.data != null) {
        _data = content.data!;
      } else {
        _error = content.error;
      }
    });
  }

  Future<void> _edit() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PageEditorScreen(pageKey: widget.pageKey, data: _data)),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final title = _s(_data['title']).isNotEmpty ? _s(_data['title']) : widget.fallbackTitle;
    final sub = _s(_data['subtitle']);
    return HubScaffold(
      title: title,
      subtitle: sub.isEmpty ? null : sub,
      actions: [if (_admin && _data.isNotEmpty) HubIconBtn(Icons.edit_rounded, _edit)],
      body: HubState(
        loading: _loading,
        error: _error,
        empty: false,
        onRetry: _load,
        child: RefreshIndicator(color: Hub.pink, onRefresh: _load, child: widget.builder(_data)),
      ),
    );
  }
}

class _RuleList extends StatelessWidget {
  final Map<String, dynamic> data;
  const _RuleList({required this.data});

  @override
  Widget build(BuildContext context) {
    final intro = _s(data['intro']);
    final sections = HubService.asList(data['sections']);
    return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 16, 16, 30), children: [
      if (intro.isNotEmpty) ...[
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Hub.pink.withValues(alpha: 0.08), borderRadius: const BorderRadius.all(Radius.circular(16))),
          child: Text(intro, style: TextStyle(fontSize: 13.5, height: 1.45, color: Hub.dark)),
        ),
        const SizedBox(height: 14),
      ],
      for (final r in sections)
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: Hub.card(),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(gradient: LinearGradient(colors: [Hub.pink, Hub.purple]), borderRadius: BorderRadius.all(Radius.circular(10))),
                child: Icon(PageIcons.byName(r['icon']), color: Colors.white, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(_s(r['title']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5))),
            ]),
            const SizedBox(height: 10),
            for (final p in (r['points'] is List ? (r['points'] as List) : const []))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6, right: 9),
                    child: Container(width: 6, height: 6, decoration: const BoxDecoration(color: Hub.pink, shape: BoxShape.circle)),
                  ),
                  Expanded(child: Text(_s(p), style: TextStyle(fontSize: 13.5, height: 1.4, color: AppPal.textSub))),
                ]),
              ),
          ]),
        ),
    ]);
  }
}

// ── Rules & Regulations ─────────────────────────────────────────────────────
class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key});
  @override
  Widget build(BuildContext context) => _ContentPage(
        pageKey: 'rules',
        fallbackTitle: 'Rules & Regulations',
        builder: (d) => _RuleList(data: d),
      );
}

// ── Kite Scoring Rules ──────────────────────────────────────────────────────
class ScoringRulesScreen extends StatelessWidget {
  const ScoringRulesScreen({super.key});
  @override
  Widget build(BuildContext context) => _ContentPage(
        pageKey: 'scoring',
        fallbackTitle: 'Kite Scoring Rules',
        builder: (d) => _RuleList(data: d),
      );
}

// ── Onboarding (swipe through the steps) ───────────────────────────────────
class OnboardingScreen extends StatefulWidget {
  /// true when opened automatically for a new user (marks it as seen)
  final bool firstTime;
  /// already loaded content (used by maybeShow so the guide opens instantly)
  final Map<String, dynamic>? preloaded;
  const OnboardingScreen({super.key, this.firstTime = false, this.preloaded});

  static const _seenKey = 'onboarding_seen_v1';

  /// Call once from the dashboard: opens the guide only the first time.
  /// If the text cannot be loaded (offline, first launch) nothing is shown and it is tried again next launch.
  static Future<void> maybeShow(BuildContext context) async {
    try {
      final sp = await SharedPreferences.getInstance();
      if (sp.getBool(_seenKey) == true) return;
      final r = await PageContentService.load('onboarding');
      if (r.data == null) return;
      if (!context.mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => OnboardingScreen(firstTime: true, preloaded: r.data)));
    } catch (_) {}
  }

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  PageController _page = PageController();
  int _i = 0;
  bool _loading = true;
  String? _error;
  bool _admin = false;
  Map<String, dynamic> _data = {};

  List<Map<String, dynamic>> get _steps => HubService.asList(_data['steps']);

  @override
  void initState() {
    super.initState();
    if (widget.preloaded != null) {
      _data = widget.preloaded!;
      _loading = false;
    } else {
      _load();
    }
    _loadAdmin();
  }

  Future<void> _loadAdmin() async {
    final me = await HubService.me();
    if (mounted && me['isAdmin'] == true) setState(() => _admin = true);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = await PageContentService.load('onboarding');
    if (!mounted) return;
    _page.dispose();
    _page = PageController();
    setState(() {
      _loading = false;
      _i = 0;
      if (r.data != null) {
        _data = r.data!;
      } else {
        _error = r.error;
      }
    });
  }

  Future<void> _edit() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PageEditorScreen(pageKey: 'onboarding', data: _data)),
    );
    if (saved == true) _load();
  }

  Future<void> _finish() async {
    if (widget.firstTime) {
      try {
        final sp = await SharedPreferences.getInstance();
        await sp.setBool(OnboardingScreen._seenKey, true);
      } catch (_) {}
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _error != null || _steps.isEmpty) {
      return Scaffold(
        backgroundColor: Hub.bg,
        body: SafeArea(
          child: Column(children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: _finish, child: const Text('Close', style: TextStyle(color: Hub.grey, fontWeight: FontWeight.w700))),
            ),
            Expanded(
              child: HubState(
                loading: _loading,
                error: _error ?? (_steps.isEmpty ? 'No steps added yet.' : null),
                empty: false,
                onRetry: _load,
                child: const SizedBox.shrink(),
              ),
            ),
          ]),
        ),
      );
    }
    final steps = _steps;
    final last = _i == steps.length - 1;
    return Scaffold(
      backgroundColor: Hub.bg,
      body: SafeArea(
        child: Column(children: [
          Row(children: [
            if (_admin && !widget.firstTime)
              TextButton.icon(
                onPressed: _edit,
                icon: const Icon(Icons.edit_rounded, size: 18, color: Hub.purple),
                label: const Text('Edit', style: TextStyle(color: Hub.purple, fontWeight: FontWeight.w800)),
              ),
            const Spacer(),
            TextButton(onPressed: _finish, child: const Text('Skip', style: TextStyle(color: Hub.grey, fontWeight: FontWeight.w700))),
          ]),
          Expanded(
            child: PageView.builder(
              controller: _page,
              itemCount: steps.length,
              onPageChanged: (v) => setState(() => _i = v),
              itemBuilder: (_, i) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: MediaQuery.of(context).size.height * 0.5),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Container(
                        width: 130,
                        height: 130,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Hub.pink, Hub.purple], begin: Alignment.topLeft, end: Alignment.bottomRight),
                          borderRadius: const BorderRadius.all(Radius.circular(14)),
                          boxShadow: [BoxShadow(color: Hub.pink.withValues(alpha: 0.35), blurRadius: 24, offset: const Offset(0, 10))],
                        ),
                        child: Text(_s(steps[i]['emoji']), style: const TextStyle(fontSize: 58)),
                      ),
                      const SizedBox(height: 34),
                      Text(_s(steps[i]['title']), textAlign: TextAlign.center, style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: Hub.dark)),
                      const SizedBox(height: 12),
                      Text(_s(steps[i]['text']), textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, height: 1.5, color: Color(0xFF666677))),
                    ]),
                  ),
                ),
              ),
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < steps.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _i ? 22 : 7,
                height: 7,
                decoration: BoxDecoration(color: i == _i ? Hub.pink : Hub.pink.withValues(alpha: 0.25), borderRadius: const BorderRadius.all(Radius.circular(4))),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: HubButton(
              last ? 'Get started' : 'Next',
              () => last ? _finish() : _page.nextPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOut),
            ),
          ),
        ]),
      ),
    );
  }
}

// ── Product Insurance ──────────────────────────────────────────────────────
class InsuranceScreen extends StatefulWidget {
  const InsuranceScreen({super.key});
  @override
  State<InsuranceScreen> createState() => _InsuranceScreenState();
}

class _InsuranceScreenState extends State<InsuranceScreen> {
  final _product = TextEditingController();
  final _order = TextEditingController();
  final _issue = TextEditingController();
  final _proof = TextEditingController();
  final _phone = TextEditingController();
  bool _busy = false;
  bool _loading = true;
  bool _admin = false;
  Map<String, dynamic> _content = {};
  List<Map<String, dynamic>> _claims = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_product, _order, _issue, _proof, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final claimsF = HubService.myClaims();
    final contentF = PageContentService.load('insurance');
    final meF = HubService.me();
    final res = await claimsF;
    final content = await contentF;
    final me = await meF;
    if (!mounted) return;
    setState(() {
      _loading = false;
      _admin = me['isAdmin'] == true;
      _claims = HubService.asList(res['claims']);
      if (content.data != null) _content = content.data!;
    });
  }

  Future<void> _edit() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PageEditorScreen(pageKey: 'insurance', data: _content)),
    );
    if (saved == true) _load();
  }

  Future<void> _submit() async {
    if (_product.text.trim().isEmpty || _issue.text.trim().isEmpty) {
      Hub.toast(context, 'Product name and issue are required', error: true);
      return;
    }
    setState(() => _busy = true);
    final res = await HubService.submitClaim({
      'productName': _product.text.trim(),
      'orderRef': _order.text.trim(),
      'issue': _issue.text.trim(),
      'proofUrl': _proof.text.trim(),
      'phone': _phone.text.trim(),
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (res['success'] == true) {
      for (final c in [_product, _order, _issue, _proof, _phone]) {
        c.clear();
      }
      Hub.toast(context, (res['message'] ?? 'Claim submitted').toString());
      _load();
    } else {
      Hub.toast(context, (res['message'] ?? 'Could not submit').toString(), error: true);
    }
  }

  Color _statusColor(String s) {
    switch (s) {
      case 'approved':
        return const Color(0xFF16A34A);
      case 'rejected':
        return const Color(0xFFEF4444);
      case 'in_review':
        return const Color(0xFFF59E0B);
      default:
        return Hub.purple;
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _s(_content['title']).isNotEmpty ? _s(_content['title']) : 'Product Insurance';
    final sub = _s(_content['subtitle']);
    final points = _content['points'] is List ? (_content['points'] as List).map(_s).where((e) => e.isNotEmpty).toList() : <String>[];
    return HubScaffold(
      title: title,
      subtitle: sub.isEmpty ? null : sub,
      actions: [if (_admin && _content.isNotEmpty) HubIconBtn(Icons.edit_rounded, _edit)],
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 30), children: [
        if (points.isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: Hub.card(),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_s(_content['coverTitle']).isNotEmpty ? _s(_content['coverTitle']) : 'What is covered',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
              const SizedBox(height: 8),
              Text(points.map((p) => '• $p').join('\n'), style: TextStyle(fontSize: 13.5, height: 1.5, color: AppPal.textSub)),
            ]),
          ),
        const SizedBox(height: 16),
        const Text('FILE A CLAIM', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Hub.grey, letterSpacing: 1)),
        const SizedBox(height: 8),
        TextField(controller: _product, decoration: Hub.field('Product name *', icon: Icons.inventory_2_outlined)),
        const SizedBox(height: 10),
        TextField(controller: _order, decoration: Hub.field('Order number (optional)', icon: Icons.receipt_long_outlined)),
        const SizedBox(height: 10),
        TextField(controller: _issue, minLines: 3, maxLines: 5, maxLength: 1000, decoration: Hub.field('What happened? *', icon: Icons.report_problem_outlined)),
        const SizedBox(height: 4),
        TextField(controller: _proof, keyboardType: TextInputType.url, decoration: Hub.field('Photo / video link', hint: 'https://...', icon: Icons.link_rounded)),
        const SizedBox(height: 10),
        TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: Hub.field('Phone number', icon: Icons.phone_outlined)),
        const SizedBox(height: 16),
        HubButton('Submit claim', _submit, busy: _busy, icon: Icons.verified_user_rounded),
        const SizedBox(height: 22),
        const Text('MY CLAIMS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Hub.grey, letterSpacing: 1)),
        const SizedBox(height: 8),
        if (_loading)
          const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator(color: Hub.pink)))
        else if (_claims.isEmpty)
          const Padding(padding: EdgeInsets.all(12), child: Text('No claims yet.', style: TextStyle(color: Hub.grey)))
        else
          for (final c in _claims)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: Hub.card(r: 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text((c['productName'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800))),
                  HubChip((c['status'] ?? '').toString().replaceAll('_', ' ').toUpperCase(), _statusColor((c['status'] ?? '').toString())),
                ]),
                const SizedBox(height: 4),
                Text((c['issue'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Hub.grey, fontSize: 12.5)),
                if ((c['adminNote'] ?? '').toString().isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 6), child: Text('Note: ${c['adminNote']}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
                const SizedBox(height: 4),
                Text(Hub.date(c['createdAt']), style: const TextStyle(color: Hub.grey, fontSize: 11)),
              ]),
            ),
      ]),
    );
  }
}
