import 'package:flutter/material.dart';
import '../services/hub_service.dart';
import '../widgets/hub_widgets.dart';
import '../utils/app_theme.dart';

/// Menu > Score Center: my team's matches, 5 / 7 / 9 continue scores and player-wise bifurcation
class ScoreCenterScreen extends StatefulWidget {
  const ScoreCenterScreen({super.key});
  @override
  State<ScoreCenterScreen> createState() => _ScoreCenterScreenState();
}

class _ScoreCenterScreenState extends State<ScoreCenterScreen> {
  bool _loading = true;
  String? _error;
  bool _hasTeam = true;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await HubService.scoreMatches();
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res['success'] == true) {
        _error = null;
        _hasTeam = res['hasTeam'] != false;
        _items = HubService.asList(res['matches']);
      } else {
        _error = (res['message'] ?? 'Could not load scores').toString();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return HubScaffold(
      title: 'Score Center',
      subtitle: 'Match scores and player-wise cuts',
      body: HubState(
        loading: _loading,
        error: _error,
        empty: _items.isEmpty,
        emptyText: _hasTeam ? 'No live or finished matches yet.' : 'Join a team to see match scores.',
        emptyIcon: Icons.scoreboard_outlined,
        onRetry: _load,
        child: RefreshIndicator(
          color: Hub.pink,
          onRefresh: _load,
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _items.length,
            itemBuilder: (_, i) {
              final m = _items[i];
              final ch = HubService.asMap(m['challenger']);
              final op = HubService.asMap(m['opponent']);
              final live = m['status'] == 'live';
              final target = (m['targetScore'] as num?)?.toInt() ?? 0;
              return GestureDetector(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ScoreMatchScreen(id: (m['id'] ?? '').toString()))),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: Hub.card(),
                  child: Column(children: [
                    Row(children: [
                      if (live) const HubChip('● LIVE', Color(0xFFEF4444)) else const HubChip('FINAL', Hub.grey),
                      const SizedBox(width: 6),
                      if (target > 0) HubChip('FIRST TO $target', Hub.pink),
                      const Spacer(),
                      Text(Hub.date(m['when']), style: const TextStyle(color: Hub.grey, fontSize: 11.5)),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: Text((ch['name'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800))),
                      Text('${m['challengerCuts'] ?? 0}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                      const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('-', style: TextStyle(fontSize: 22, color: Hub.grey))),
                      Text('${m['opponentCuts'] ?? 0}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                      Expanded(child: Text((op['name'] ?? '').toString(), maxLines: 2, textAlign: TextAlign.right, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800))),
                    ]),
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

/// One match: running score vs target, player-wise table, cut-by-cut timeline
class ScoreMatchScreen extends StatefulWidget {
  final String id;
  const ScoreMatchScreen({super.key, required this.id});
  @override
  State<ScoreMatchScreen> createState() => _ScoreMatchScreenState();
}

class _ScoreMatchScreenState extends State<ScoreMatchScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _match = {};
  List<Map<String, dynamic>> _players = [];
  List<Map<String, dynamic>> _timeline = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await HubService.scoreMatch(widget.id);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res['success'] == true) {
        _error = null;
        _match = HubService.asMap(res['match']);
        _players = HubService.asList(res['players']);
        _timeline = HubService.asList(res['timeline']);
      } else {
        _error = (res['message'] ?? 'Could not load match').toString();
      }
    });
  }

  Widget _progress(String name, int cuts, int target, Color c) {
    final v = target > 0 ? (cuts / target).clamp(0.0, 1.0) : 0.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
          Text(target > 0 ? '$cuts / $target' : '$cuts', style: TextStyle(fontWeight: FontWeight.w900, color: c)),
        ]),
        if (target > 0) ...[
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(6)),
            child: LinearProgressIndicator(value: v, minHeight: 9, color: c, backgroundColor: c.withValues(alpha: 0.12)),
          ),
        ],
      ]),
    );
  }

  /// One team: header with team totals + a card for every player (even those with 0 cuts)
  List<Widget> _teamSection(String side, Map<String, dynamic> ch, Map<String, dynamic> op) {
    final t = side == 'challenger' ? ch : op;
    final color = side == 'challenger' ? Hub.pink : Hub.purple;
    final list = _players.where((p) => p['team'] == side).toList();
    if (list.isEmpty) return const [];
    int sum(String k) => list.fold<int>(0, (a, p) => a + ((p[k] as num?)?.toInt() ?? 0));
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
        child: Row(children: [
          Container(width: 4, height: 18, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 8),
          Expanded(child: Text((t['name'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15))),
          Text('${sum('cuts')} cut  •  ${sum('lost')} got cut', style: const TextStyle(color: Hub.grey, fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
      ),
      for (final p in list) _playerCard(p, color),
      const SizedBox(height: 6),
    ];
  }

  Widget _playerCard(Map<String, dynamic> p, Color color) {
    final name = (p['name'] ?? '').toString();
    final cuts = (p['cuts'] as num?)?.toInt() ?? 0;
    final lost = (p['lost'] as num?)?.toInt() ?? 0;
    final bouts = (p['bouts'] as num?)?.toInt() ?? (cuts + lost);
    final best = (p['bestStreak'] as num?)?.toInt() ?? 0;
    final pending = (p['pending'] as num?)?.toInt() ?? 0;
    final played = bouts > 0;
    final rate = played ? cuts / bouts : 0.0;
    final tiers = HubService.asMap(p['tiers']);
    final badge = tiers['nine'] == true ? '9x' : tiers['seven'] == true ? '7x' : tiers['five'] == true ? '5x' : '';
    const green = Color(0xFF16A34A);
    const red = Color(0xFFEF4444);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: Hub.card(r: 14),
      child: Column(children: [
        Row(children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: color.withValues(alpha: 0.12),
            child: Text(name.isEmpty ? '?' : name[0].toUpperCase(), style: TextStyle(color: color, fontWeight: FontWeight.w900)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                if (p['isCaptain'] == true) ...[
                  const SizedBox(width: 6),
                  HubChip('CAPTAIN', AppPal.amber),
                ],
              ]),
              Text(
                played ? '$bouts bout${bouts == 1 ? '' : 's'}  •  ${(rate * 100).round()}% cut rate' : 'Not played yet',
                style: const TextStyle(color: Hub.grey, fontSize: 11.5),
              ),
            ]),
          ),
          if (pending > 0) HubChip('$pending PENDING', Hub.grey),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          _stat('CUTS MADE', '$cuts', color: green),
          _stat('GOT CUT', '$lost', color: red),
          _stat('BOUTS', '$bouts'),
          _stat('BEST STREAK', '$best', color: Hub.pink),
        ]),
        if (played) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(6)),
            child: LinearProgressIndicator(value: rate, minHeight: 7, color: green, backgroundColor: red.withValues(alpha: 0.25)),
          ),
        ],
        if (badge.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Align(alignment: Alignment.centerLeft, child: HubChip('🔥 $badge STREAK', const Color(0xFFF59E0B))),
          ),
      ]),
    );
  }

  Widget _stat(String label, String value, {Color? color}) => Expanded(
        child: Column(children: [
          Text(value, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: color ?? Hub.dark)),
          Text(label, style: const TextStyle(color: Hub.grey, fontSize: 10.5, fontWeight: FontWeight.w600)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final ch = HubService.asMap(_match['challenger']);
    final op = HubService.asMap(_match['opponent']);
    final target = (_match['targetScore'] as num?)?.toInt() ?? 0;
    final chCuts = (_match['challengerCuts'] as num?)?.toInt() ?? 0;
    final opCuts = (_match['opponentCuts'] as num?)?.toInt() ?? 0;
    return DefaultTabController(
      length: 2,
      child: HubScaffold(
        title: '${ch['tag'] ?? ch['name'] ?? ''} vs ${op['tag'] ?? op['name'] ?? ''}',
        subtitle: target > 0 ? 'First to $target cuts' : 'Open match',
        bottom: const TabBar(
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle: TextStyle(fontWeight: FontWeight.w800),
          dividerColor: Colors.transparent,
          tabs: [Tab(text: 'Player-wise'), Tab(text: 'Timeline')],
        ),
        body: HubState(
          loading: _loading,
          error: _error,
          empty: false,
          onRetry: _load,
          child: TabBarView(children: [
            // ── Player-wise ──
            RefreshIndicator(
              color: Hub.pink,
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: Hub.card(),
                  child: Column(children: [
                    _progress((ch['name'] ?? '').toString(), chCuts, target, Hub.pink),
                    _progress((op['name'] ?? '').toString(), opCuts, target, Hub.purple),
                    if (_match['targetReached'] == true)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: const Color(0xFF16A34A).withValues(alpha: 0.1), borderRadius: const BorderRadius.all(Radius.circular(12))),
                        child: const Text('🏆 Target reached', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.w800)),
                      ),
                  ]),
                ),
                const SizedBox(height: 14),
                if (_players.isEmpty)
                  const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: Text('No players found for this match.', style: TextStyle(color: Hub.grey))))
                else ...[
                  for (final side in const ['challenger', 'opponent']) ..._teamSection(side, ch, op),
                ],
              ]),
            ),
            // ── Timeline ──
            _timeline.isEmpty
                ? const Center(child: Text('No approved cuts yet.', style: TextStyle(color: Hub.grey)))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _timeline.length,
                    itemBuilder: (_, i) {
                      final e = _timeline[_timeline.length - 1 - i];
                      final chWon = e['winnerSide'] == 'challenger';
                      final names = (e['winners'] as List? ?? []).join(', ');
                      final lost = (e['losers'] as List? ?? []).join(', ');
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: Hub.card(r: 14),
                        child: Row(children: [
                          Container(
                            width: 34,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: (chWon ? Hub.pink : Hub.purple).withValues(alpha: 0.12), shape: BoxShape.circle),
                            child: Text('${e['n']}', style: TextStyle(fontWeight: FontWeight.w900, color: chWon ? Hub.pink : Hub.purple)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('$names cut $lost', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                              Text('Score ${e['challengerCuts']} - ${e['opponentCuts']}', style: const TextStyle(color: Hub.grey, fontSize: 12)),
                            ]),
                          ),
                        ]),
                      );
                    },
                  ),
          ]),
        ),
      ),
    );
  }
}
