import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../utils/app_strings.dart';
import '../services/app_settings.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import 'login_screen.dart';
import 'teams_hub_screen.dart';
import 'team_detail_screen.dart';
import '../services/search_service.dart';
import '../services/weather_service.dart';
import '../services/shop_service.dart';
import '../services/sample_data.dart';
import '../widgets/search_results.dart';
import '../widgets/weather_sheet.dart';
import '../services/battle_service.dart';
import '../widgets/match_card.dart';
import '../widgets/leaderboard_sheet.dart';
import '../widgets/shop_widgets.dart';
import 'match_detail_screen.dart';
import 'matches_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import 'shop_screen.dart';
import 'associations_screen.dart';
import 'blog_screens.dart';
import 'product_detail_screen.dart';
import 'more_menu_screen.dart';
import 'info_pages.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // ---- Theme-aware colours (light / dark) ----
  bool get _dark => AppSettings.instance.isDark;
  Color get _pageBg => _dark ? const Color(0xFF14111A) : AppPal.pageBg;
  Color get _card => _dark ? const Color(0xFF221D2B) : Colors.white;
  Color get _text => _dark ? const Color(0xFFF4EEF8) : AppPal.text;
  Color get _tint => _dark ? const Color(0xFF3A2447) : AppPal.tint;
  Color get _soft => _dark ? const Color(0xFF2C2636) : AppPal.soft;
  Color get _line => _dark ? const Color(0xFF3A3345) : AppPal.line;
  static const _navHeight = 74.0;
  static const _pink = Color(0xFFDD7BDF);
  static const _purple = Color(0xFFB3BFFF);

  // Tabs: 0 Home | 1 Matches (centre) | 2 Team | 3 Shop | 4 Associations
  int _selectedIndex = 0;
  Map<String, dynamic>? _user;

  // ---- Search ----
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  Timer? _debounce;
  int _searchSeq = 0;
  String _query = '';
  bool _searchLoading = false;
  String? _searchError;
  Map<String, dynamic>? _searchData;

  bool _searchOpen = false;

  bool get _searchActive => _selectedIndex == 0 && _query.trim().isNotEmpty;

  // ---- Matches near you (slider) ----
  List<Map<String, dynamic>> _matches = [];
  int _liveCount = 0;
  int _upcomingCount = 0;
  bool _matchesLoading = true;
  String? _matchesError;
  String _matchesCity = '';
  bool _matchesLoaded = false;
  final _pageCtrl = PageController(viewportFraction: 0.92);
  int _page = 0;
  Timer? _slideTimer;

  // ---- Shop + Blog (home sections) ----
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _posts = [];
  bool _shopLoading = true;
  bool _blogLoading = true;
  String? _shopError;
  String? _blogError;

  // ---- Notifications (bell badge) ----
  int _unread = 0;

  // ---- Weather ----
  WeatherInfo? _weather;
  String _weatherCity = '';
  Timer? _weatherTimer;

  String get _weatherLabel {
    if (_weather == null) return 'Weather'.tr;
    return '${_weather!.temp.round()}° ${_weather!.condition}';
  }

  @override
  void initState() {
    super.initState();
    AppSettings.instance.addListener(_onSettings);
    _loadUser();
    // First launch: show the step-by-step getting-started guide once
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) OnboardingScreen.maybeShow(context);
    });
    NotificationService.registerToken();
    _loadUnread();
    _loadShop();
    _loadBlog();
    _weatherTimer = Timer.periodic(
      const Duration(minutes: 15),
      (_) => _loadWeather(force: true),
    );
    _slideTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || _matches.length < 2 || !_pageCtrl.hasClients) return;
      final next = (_page + 1) % _matches.length;
      _pageCtrl.animateToPage(next,
          duration: const Duration(milliseconds: 450), curve: Curves.easeInOutCubic);
    });
  }

  @override
  void dispose() {
    AppSettings.instance.removeListener(_onSettings);
    _debounce?.cancel();
    _weatherTimer?.cancel();
    _slideTimer?.cancel();
    _pageCtrl.dispose();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onSettings() {
    if (mounted) setState(() {});
  }

  // ------------------------------------------------------------------
  // DATA
  // ------------------------------------------------------------------
  Future<void> _loadUnread() async {
    final res = await BattleService.unreadNotifications();
    if (!mounted || res['success'] != true) return;
    setState(() => _unread = (res['unreadCount'] as num?)?.toInt() ?? 0);
  }

  Future<void> _openNotifications() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NotificationsScreen()),
    );
    if (!mounted) return;
    _loadUnread();
    _loadMatches(force: true);
  }

  Future<void> _loadUser() async {
    final local = await AuthService.getCurrentUser();
    if (mounted) {
      setState(() => _user = local);
      _loadWeather();
      _loadMatches();
    }
    final fresh = await AuthService.refreshMe();
    if (fresh != null && mounted) {
      setState(() => _user = fresh);
      _loadWeather();
      _loadMatches();
    }
  }

  Future<void> _loadMatches({bool force = false}) async {
    final city = (_user?['city'] ?? '').toString().trim();
    if (!force && _matchesLoaded && city == _matchesCity) return;
    _matchesCity = city;
    if (mounted) setState(() => _matchesLoading = _matches.isEmpty || force);

    final results = await Future.wait([
      BattleService.nearby(city: city, status: 'live', limit: 10),
      BattleService.nearby(city: city, status: 'upcoming', limit: 10),
    ]);
    if (!mounted || city != _matchesCity) return;

    final live = results[0];
    final upcoming = results[1];
    if (live['success'] != true && upcoming['success'] != true) {
      setState(() {
        _matchesError = (live['message'] ?? upcoming['message'] ?? 'Could not load matches').toString();
        _matchesLoading = false;
      });
      return;
    }
    final counts = BattleService.asMap((upcoming['success'] == true ? upcoming : live)['counts']) ?? {};
    setState(() {
      _matches = [
        ...BattleService.asList(live['battles']),
        ...BattleService.asList(upcoming['battles']),
      ];
      _liveCount = (counts['live'] as num?)?.toInt() ?? 0;
      _upcomingCount = (counts['upcoming'] as num?)?.toInt() ?? 0;
      _matchesError = null;
      _matchesLoading = false;
      _matchesLoaded = true;
      if (_page >= _matches.length) _page = 0;
    });
  }

  Future<void> _loadShop() async {
    final res = await ShopService.products(featured: true, limit: 8);
    if (!mounted) return;
    setState(() {
      _shopLoading = false;
      if (res['success'] == true) {
        _products = ShopService.asList(res['products']);
        _shopError = null;
      } else {
        _shopError = (res['message'] ?? 'Could not load shop').toString();
      }
      // Nothing from the backend -> show demo products so the slider is never empty
      if (_products.isEmpty) {
        _products = SampleData.products();
        _shopError = null;
      }
    });
  }

  Future<void> _loadBlog() async {
    final res = await ShopService.posts(limit: 5);
    if (!mounted) return;
    setState(() {
      _blogLoading = false;
      if (res['success'] == true) {
        _posts = ShopService.asList(res['posts']);
        _blogError = null;
      } else {
        _blogError = (res['message'] ?? 'Could not load blog').toString();
      }
      if (_posts.isEmpty) {
        _posts = SampleData.posts().take(3).toList();
        _blogError = null;
      }
    });
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      _loadUser(),
      _loadMatches(force: true),
      _loadShop(),
      _loadBlog(),
      _loadUnread(),
    ]);
  }

  Future<void> _openMatch(Map<String, dynamic> m) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => MatchDetailScreen(matchId: m['id'].toString())),
    );
    if (mounted) _loadMatches(force: true);
  }

  Future<void> _loadWeather({bool force = false}) async {
    final city = (_user?['city'] ?? '').toString().trim();
    if (city.isEmpty) {
      if (_weather != null && mounted) setState(() => _weather = null);
      _weatherCity = '';
      return;
    }
    if (!force && city == _weatherCity && _weather != null) return;
    _weatherCity = city;
    try {
      final w = await WeatherService.forCity(city, force: force);
      if (!mounted || city != _weatherCity) return;
      setState(() => _weather = w);
    } catch (_) {}
  }

  void _openWeather() {
    showWeatherSheet(context, city: (_user?['city'] ?? '').toString());
  }

  // ---- Search ----
  void _onQueryChanged(String v) {
    _debounce?.cancel();
    final q = v.trim();
    setState(() {
      _query = v;
      _searchError = null;
      if (q.length < SearchService.minLength) {
        _searchSeq++;
        _searchData = null;
        _searchLoading = false;
      } else {
        _searchLoading = true;
      }
    });
    if (q.length >= SearchService.minLength) {
      _debounce = Timer(const Duration(milliseconds: 350), () => _runSearch(q));
    }
  }

  Future<void> _runSearch(String q) async {
    final seq = ++_searchSeq;
    final res = await SearchService.search(q);
    if (!mounted || seq != _searchSeq) return;
    setState(() {
      _searchLoading = false;
      if (res['success'] == true) {
        _searchData = res;
        _searchError = null;
      } else {
        _searchError = (res['message'] ?? 'Could not complete the search').toString();
      }
    });
  }

  void _openSearchBar() {
    setState(() => _searchOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchSeq++;
    _searchCtrl.clear();
    _searchFocus.unfocus();
    setState(() {
      _searchOpen = false;
      _query = '';
      _searchData = null;
      _searchError = null;
      _searchLoading = false;
    });
  }

  Future<void> _openTeam(String id) async {
    _searchFocus.unfocus();
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => TeamDetailScreen(teamId: id)),
    );
    if (mounted) _loadUser();
  }

  Future<void> _openProfileSheet() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileScreen(
          onLogout: () {
            if (!mounted) return;
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (_) => const LoginScreen()),
              (route) => false,
            );
          },
        ),
      ),
    );
    if (mounted) _loadUser();
  }

  void _goTab(int i) {
    if (i != 0 && _query.isNotEmpty) _clearSearch();
    setState(() => _selectedIndex = i);
  }

  // ------------------------------------------------------------------
  // BUILD
  // ------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;
    final pad = _navHeight + bottomInset + 40;
    return PopScope(
      canPop: !_searchActive,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _clearSearch();
      },
      child: Scaffold(
        backgroundColor: _pageBg,
        body: Stack(
          children: [
            Positioned.fill(
              child: switch (_selectedIndex) {
                0 => _buildHomeTab(bottomInset),
                1 => MatchesScreen(
                    key: ValueKey('matches-${(_user?['city'] ?? '')}'),
                    city: (_user?['city'] ?? '').toString(),
                    bottomPadding: pad,
                  ),
                2 => TeamsHubScreen(bottomPadding: pad, onChanged: _loadUser),
                3 => ShopScreen(bottomPadding: pad),
                _ => AssociationsScreen(bottomPadding: pad),
              },
            ),
            if (!keyboardOpen)
              Positioned(left: 0, right: 0, bottom: 0, child: _buildBottomNav(bottomInset)),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------
  // HOME TAB
  // ------------------------------------------------------------------
  Widget _buildHomeTab(double bottomInset) {
    return RefreshIndicator(
      color: AppColors.primaryPink,
      edgeOffset: MediaQuery.of(context).padding.top + 20,
      onRefresh: _refreshAll,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.only(bottom: _navHeight + bottomInset + 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            if (_searchActive)
              SearchResults(
                query: _query,
                loading: _searchLoading,
                error: _searchError,
                data: _searchData,
                onTeamTap: _openTeam,
              )
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 16, 14, 0),
                child: _buildPlayerCard(),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: _buildMatchesHeading(),
              ),
              const SizedBox(height: 10),
              _buildMatchesSlider(),
              const SizedBox(height: 26),
              _buildShopSection(),
              const SizedBox(height: 26),
              _buildBlogSection(),
            ],
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------
  // HEADER: brand row + weather + bell, and an always-visible search bar
  // ------------------------------------------------------------------
  Widget _buildHeader() {
    final top = MediaQuery.of(context).padding.top;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFFFF58A), Color(0xFFFFBBE1), Color(0xFFDD7BDF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // decorative circles
          Positioned(top: -50, right: -30, child: _bubble(170, 0.10)),
          Positioned(top: 40, left: -60, child: _bubble(130, 0.07)),
          Positioned(bottom: -40, right: 90, child: _bubble(90, 0.08)),
          // Force LTR for the header layout: logo left, actions right,
          // regardless of which language (including RTL) is selected.
          Directionality(
            textDirection: TextDirection.ltr,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, top + 12, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppPal.card,
                          borderRadius: const BorderRadius.all(Radius.circular(12)),
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black.withValues(alpha: 0.12),
                                blurRadius: 10,
                                offset: const Offset(0, 4)),
                          ],
                        ),
                        child: const GulabiLogo(size: 26),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Gulabi Charkhi',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: Color(0xFF3B1F4F),
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3),
                            ),
                            Text(
                              'Kite Battle Arena'.tr,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Color(0xFF3B1F4F), fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                      _weatherPill(),
                      const SizedBox(width: 8),
                      _bell(),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Social links row
                  Row(children: [
                    _socialLink('https://instagram.com', Icons.camera_alt_rounded, 'Instagram'),
                    const SizedBox(width: 8),
                    _socialLink('https://youtube.com', Icons.play_circle_fill_rounded, 'YouTube'),
                    const SizedBox(width: 8),
                    _socialLink('https://facebook.com', Icons.facebook_rounded, 'Facebook'),
                    const Spacer(),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    if (_searchOpen || _query.isNotEmpty)
                      Expanded(child: _searchBar())
                    else ...[
                      // small search icon  ->  language dropdown  ->  theme button
                      _headerIconButton(Icons.search_rounded, 'Search'.tr, _openSearchBar),
                      const SizedBox(width: 8),
                      _languageDropdown(),
                      const SizedBox(width: 8),
                      _themeButton(),
                      const Spacer(),
                    ],
                    const SizedBox(width: 10),
                    _menuButton(),
                  ]),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bubble(double size, double alpha) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
              shape: BoxShape.circle, color: Colors.white.withValues(alpha: alpha)),
        ),
      );

  Widget _weatherPill() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _openWeather,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.22),
          borderRadius: const BorderRadius.all(Radius.circular(12)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_weather?.icon ?? Icons.cloud_outlined, color: const Color(0xFF3B1F4F), size: 18),
            const SizedBox(width: 5),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 74),
              child: Text(
                _weatherLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFF3B1F4F), fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _socialLink(String url, IconData icon, String label) {
    return Tooltip(
      message: label,
      child: GestureDetector(
        onTap: () async {
          // Open social link
        },
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.18),
            borderRadius: const BorderRadius.all(Radius.circular(12)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: const Color(0xFF3B1F4F), size: 14),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF3B1F4F),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _headerIconButton(IconData icon, String tooltip, VoidCallback onTap) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.25),
            borderRadius: const BorderRadius.all(Radius.circular(12)),
          ),
          child: Icon(icon, color: const Color(0xFF3B1F4F), size: 22),
        ),
      ),
    );
  }

  /// Language dropdown (next to the search icon)
  Widget _languageDropdown() {
    final cur = AppSettings.instance.lang;
    return PopupMenuButton<String>(
      tooltip: 'Language'.tr,
      offset: const Offset(0, 48),
      color: _card,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
      onSelected: (code) => AppSettings.instance.setLanguage(code),
      itemBuilder: (_) => [
        for (final l in AppSettings.languages)
          PopupMenuItem<String>(
            value: l.code,
            height: 44,
            // Always LTR + left-aligned so names never flip in RTL mode
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l.name,
                      textAlign: TextAlign.left,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: l.code == cur ? FontWeight.w800 : FontWeight.w500,
                        color: l.code == cur ? _pink : _text,
                      ),
                    ),
                  ),
                  if (l.code == cur) const Icon(Icons.check_rounded, size: 18, color: _pink),
                ],
              ),
            ),
          ),
      ],
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.25),
          borderRadius: const BorderRadius.all(Radius.circular(14)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.language_rounded, color: Color(0xFF3B1F4F), size: 20),
            const SizedBox(width: 5),
            Text(cur.toUpperCase(),
                style: const TextStyle(color: Color(0xFF3B1F4F), fontSize: 12.5, fontWeight: FontWeight.w800)),
            const Icon(Icons.arrow_drop_down_rounded, color: Color(0xFF3B1F4F), size: 22),
          ],
        ),
      ),
    );
  }

  /// Dark / Light theme toggle
  Widget _themeButton() {
    return _headerIconButton(
      _dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
      _dark ? 'Light mode'.tr : 'Dark mode'.tr,
      () => AppSettings.instance.toggleTheme(),
    );
  }

  /// 3-line menu icon -> list of all extra pages (messages, tournaments, rules...)
  Widget _menuButton() {
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MoreMenuScreen())),
      child: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.25),
          borderRadius: const BorderRadius.all(Radius.circular(14)),
        ),
        child: const Icon(Icons.menu_rounded, color: Color(0xFF3B1F4F), size: 26),
      ),
    );
  }

  Widget _bell() {
    return GestureDetector(
      onTap: _openNotifications,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.22),
              borderRadius: const BorderRadius.all(Radius.circular(11)),
            ),
            child: const Icon(Icons.notifications_none_rounded, color: Color(0xFF3B1F4F), size: 22),
          ),
          if (_unread > 0)
            Positioned(
              right: -4,
              top: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  borderRadius: const BorderRadius.all(Radius.circular(10)),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: Text(_unread > 9 ? '9+' : '$_unread',
                    style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _searchBar() {
    return Container(
      height: 50,
      padding: const EdgeInsets.only(left: 16, right: 8),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.10), blurRadius: 16, offset: const Offset(0, 6)),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, color: _pink, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              focusNode: _searchFocus,
              onChanged: _onQueryChanged,
              textInputAction: TextInputAction.search,
              cursorColor: _pink,
              style: TextStyle(fontSize: 14.5, color: _text),
              decoration: InputDecoration(
                hintText: 'Search matches, teams, venues...'.tr,
                hintStyle: const TextStyle(fontSize: 13.5, color: AppColors.textGrey),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          GestureDetector(
              onTap: _clearSearch,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(color: _tint, shape: BoxShape.circle),
                child: const Icon(Icons.close_rounded, color: _pink, size: 18),
              ),
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // PLAYER CARD (all values come from the backend user object)
  // ------------------------------------------------------------------
  ImageProvider? _photo(String? p) {
    if (p == null || p.isEmpty) return null;
    try {
      if (p.startsWith('http')) return NetworkImage(p);
      final b64 = p.contains(',') ? p.split(',').last : p;
      return MemoryImage(base64Decode(b64));
    } catch (_) {
      return null;
    }
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning'.tr;
    if (h < 17) return 'Good afternoon'.tr;
    return 'Good evening'.tr;
  }

  Widget _avatar(double size, String name, ImageProvider? photo) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(3),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [_pink, _purple],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _tint,
          border: Border.all(color: _card, width: 2),
          image: photo == null ? null : DecorationImage(image: photo, fit: BoxFit.cover),
        ),
        alignment: Alignment.center,
        child: photo == null
            ? Text(_initials(name),
                style: TextStyle(
                    fontSize: size * 0.32, fontWeight: FontWeight.w900, color: AppColors.primaryPink))
            : null,
      ),
    );
  }

  Widget _buildPlayerCard() {
    final u = _user;
    final name = (u?['name'] ?? u?['playerName'] ?? 'Player'.tr).toString();
    final city = (u?['city'] ?? '').toString().trim();
    final fedId = (u?['federationId'] ?? '').toString();
    final team = u?['team'] is Map ? Map<String, dynamic>.from(u!['team']) : null;
    final stats = u?['stats'] is Map ? Map<String, dynamic>.from(u!['stats']) : <String, dynamic>{};
    final matches = (stats['matches'] as num?)?.toInt() ?? 0;
    final wins = (stats['wins'] as num?)?.toInt() ?? 0;
    final cuts = (stats['cuts'] as num?)?.toInt() ?? 0;
    final rank = (stats['rank'] as num?)?.toInt();
    final winRate = matches > 0 ? (wins / matches).clamp(0.0, 1.0) : 0.0;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: _dark ? _card : const Color(0xFFFFF58A),
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        boxShadow: [
          BoxShadow(color: _purple.withValues(alpha: 0.12), blurRadius: 22, offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: _openProfileSheet,
                child: _avatar(66, name, _photo(u?['profilePhoto']?.toString())),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${_greeting()} 👋',
                        style: const TextStyle(color: AppColors.textGrey, fontSize: 12)),
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 21, color: _text, letterSpacing: -0.4),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      children: [
                        if (fedId.isNotEmpty)
                          _chip(Icons.verified_rounded, fedId, const Color(0xFF16A34A), AppPal.greenBg),
                        if (city.isNotEmpty)
                          _chip(Icons.location_on_rounded, city, AppColors.primaryPurple, AppPal.tintPurple),
                      ],
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: _openProfileSheet,
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(color: _tint, shape: BoxShape.circle),
                  child: const Icon(Icons.edit_outlined, color: AppColors.primaryPink, size: 18),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Team strip
          GestureDetector(
            onTap: () => _goTab(2),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: team != null ? _soft : _tint,
                borderRadius: const BorderRadius.all(Radius.circular(12)),
              ),
              child: Row(
                children: [
                  Icon(team != null ? Icons.shield_rounded : Icons.group_add_rounded,
                      size: 18, color: AppColors.primaryPink),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      team != null
                          ? '${team['name']}${(team['tag'] ?? '').toString().isNotEmpty ? '  •  ${team['tag']}' : ''}'
                          : 'You are not in a team yet — create or join one',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: team != null ? _text : AppColors.primaryPink,
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textGrey),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _stat('$matches', 'Matches'),
              _statDivider(),
              _stat('$wins', 'Wins'),
              _statDivider(),
              _stat('$cuts', 'Cuts'),
              _statDivider(),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => showLeaderboardSheet(context),
                  child: Column(
                    children: [
                      Text(
                        rank == null ? '—' : '#$rank',
                        style: const TextStyle(
                            fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.primaryPink),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Rank'.tr, style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
                          const Icon(Icons.chevron_right_rounded, size: 14, color: AppColors.primaryPink),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (matches > 0) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Text('Win rate'.tr,
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textGrey, fontWeight: FontWeight.w600)),
                const SizedBox(width: 10),
                Expanded(
                  child: ClipRRect(
                    borderRadius: const BorderRadius.all(Radius.circular(6)),
                    child: LinearProgressIndicator(
                      value: winRate,
                      minHeight: 7,
                      backgroundColor: _dark ? const Color(0xFF3A3345) : AppPal.line,
                      valueColor: const AlwaysStoppedAnimation<Color>(_pink),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text('${(winRate * 100).round()}%',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _text)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _chip(IconData icon, String text, Color fg, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: const BorderRadius.all(Radius.circular(8))),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 3),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg)),
          ),
        ],
      ),
    );
  }

  Widget _stat(String value, String label) {
    return Expanded(
      child: Column(
        children: [
          Text(value,
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: _text)),
          const SizedBox(height: 2),
          Text(label.tr, style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
        ],
      ),
    );
  }

  Widget _statDivider() => Container(width: 1, height: 30, color: _line);

  // ------------------------------------------------------------------
  // MATCHES NEAR YOU  — one card per screen, swipe / auto slider
  // ------------------------------------------------------------------
  Widget _buildMatchesHeading() {
    final city = (_user?['city'] ?? '').toString().trim();
    String sub;
    if (_matchesLoading && _matches.isEmpty) {
      sub = 'Loading...'.tr;
    } else if (_matches.isEmpty) {
      sub = city.isEmpty ? 'No matches found'.tr : 'No matches in $city right now';
    } else {
      sub = '$_liveCount live • $_upcomingCount upcoming${city.isEmpty ? '' : ' in $city'}';
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Matches near you'.tr,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: _text)),
              const SizedBox(height: 2),
              Text(sub, style: const TextStyle(color: AppColors.textGrey, fontSize: 12.5)),
            ],
          ),
        ),
        GestureDetector(
          onTap: () => _goTab(1),
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('View All →'.tr,
                style: const TextStyle(color: AppColors.primaryPink, fontSize: 13.5, fontWeight: FontWeight.w700)),
          ),
        ),
      ],
    );
  }

  Widget _buildMatchesSlider() {
    if (_matchesLoading && _matches.isEmpty) {
      return const SizedBox(
        height: 140,
        child: Center(child: CircularProgressIndicator(color: AppColors.primaryPink)),
      );
    }
    if (_matchesError != null && _matches.isEmpty) {
      return _matchesMessage(Icons.wifi_off_rounded, _matchesError!, retry: true);
    }
    if (_matches.isEmpty) {
      return _matchesMessage(
        Icons.sports_score_rounded,
        'There are no live or upcoming matches right now. It will show up here when a team captain challenges a team.',
      );
    }
    return Column(
      children: [
        SizedBox(
          height: 252,
          child: PageView.builder(
            controller: _pageCtrl,
            itemCount: _matches.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) => Padding(
              padding: const EdgeInsets.fromLTRB(5, 4, 5, 14),
              child: MatchCard(
                match: _matches[i],
                onTap: () => _openMatch(_matches[i]),
                onLeaderboard: () => showLeaderboardSheet(context),
              ),
            ),
          ),
        ),
        if (_matches.length > 1)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_matches.length, (i) {
              final on = i == _page;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: on ? 22 : 7,
                height: 7,
                decoration: BoxDecoration(
                  gradient: on ? const LinearGradient(colors: [_pink, _purple]) : null,
                  color: on ? null : (_dark ? const Color(0xFF4A4256) : const Color(0xFFE5CFE0)),
                  borderRadius: const BorderRadius.all(Radius.circular(4)),
                ),
              );
            }),
          ),
      ],
    );
  }

  Widget _matchesMessage(IconData icon, String text, {bool retry = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: _card, borderRadius: const BorderRadius.all(Radius.circular(16))),
        child: Column(
          children: [
            Icon(icon, size: 36, color: AppColors.primaryPink.withValues(alpha: 0.5)),
            const SizedBox(height: 8),
            Text(text,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textGrey, fontSize: 13, height: 1.35)),
            if (retry)
              TextButton(
                onPressed: () => _loadMatches(force: true),
                child: Text('Retry'.tr, style: const TextStyle(color: AppColors.primaryPink)),
              ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------
  // SHOP SECTION (dynamic: GET /api/shop/products?featured=1)
  // ------------------------------------------------------------------
  Widget _sectionHead(String title, String sub, VoidCallback onAll) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title.tr,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: _text)),
                Text(sub.tr, style: const TextStyle(color: AppColors.textGrey, fontSize: 12.5)),
              ],
            ),
          ),
          GestureDetector(
            onTap: onAll,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text('View All →'.tr,
                  style: const TextStyle(color: AppColors.primaryPink, fontSize: 13.5, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShopSection() {
    int maxOff = 0;
    for (final p in _products) {
      final d = discountPct(p);
      if (d > maxOff) maxOff = d;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHead('Kite Shop', 'Gear up for the season', () => _goTab(3)),
        const SizedBox(height: 12),
        if (maxOff > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: GestureDetector(
              onTap: () => _goTab(3),
              child: Container(
                height: 84,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFB3BFFF), Color(0xFFDD7BDF)],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  borderRadius: const BorderRadius.all(Radius.circular(20)),
                  boxShadow: [BoxShadow(color: _pink.withValues(alpha: 0.25), blurRadius: 16, offset: const Offset(0, 6))],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('SEASON SALE'.tr,
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 10.5, letterSpacing: 1.2, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text('Up to $maxOff% off on kite gear',
                              style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      decoration: BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.all(Radius.circular(12))),
                      child: Text('Shop now'.tr,
                          style: const TextStyle(color: _pink, fontWeight: FontWeight.w800, fontSize: 12.5)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (_shopLoading)
          SizedBox(
            height: kProductCardHeight,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: 3,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, __) => Container(
                width: 164,
                decoration: BoxDecoration(color: _card.withValues(alpha: 0.7), borderRadius: const BorderRadius.all(Radius.circular(16))),
              ),
            ),
          )
        else if (_shopError != null && _products.isEmpty)
          _sectionError(_shopError!, _loadShop)
        else if (_products.isEmpty)
          _sectionError('No products yet', null)
        else
          SizedBox(
            height: kProductCardHeight + 14,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 12),
              scrollDirection: Axis.horizontal,
              itemCount: _products.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) => ProductCard(
                product: _products[i],
                width: 164,
                onTap: () => openProductPage(context, _products[i]),
              ),
            ),
          ),
      ],
    );
  }

  Widget _sectionError(String msg, VoidCallback? retry) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: _card, borderRadius: const BorderRadius.all(Radius.circular(16))),
        child: Column(
          children: [
            Text(msg.tr, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textGrey, fontSize: 13)),
            if (retry != null)
              TextButton(onPressed: retry, child: Text('Retry'.tr, style: const TextStyle(color: AppColors.primaryPink))),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------
  // BLOG SECTION (dynamic: GET /api/shop/posts)
  // ------------------------------------------------------------------
  Widget _buildBlogSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHead('Kite Blog', 'Tips, tricks & kite culture', () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const BlogListScreen()));
        }),
        const SizedBox(height: 12),
        if (_blogLoading)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Container(
              height: 300,
              decoration: BoxDecoration(color: _card.withValues(alpha: 0.7), borderRadius: const BorderRadius.all(Radius.circular(14))),
            ),
          )
        else if (_blogError != null && _posts.isEmpty)
          _sectionError(_blogError!, _loadBlog)
        else if (_posts.isEmpty)
          _sectionError('No posts yet', null)
        else
          BlogCarousel(posts: _posts, onOpen: (p) => openBlogPost(context, p)),
      ],
    );
  }

  // ------------------------------------------------------------------
  // BOTTOM NAV:  HOME | TEAM | (MATCHES raised) | SHOP | ASSOCIATIONS
  // ------------------------------------------------------------------
  Widget _buildBottomNav(double bottomInset) {
    const lift = 28.0;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
      height: _navHeight + bottomInset + lift,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: _navHeight + bottomInset,
            child: Container(
              padding: EdgeInsets.only(bottom: bottomInset),
              decoration: BoxDecoration(
                color: _card,
                borderRadius: const BorderRadius.all(Radius.circular(16)),
                boxShadow: [
                  BoxShadow(
                      color: AppColors.primaryPink.withValues(alpha: 0.12),
                      blurRadius: 18,
                      offset: const Offset(0, -4)),
                ],
              ),
              child: Row(
                children: [
                  _navItem(0, 'Home', Icons.home_outlined, Icons.home_rounded),
                  _navItem(2, 'Team', Icons.groups_outlined, Icons.groups_rounded),
                  const Expanded(child: SizedBox()), // space for the centre Matches button
                  _navItem(3, 'Shop', Icons.storefront_outlined, Icons.storefront_rounded),
                  _navItem(4, 'Associations', Icons.account_balance_outlined, Icons.account_balance_rounded),
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: lift + _navHeight,
            child: Align(
              alignment: Alignment.topCenter,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _goTab(1),
                child: SizedBox(
                  width: 84,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 62,
                        height: 62,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [Color(0xFFDD7BDF), Color(0xFFB3BFFF)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          border: Border.all(color: _card, width: 4),
                          boxShadow: [
                            BoxShadow(
                                color: AppColors.primaryPink.withValues(alpha: 0.4),
                                blurRadius: 14,
                                offset: const Offset(0, 5)),
                          ],
                        ),
                        child: const Icon(Icons.gps_fixed_rounded, color: Color(0xFF3B1F4F), size: 28),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Matches'.tr,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: _selectedIndex == 1 ? FontWeight.w800 : FontWeight.w600,
                          color: _selectedIndex == 1
                              ? AppColors.primaryPink
                              : AppColors.primaryPink.withValues(alpha: 0.85),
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
    )); // end Directionality + SizedBox
  }

  Widget _navItem(int index, String label, IconData icon, IconData activeIcon) {
    final selected = _selectedIndex == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _goTab(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? activeIcon : icon,
                size: 24, color: selected ? AppColors.primaryPink : (_dark ? const Color(0xFF8E8798) : const Color(0xFF9A93A0))),
            const SizedBox(height: 3),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label.tr,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? AppColors.primaryPink : (_dark ? const Color(0xFFB8B1C2) : const Color(0xFF6F6877)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
