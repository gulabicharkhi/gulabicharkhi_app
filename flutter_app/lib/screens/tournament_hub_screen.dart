import 'package:flutter/material.dart';
import '../services/hub_service.dart';
import '../widgets/hub_widgets.dart';
import '../utils/app_theme.dart';

/// Menu > Tournaments: list, registration, association notices and scoring
class TournamentHubScreen extends StatefulWidget {
  const TournamentHubScreen({super.key});
  @override
  State<TournamentHubScreen> createState() => _TournamentHubScreenState();
}

class _TournamentHubScreenState extends State<TournamentHubScreen> {
  bool _loading = true;
  String? _error;
  bool _admin = false;
  bool _hasTeam = false;
  String? _busyId;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await Future.wait([HubService.tournaments(), HubService.me()]);
    if (!mounted) return;
    final res = r[0];
    setState(() {
      _loading = false;
      _admin = r[1]['isAdmin'] == true;
      if (res['success'] == true) {
        _error = null;
        _hasTeam = res['hasTeam'] == true;
        _items = HubService.asList(res['tournaments']);
      } else {
        _error = (res['message'] ?? 'Could not load tournaments').toString();
      }
    });
  }

  Future<void> _register(Map<String, dynamic> t) async {
    setState(() => _busyId = (t['id'] ?? '').toString());
    final res = await HubService.registerTournament((t['id'] ?? '').toString());
    if (!mounted) return;
    setState(() => _busyId = null);
    Hub.toast(context, (res['message'] ?? (res['success'] == true ? 'Registered' : 'Could not register')).toString(), error: res['success'] != true);
    if (res['success'] == true) _load();
  }

  Future<void> _create() async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _CreateTournamentSheet(),
    );
    if (ok == true) _load();
  }

  Future<void> _open(Map<String, dynamic> t) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => TournamentDetailScreen(id: (t['id'] ?? '').toString(), isAdmin: _admin)));
    if (mounted) _load();
  }

  String _statusText(String s) {
    switch (s) {
      case 'registrations_open':
        return 'REGISTRATION OPEN';
      case 'invite_only':
        return 'INVITE ONLY';
      case 'waitlist':
        return 'WAITLIST';
      default:
        return 'CLOSED';
    }
  }

  @override
  Widget build(BuildContext context) {
    return HubScaffold(
      title: 'Tournaments',
      subtitle: 'Notices, registration and scores',
      fab: _admin
          ? FloatingActionButton.extended(
              backgroundColor: Color(0xFFF7F2FF),
              onPressed: _create,
              icon: const Icon(Icons.add_rounded, color: AppColors.ink),
              label: const Text('New tournament', style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800)),
            )
          : null,
      body: HubState(
        loading: _loading,
        error: _error,
        empty: _items.isEmpty,
        emptyText: 'No tournaments yet.',
        emptyIcon: Icons.emoji_events_outlined,
        onRetry: _load,
        child: RefreshIndicator(
          color: AppColors.ink,
          onRefresh: _load,
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            itemCount: _items.length,
            itemBuilder: (_, i) {
              final t = _items[i];
              final status = (t['registrationStatus'] ?? '').toString();
              final registered = t['registered'] == true;
              final canRegister = _hasTeam && !registered && status == 'registrations_open';
              final target = (t['targetScore'] as num?)?.toInt() ?? 0;
              final id = (t['id'] ?? '').toString();
              return GestureDetector(
                onTap: () => _open(t),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(14),
                  decoration: Hub.card(),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text((t['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16.5))),
                      if (t['hasResults'] == true) const HubChip('RESULTS', AppColors.ink),
                    ]),
                    const SizedBox(height: 6),
                    Text(
                      [Hub.dateTime(t['date']), (t['venue'] ?? '').toString(), (t['area'] ?? '').toString()].where((e) => e.isNotEmpty).join(' • '),
                      style: const TextStyle(color: Hub.grey, fontSize: 12.5),
                    ),
                    if ((t['association'] ?? '').toString().isNotEmpty)
                      Padding(padding: const EdgeInsets.only(top: 2), child: Text('By ${t['association']}', style: const TextStyle(color: AppColors.ink, fontSize: 12, fontWeight: FontWeight.w700))),
                    const SizedBox(height: 10),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      HubChip(_statusText(status), status == 'registrations_open' ? AppColors.ink : Hub.grey),
                      if (target > 0) HubChip('FIRST TO $target', AppColors.ink),
                      HubChip('${t['registeredCount'] ?? 0} TEAMS', AppColors.ink),
                      if ((t['noticesCount'] as num?) != null && (t['noticesCount'] as num) > 0) HubChip('${t['noticesCount']} UPDATES', AppColors.ink),
                    ]),
                    if (registered || canRegister) ...[
                      const SizedBox(height: 12),
                      if (registered)
                        const Row(children: [
                          Icon(Icons.check_circle_rounded, color: AppColors.ink, size: 19),
                          SizedBox(width: 6),
                          Text('Your team is registered', style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800)),
                        ])
                      else
                        HubButton('Register my team', () => _register(t), busy: _busyId == id, icon: Icons.how_to_reg_rounded),
                    ],
                  ]),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

// ── Tournament detail: Updates | Teams | Scores ────────────────────────────
class TournamentDetailScreen extends StatefulWidget {
  final String id;
  final bool isAdmin;
  const TournamentDetailScreen({super.key, required this.id, required this.isAdmin});
  @override
  State<TournamentDetailScreen> createState() => _TournamentDetailScreenState();
}

class _TournamentDetailScreenState extends State<TournamentDetailScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _t = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await HubService.tournament(widget.id);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res['success'] == true) {
        _error = null;
        _t = HubService.asMap(res['tournament']);
      } else {
        _error = (res['message'] ?? 'Could not load').toString();
      }
    });
  }

  Future<void> _postNotice() async {
    final title = TextEditingController();
    final body = TextEditingController();
    bool all = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Post update'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: title, decoration: const InputDecoration(labelText: 'Title')),
              TextField(controller: body, maxLines: 3, decoration: const InputDecoration(labelText: 'Message')),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: all,
                activeColor: AppColors.pink,
                title: const Text('Send to all players', style: TextStyle(fontSize: 13.5)),
                subtitle: const Text('Otherwise only registered teams', style: TextStyle(fontSize: 11.5)),
                onChanged: (v) => set(() => all = v ?? false),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send', style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800))),
          ],
        ),
      ),
    );
    final t = title.text.trim(), b = body.text.trim();
    title.dispose();
    body.dispose();
    if (ok != true || !mounted) return;
    if (t.isEmpty) return Hub.toast(context, 'Title is required', error: true);
    final res = await HubService.postNotice(widget.id, t, b, all: all);
    if (!mounted) return;
    Hub.toast(context, res['success'] == true ? 'Sent to ${res['notified'] ?? 0} players' : (res['message'] ?? 'Failed').toString(), error: res['success'] != true);
    if (res['success'] == true) _load();
  }

  Future<void> _enterScores() async {
    final teams = HubService.asList(_t['teams']);
    if (teams.isEmpty) return Hub.toast(context, 'No registered teams yet', error: true);
    final existing = {for (final r in HubService.asList(_t['results'])) HubService.asMap(r['team'])['id'].toString(): r};
    final ctl = <String, List<TextEditingController>>{};
    for (final tm in teams) {
      final id = tm['id'].toString();
      final r = existing[id];
      ctl[id] = [
        TextEditingController(text: r == null ? '' : '${r['rank'] ?? ''}'),
        TextEditingController(text: r == null ? '' : '${r['points'] ?? ''}'),
        TextEditingController(text: r == null ? '' : '${r['cuts'] ?? ''}'),
      ];
    }
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          decoration: BoxDecoration(color: Hub.bg, borderRadius: const BorderRadius.all(Radius.circular(16))),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Enter scores', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            Flexible(
              child: ListView(shrinkWrap: true, children: [
                for (final tm in teams)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: Hub.card(r: 14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text((tm['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Row(children: [
                        for (var k = 0; k < 3; k++) ...[
                          if (k > 0) const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: ctl[tm['id'].toString()]![k],
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(labelText: const ['Rank', 'Points', 'Cuts'][k], isDense: true),
                            ),
                          ),
                        ],
                      ]),
                    ]),
                  ),
              ]),
            ),
            const SizedBox(height: 8),
            HubButton('Save & notify teams', () => Navigator.pop(ctx, true)),
          ]),
        ),
      ),
    );
    final rows = [
      for (final tm in teams)
        {
          'teamId': tm['id'].toString(),
          'rank': ctl[tm['id'].toString()]![0].text.trim(),
          'points': ctl[tm['id'].toString()]![1].text.trim(),
          'cuts': ctl[tm['id'].toString()]![2].text.trim(),
        }
    ];
    for (final l in ctl.values) {
      for (final c in l) {
        c.dispose();
      }
    }
    if (ok != true || !mounted) return;
    final res = await HubService.saveResults(widget.id, rows);
    if (!mounted) return;
    Hub.toast(context, res['success'] == true ? 'Scores saved' : (res['message'] ?? 'Failed').toString(), error: res['success'] != true);
    if (res['success'] == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final title = (_t['title'] ?? 'Tournament').toString();
    return DefaultTabController(
      length: 3,
      child: HubScaffold(
        title: title,
        subtitle: [Hub.dateTime(_t['date']), (_t['venue'] ?? '').toString()].where((e) => e.isNotEmpty).join(' • '),
        actions: [
          if (widget.isAdmin) HubIconBtn(Icons.campaign_rounded, _postNotice),
          if (widget.isAdmin) HubIconBtn(Icons.scoreboard_rounded, _enterScores),
        ],
        bottom: const TabBar(
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          labelColor: AppColors.ink,
          unselectedLabelColor: AppColors.ink,
          labelStyle: TextStyle(fontWeight: FontWeight.w800),
          dividerColor: Colors.transparent,
          tabs: [Tab(text: 'Updates'), Tab(text: 'Teams'), Tab(text: 'Scores')],
        ),
        body: HubState(
          loading: _loading,
          error: _error,
          empty: false,
          onRetry: _load,
          child: TabBarView(children: [_updates(), _teams(), _scores()]),
        ),
      ),
    );
  }

  Widget _updates() {
    final notices = HubService.asList(_t['notices']);
    final desc = (_t['description'] ?? '').toString();
    final target = (_t['targetScore'] as num?)?.toInt() ?? 0;
    return RefreshIndicator(
      color: AppColors.ink,
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        if (desc.isNotEmpty || target > 0)
          Container(
            padding: const EdgeInsets.all(14),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: Hub.card(),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (target > 0) Padding(padding: const EdgeInsets.only(bottom: 8), child: HubChip('FORMAT: FIRST TO $target CUTS', AppColors.ink)),
              if (desc.isNotEmpty) Text(desc, style: const TextStyle(fontSize: 13.5, height: 1.45)),
            ]),
          ),
        if (notices.isEmpty)
          const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: Text('No updates yet.', style: TextStyle(color: Hub.grey))))
        else
          for (final n in notices)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: Hub.card(r: 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.campaign_rounded, color: AppColors.ink, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text((n['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800))),
                ]),
                if ((n['body'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text((n['body']).toString(), style: const TextStyle(fontSize: 13.5, height: 1.4))),
                const SizedBox(height: 6),
                Text(Hub.dateTime(n['createdAt']), style: const TextStyle(color: Hub.grey, fontSize: 11)),
              ]),
            ),
      ]),
    );
  }

  Widget _teams() {
    final teams = HubService.asList(_t['teams']);
    if (teams.isEmpty) return const Center(child: Text('No teams registered yet.', style: TextStyle(color: Hub.grey)));
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: teams.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) => Container(
        padding: const EdgeInsets.all(12),
        decoration: Hub.card(r: 14),
        child: Row(children: [
          Text('${i + 1}', style: const TextStyle(color: Hub.grey, fontWeight: FontWeight.w800)),
          const SizedBox(width: 14),
          Expanded(child: Text((teams[i]['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800))),
          if ((teams[i]['tag'] ?? '').toString().isNotEmpty) HubChip((teams[i]['tag']).toString(), AppColors.ink),
        ]),
      ),
    );
  }

  Widget _scores() {
    final results = HubService.asList(_t['results']);
    if (results.isEmpty) return const Center(child: Text('Scores will appear here.', style: TextStyle(color: Hub.grey)));
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: results.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final r = results[i];
        final team = HubService.asMap(r['team']);
        final rank = (r['rank'] as num?)?.toInt() ?? 0;
        final medal = rank == 1 ? '🥇' : rank == 2 ? '🥈' : rank == 3 ? '🥉' : '';
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: Hub.card(r: 14),
          child: Row(children: [
            SizedBox(width: 34, child: Text(medal.isNotEmpty ? medal : (rank > 0 ? '#$rank' : '-'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
            const SizedBox(width: 8),
            Expanded(child: Text((team['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800))),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${r['points'] ?? 0} pts', style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.ink)),
              Text('${r['cuts'] ?? 0} cuts', style: const TextStyle(color: Hub.grey, fontSize: 11.5)),
            ]),
          ]),
        );
      },
    );
  }
}

// ── Admin: create tournament ───────────────────────────────────────────────
class _CreateTournamentSheet extends StatefulWidget {
  const _CreateTournamentSheet();
  @override
  State<_CreateTournamentSheet> createState() => _CreateTournamentSheetState();
}

class _CreateTournamentSheetState extends State<_CreateTournamentSheet> {
  final _title = TextEditingController();
  final _venue = TextEditingController();
  final _area = TextEditingController();
  final _desc = TextEditingController();
  DateTime? _date;
  int _target = 0;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_title, _venue, _area, _desc]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: now.add(const Duration(days: 7)), firstDate: now, lastDate: now.add(const Duration(days: 730)));
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 9, minute: 0));
    setState(() => _date = DateTime(d.year, d.month, d.day, t?.hour ?? 9, t?.minute ?? 0));
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty || _date == null) return Hub.toast(context, 'Title and date are required', error: true);
    setState(() => _busy = true);
    final res = await HubService.createTournament({
      'title': _title.text.trim(),
      'date': _date!.toIso8601String(),
      'venue': _venue.text.trim(),
      'area': _area.text.trim(),
      'description': _desc.text.trim(),
      'targetScore': _target,
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (res['success'] == true) {
      Navigator.pop(context, true);
    } else {
      Hub.toast(context, (res['message'] ?? 'Could not create').toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(color: Hub.bg, borderRadius: const BorderRadius.all(Radius.circular(16))),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('New tournament', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
            const SizedBox(height: 14),
            TextField(controller: _title, decoration: Hub.field('Title *')),
            const SizedBox(height: 10),
            TextField(controller: _venue, decoration: Hub.field('Venue', icon: Icons.location_on_outlined)),
            const SizedBox(height: 10),
            TextField(controller: _area, decoration: Hub.field('Area / City', icon: Icons.map_outlined)),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: _pick,
              child: Container(
                height: 54,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.all(Radius.circular(14))),
                child: Row(children: [
                  const Icon(Icons.calendar_month_rounded, color: AppColors.ink, size: 20),
                  const SizedBox(width: 10),
                  Text(_date == null ? 'Pick date & time *' : Hub.dateTime(_date!.toIso8601String()), style: TextStyle(color: _date == null ? Hub.grey : Hub.dark, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            const Text('MATCH FORMAT', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Hub.grey, letterSpacing: 1)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, children: [
              for (final n in const [0, 5, 7, 9])
                ChoiceChip(
                  label: Text(n == 0 ? 'Open' : 'First to $n'),
                  selected: _target == n,
                  selectedColor: AppColors.ink.withValues(alpha: 0.2),
                  onSelected: (_) => setState(() => _target = n),
                ),
            ]),
            const SizedBox(height: 10),
            TextField(controller: _desc, minLines: 2, maxLines: 4, decoration: Hub.field('Rules / description')),
            const SizedBox(height: 14),
            HubButton('Create & notify players', _save, busy: _busy),
          ]),
        ),
      ),
    );
  }
}
