import 'package:flutter/material.dart';
import '../services/hub_service.dart';
import '../widgets/hub_widgets.dart';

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
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: v, minHeight: 9, color: c, backgroundColor: c.withValues(alpha: 0.12)),
          ),
        ],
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
                        decoration: BoxDecoration(color: const Color(0xFF16A34A).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                        child: const Text('🏆 Target reached', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.w800)),
                      ),
                  ]),
                ),
                const SizedBox(height: 14),
                if (_players.isEmpty)
                  const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: Text('No approved cuts yet.', style: TextStyle(color: Hub.grey))))
                else
                  for (final p in _players)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: Hub.card(r: 14),
                      child: Column(children: [
                        Row(children: [
                          Expanded(child: Text((p['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                          HubChip(p['team'] == 'challenger' ? (ch['tag'] ?? 'TEAM A').toString() : (op['tag'] ?? 'TEAM B').toString(), p['team'] == 'challenger' ? Hub.pink : Hub.purple),
                        ]),
                        const SizedBox(height: 10),
                        Row(children: [
                          _stat('CUTS', '${p['cuts'] ?? 0}', color: const Color(0xFF16A34A)),
                          _stat('LOST', '${p['lost'] ?? 0}', color: const Color(0xFFEF4444)),
                          _stat('BOUTS', '${p['bouts'] ?? 0}'),
                          _stat('BEST STREAK', '${p['bestStreak'] ?? 0}', color: Hub.pink),
                        ]),
                        Builder(builder: (_) {
                          final tiers = HubService.asMap(p['tiers']);
                          final badges = [
                            if (tiers['nine'] == true) '9x' else if (tiers['seven'] == true) '7x' else if (tiers['five'] == true) '5x',
                          ];
                          final pending = (p['pending'] as num?)?.toInt() ?? 0;
                          if (badges.isEmpty && pending == 0) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Row(children: [
                              for (final b in badges) Padding(padding: const EdgeInsets.only(right: 6), child: HubChip('🔥 $b STREAK', const Color(0xFFF59E0B))),
                              if (pending > 0) HubChip('$pending PENDING', Hub.grey),
                            ]),
                          );
                        }),
                      ]),
                    ),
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
