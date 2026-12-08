import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../services/battle_service.dart';
import '../widgets/match_card.dart';
import '../widgets/leaderboard_sheet.dart';
import 'match_detail_screen.dart';
import 'battle_arena_screen.dart';

/// Bottom nav "Matches" tab
/// Past | Live | Upcoming tabs + city dropdown filter
class MatchesScreen extends StatefulWidget {
  final String city;
  final double bottomPadding;
  const MatchesScreen({super.key, required this.city, this.bottomPadding = 24});

  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  // City filter: null = Near Me (user's city), '' = All Cities, or a specific city
  String? _selectedCity; // null means "Near me"
  static const _allCitiesValue = '';

  List<Map<String, dynamic>> _items = [];
  Map<String, int> _counts = {};
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  List<Map<String, dynamic>> _incoming = [];
  bool _incBusy = false;

  // Popular Indian kite-flying cities
  static const _cities = [
    'Jaipur', 'Ahmedabad', 'Delhi', 'Mumbai', 'Lucknow',
    'Jodhpur', 'Bikaner', 'Udaipur', 'Surat', 'Vadodara',
    'Hyderabad', 'Bangalore', 'Chennai', 'Kolkata', 'Pune',
    'Bareilly', 'Allahabad', 'Agra', 'Kanpur', 'Varanasi',
  ];

  static const _statuses = ['final', 'live', 'upcoming'];
  static const _labels   = ['Past', 'Live', 'Upcoming'];
  static const _icons    = [
    Icons.flag_rounded,
    Icons.sensors_rounded,
    Icons.schedule_rounded,
  ];

  String get _cityForApi {
    if (_selectedCity == null) {
      // Near me — use user's city
      return widget.city.trim();
    }
    return _selectedCity!; // '' = all cities, or specific city
  }

  String get _cityDisplayLabel {
    if (_selectedCity == null) {
      return widget.city.trim().isEmpty ? 'All Cities' : 'Near me · ${widget.city.trim()}';
    }
    if (_selectedCity == '') return 'All Cities';
    return _selectedCity!;
  }

  @override
  void initState() {
    super.initState();
    // Default tab = Live (index 1)
    _tab = TabController(length: 3, vsync: this, initialIndex: 1)
      ..addListener(() {
        if (!_tab.indexIsChanging) _load();
      });
    _load();
    _loadIncoming();
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    if (more) {
      if (_loadingMore) return;
      setState(() => _loadingMore = true);
    } else {
      setState(() { _loading = true; _error = null; _page = 1; });
    }
    final page = more ? _page + 1 : 1;
    final res = await BattleService.nearby(
      city: _cityForApi,
      status: _statuses[_tab.index],
      page: page,
    );
    if (!mounted) return;
    if (res['success'] != true) {
      setState(() {
        _error = (res['message'] ?? 'Could not load matches').toString();
        _loading = false;
        _loadingMore = false;
      });
      return;
    }
    final list = BattleService.asList(res['battles']);
    final counts = res['counts'];
    setState(() {
      _items    = more ? [..._items, ...list] : list;
      _page     = page;
      _hasMore  = res['hasMore'] == true;
      _loading  = false;
      _loadingMore = false;
      if (counts is Map) {
        _counts = {
          'live':     (counts['live']     as num?)?.toInt() ?? 0,
          'upcoming': (counts['upcoming'] as num?)?.toInt() ?? 0,
          'final':    (counts['final']    as num?)?.toInt() ?? 0,
        };
      }
    });
  }

  Future<void> _loadIncoming() async {
    final res = await BattleService.arena();
    if (!mounted) return;
    final list = (res['success'] == true && res['isCaptain'] == true)
        ? BattleService.asList(res['incoming'])
        : <Map<String, dynamic>>[];
    setState(() => _incoming = list);
  }

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? Colors.redAccent : AppPal.text,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
        margin: const EdgeInsets.all(14),
      ));
  }

  Future<void> _respondIncoming(Map<String, dynamic> b, {required bool accept}) async {
    if (_incBusy) return;
    final id = b['id'].toString();
    if (!accept) {
      final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20))),
              title: const Text('Decline the challenge?',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              content: const Text('The challenger captain will be notified.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Wait')),
                TextButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Decline',
                        style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w800))),
              ],
            ),
          ) ??
          false;
      if (!ok || !mounted) return;
    }
    setState(() => _incBusy = true);
    final res = accept ? await BattleService.accept(id) : await BattleService.reject(id);
    if (!mounted) return;
    setState(() => _incBusy = false);
    final ok = res['success'] == true;
    _toast((res['message'] ?? (ok ? 'Done!' : 'Something went wrong')).toString(), error: !ok);
    if (ok) {
      await _loadIncoming();
      if (mounted) _load();
    }
  }

  // ── City dropdown sheet ──────────────────────────────────────────────────
  void _showCityPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: AppPal.card,
          borderRadius: const BorderRadius.all(Radius.circular(16)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle
            Center(
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                    color: const Color(0xFFDDDDDD),
                    borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 18),
            const Text('Select City',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 14),

            // Near Me option
            if (widget.city.trim().isNotEmpty)
              _cityOption(
                ctx,
                label: 'Near me · ${widget.city.trim()}',
                icon: Icons.my_location_rounded,
                selected: _selectedCity == null,
                onTap: () {
                  setState(() => _selectedCity = null);
                  _load();
                  Navigator.pop(ctx);
                },
              ),

            // All Cities option
            _cityOption(
              ctx,
              label: 'All Cities',
              icon: Icons.public_rounded,
              selected: _selectedCity == '',
              onTap: () {
                setState(() => _selectedCity = '');
                _load();
                Navigator.pop(ctx);
              },
            ),

            const Divider(height: 20),
            const Text('Popular Cities',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF9E9E9E))),
            const SizedBox(height: 10),

            // Grid of cities
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _cities.map((city) {
                final on = _selectedCity == city;
                return GestureDetector(
                  onTap: () {
                    setState(() => _selectedCity = city);
                    _load();
                    Navigator.pop(ctx);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: on ? const Color(0xFFDD7BDF) : AppPal.soft,
                      borderRadius: const BorderRadius.all(Radius.circular(12)),
                      border: on ? null : Border.all(color: AppPal.line),
                    ),
                    child: Text(city,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: on ? const Color(0xFF3B1F4F) : AppPal.text)),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cityOption(BuildContext ctx, {
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? AppPal.tint : AppPal.soft,
          borderRadius: const BorderRadius.all(Radius.circular(12)),
          border: Border.all(
              color: selected ? const Color(0xFFDD7BDF) : AppPal.line,
              width: selected ? 1.5 : 1),
        ),
        child: Row(children: [
          Icon(icon, size: 18,
              color: selected ? const Color(0xFFDD7BDF) : const Color(0xFF9E9E9E)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(label,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: selected ? const Color(0xFFDD7BDF) : AppPal.text)),
          ),
          if (selected)
            const Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFFDD7BDF)),
        ]),
      ),
    );
  }

  Widget _incomingBanner() {
    if (_incoming.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      color: AppPal.tintPurple,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('🔔 ${_incoming.length} challenge${_incoming.length > 1 ? "s" : ""} waiting for your reply',
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFF5F6FD8))),
          const SizedBox(height: 8),
          ..._incoming.map((b) {
            final ct = BattleService.asMap(b['challengerTeam']) ?? const {};
            final name = (ct['name'] ?? 'A team').toString();
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
              decoration: BoxDecoration(
                color: AppPal.card,
                borderRadius: const BorderRadius.all(Radius.circular(16)),
              ),
              child: Row(children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => _open(b),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w800, color: AppPal.text)),
                      const Text('challenged your team',
                          style: TextStyle(fontSize: 11.5, color: Color(0xFF9E9E9E))),
                    ]),
                  ),
                ),
                OutlinedButton(
                  onPressed: _incBusy ? null : () => _respondIncoming(b, accept: false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    side: const BorderSide(color: Colors.redAccent),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Decline'),
                ),
                const SizedBox(width: 6),
                ElevatedButton(
                  onPressed: _incBusy ? null : () => _respondIncoming(b, accept: true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDD7BDF),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Accept ✓'),
                ),
              ]),
            );
          }),
        ],
      ),
    );
  }

  Future<void> _open(Map<String, dynamic> m) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MatchDetailScreen(matchId: m['id'].toString()),
      ),
    );
    if (mounted) { _load(); _loadIncoming(); }
  }

  Future<void> _openArena() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const BattleArenaScreen()),
    );
    if (mounted) { _load(); _loadIncoming(); }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _header(),
        _incomingBanner(),
        _tabBar(),
        Expanded(
          child: TabBarView(
            controller: _tab,
            children: List.generate(3, (_) => _body()),
          ),
        ),
      ],
    );
  }

  // ── header ───────────────────────────────────────────────────────────────
  Widget _header() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
          16, MediaQuery.of(context).padding.top + 12, 16, 16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFDD7BDF), Color(0xFFB3BFFF)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Matches 🪁',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900)),
                // City dropdown trigger
                GestureDetector(
                  onTap: _showCityPicker,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.location_on_rounded,
                          color: Colors.white70, size: 13),
                      const SizedBox(width: 3),
                      Text(
                        _cityDisplayLabel,
                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.keyboard_arrow_down_rounded,
                          color: Colors.white70, size: 16),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Live count badge
          if ((_counts['live'] ?? 0) > 0)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: const BoxDecoration(
                color: Color(0xFFEF4444),
                borderRadius: BorderRadius.all(Radius.circular(8)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(radius: 3, backgroundColor: AppPal.card),
                  const SizedBox(width: 5),
                  Text('${_counts['live']} LIVE',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w900)),
                ],
              ),
            ),

          // Start Battle / Arena button
          GestureDetector(
            onTap: _openArena,
            child: Stack(clipBehavior: Clip.none, children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.add_circle_outline_rounded,
                    color: Colors.white, size: 24),
              ),
              if (_incoming.isNotEmpty)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444),
                      borderRadius: const BorderRadius.all(Radius.circular(10)),
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: Text('${_incoming.length}',
                        style: const TextStyle(
                            color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
                  ),
                ),
            ]),
          ),
        ],
      ),
    );
  }

  // ── tab bar ──────────────────────────────────────────────────────────────
  Widget _tabBar() {
    return Container(
      color: AppPal.card,
      child: TabBar(
        controller: _tab,
        labelColor: const Color(0xFFDD7BDF),
        unselectedLabelColor: const Color(0xFF9E9E9E),
        indicatorColor: const Color(0xFFDD7BDF),
        indicatorWeight: 2.5,
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
        tabs: List.generate(3, (i) {
          final countKey = _statuses[i];
          final count = _counts[countKey];
          return Tab(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_icons[i], size: 15),
                const SizedBox(width: 5),
                Text(_labels[i]),
                if (count != null && count > 0) ...[
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: i == 1
                          ? const Color(0xFFEF4444)
                          : const Color(0xFFDD7BDF),
                      borderRadius: const BorderRadius.all(Radius.circular(10)),
                    ),
                    child: Text('$count',
                        style: const TextStyle(
                            fontSize: 9,
                            color: Colors.white,
                            fontWeight: FontWeight.w900)),
                  ),
                ],
              ],
            ),
          );
        }),
      ),
    );
  }

  // ── body ─────────────────────────────────────────────────────────────────
  Widget _body() {
    if (_loading) {
      return const Center(
          child: CircularProgressIndicator(color: Color(0xFFDD7BDF)));
    }
    if (_error != null) {
      return _centred(Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.wifi_off_rounded, size: 56, color: Color(0xFFCCCCCC)),
          const SizedBox(height: 10),
          Text(_error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF9E9E9E))),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: _load,
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFDD7BDF),
              side: const BorderSide(color: Color(0xFFDD7BDF)),
            ),
            child: const Text('Retry'),
          ),
        ],
      ));
    }
    if (_items.isEmpty) {
      final emptyMsg = _cityDisplayLabel == 'All Cities'
          ? 'No ${_labels[_tab.index].toLowerCase()} matches anywhere.'
          : 'No ${_labels[_tab.index].toLowerCase()} matches in $_cityDisplayLabel.';
      return _centred(Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.sports_score_rounded, size: 60, color: Color(0xFFDDBBDD)),
          const SizedBox(height: 12),
          Text(
            'No ${_labels[_tab.index].toLowerCase()} matches',
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.w800, color: AppPal.text),
          ),
          const SizedBox(height: 6),
          Text(
            emptyMsg,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Color(0xFF9E9E9E)),
          ),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            onPressed: _openArena,
            icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
            label: const Text('Start a Battle'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDD7BDF),
              foregroundColor: Colors.white,
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
            ),
          ),
        ],
      ));
    }

    return RefreshIndicator(
      color: const Color(0xFFDD7BDF),
      onRefresh: () => _load(),
      child: ListView.builder(
        padding: EdgeInsets.fromLTRB(16, 14, 16, widget.bottomPadding + 10),
        itemCount: _items.length + (_hasMore ? 1 : 0),
        itemBuilder: (ctx, i) {
          if (i == _items.length) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: TextButton(
                  onPressed: _loadingMore ? null : () => _load(more: true),
                  child: _loadingMore
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Color(0xFFDD7BDF)))
                      : const Text('Load more',
                          style: TextStyle(color: Color(0xFFDD7BDF))),
                ),
              ),
            );
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: MatchCard(
              match: _items[i],
              onTap: () => _open(_items[i]),
              onLeaderboard: () => showLeaderboardSheet(context),
            ),
          );
        },
      ),
    );
  }

  Widget _centred(Widget child) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: child,
        ),
      );
}
