import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart' hide Image;
import '../utils/dark_mode.dart';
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
import 'pench_screen.dart';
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
  // Dark mode is done for the whole app by DarkMode (utils/dark_mode.dart), so the colours here stay the light ones.
  bool get _dark => false;
  Color get _pageBg => _dark ? const Color(0xFF14111A) : AppPal.pageBg;
  Color get _card => _dark ? const Color(0xFF221D2B) : Colors.white;
  Color get _text => _dark ? const Color(0xFFF4EEF8) : AppPal.text;
  Color get _tint => _dark ? const Color(0xFF3A2447) : AppPal.tint;
  Color get _soft => _dark ? const Color(0xFF2C2636) : AppPal.soft;
  Color get _line => _dark ? const Color(0xFF3A3345) : AppPal.line;
  static const _navHeight = 74.0;
  static const _pink = AppColors.pink;
  static const _purple = AppColors.pink;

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
            const Positioned.fill(
                child: PastelBackground(topBubbles: false, bottomDecor: false, child: SizedBox.shrink())),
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
      color: AppColors.ink,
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
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                child: _buildPlayerCard(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: PenchBanner(
                  onTap: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => const PenchHomeScreen())),
                ),
              ),
              _buildSaleBanner(),
              const SizedBox(height: 34),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _buildMatchesHeading(),
              ),
              const SizedBox(height: 14),
              _buildMatchesSlider(),
              const SizedBox(height: 34),
              _buildShopSection(),
              const SizedBox(height: 34),
              _buildBlogSection(),
            ],
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------
  // HEADER: logo + name + weather + bell, quick actions, welcome text, kite
  // ------------------------------------------------------------------
  Widget _buildHeader() {
    final top = MediaQuery.of(context).padding.top;
    final searching = _searchOpen || _query.isNotEmpty;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (!searching)
          Positioned(
            top: top + 62,
            right: 0,
            child: const IgnorePointer(child: _HomeSky()),
          ),
        // Force LTR for the header layout: logo left, actions right,
        // regardless of which language (including RTL) is selected.
        Directionality(
          textDirection: TextDirection.ltr,
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, top + 12, 20, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: const BorderRadius.all(Radius.circular(18)),
                        boxShadow: AppPal.shadow,
                      ),
                      child: const GulabiLogo(size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Gulabi Charkhi',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: AppColors.ink,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3),
                          ),
                          Text(
                            'Kite Battle Arena'.tr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: AppColors.ink, fontSize: 12, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _weatherPill(),
                    const SizedBox(width: 8),
                    _bell(),
                  ],
                ),
                const SizedBox(height: 12),
                Row(children: [
                  if (searching)
                    Expanded(child: _searchBar())
                  else ...[
                    // search icon -> language dropdown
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
                if (!searching) _buildWelcome(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// "Welcome back  /  Riya 👋  /  Let's fly the kites!"
  Widget _buildWelcome() {
    final full = (_user?['name'] ?? _user?['playerName'] ?? 'Player'.tr).toString().trim();
    final first = full.isEmpty ? 'Player'.tr : full.split(RegExp(r'\s+')).first;
    return Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 6, right: 130),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('Welcome'.tr,
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w500, color: Color(0xFF6B3FD6))),
              const SizedBox(width: 6),
              Text('back'.tr,
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: AppColors.ink)),
            ],
          ),
          Text('$first 👋',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 34, height: 1.15, fontWeight: FontWeight.w800, color: AppColors.ink, letterSpacing: -0.6)),
          const SizedBox(height: 4),
          Text("Let's fly the kites!".tr,
              style: const TextStyle(fontSize: 15, color: AppColors.muted, fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          Container(
            width: 150,
            height: 3,
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [AppColors.pinkSoft, Color(0x00FFB9DC)]),
              borderRadius: BorderRadius.all(Radius.circular(2)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _weatherPill() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _openWeather,
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.7),
          borderRadius: const BorderRadius.all(Radius.circular(23)),
          border: Border.all(color: Colors.white),
          boxShadow: AppPal.shadow,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_weather?.icon ?? Icons.cloud_outlined, color: AppColors.ink, size: 22),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 82),
              child: Text(
                _weatherLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.ink, fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ],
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
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: AppPal.shadow,
          ),
          child: Icon(icon, color: AppColors.ink, size: 22),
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
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(18))),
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
                        color: l.code == cur ? AppColors.pink : _text,
                      ),
                    ),
                  ),
                  if (l.code == cur) const Icon(Icons.check_rounded, size: 18, color: AppColors.pink),
                ],
              ),
            ),
          ),
      ],
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.all(Radius.circular(22)),
          boxShadow: AppPal.shadow,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.language_rounded, color: AppColors.ink, size: 20),
            const SizedBox(width: 5),
            Text(cur.toUpperCase(),
                style: const TextStyle(color: AppColors.ink, fontSize: 12.5, fontWeight: FontWeight.w800)),
            const Icon(Icons.arrow_drop_down_rounded, color: AppColors.ink, size: 22),
          ],
        ),
      ),
    );
  }

  /// Dark / Light theme toggle
  Widget _themeButton() {
    final dark = AppSettings.instance.isDark;
    return GestureDetector(
      onTap: () => AppSettings.instance.toggleTheme(),
      child: Tooltip(
        message: (dark ? 'Light mode' : 'Dark mode').tr,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: AppPal.shadow,
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            transitionBuilder: (c, a) => RotationTransition(
                turns: Tween(begin: 0.75, end: 1.0).animate(a), child: FadeTransition(opacity: a, child: c)),
            child: Icon(
              dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              key: ValueKey(dark),
              color: AppColors.ink,
              size: 22,
            ),
          ),
        ),
      ),
    );
  }

  /// 3-line menu icon -> list of all extra pages (messages, tournaments, rules...)
  Widget _menuButton() {
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MoreMenuScreen())),
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: AppPal.shadow,
        ),
        child: const Icon(Icons.menu_rounded, color: AppColors.ink, size: 25),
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
            width: 46,
            height: 46,
            decoration: const BoxDecoration(
              color: Color(0xFFE9E1FF),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.notifications_none_rounded, color: AppColors.ink, size: 23),
          ),
          if (_unread > 0)
            Positioned(
              right: -3,
              top: -3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.pink,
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
          BoxShadow(color: AppColors.ink.withValues(alpha: 0.10), blurRadius: 16, offset: const Offset(0, 6)),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, color: AppColors.ink, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              focusNode: _searchFocus,
              onChanged: _onQueryChanged,
              textInputAction: TextInputAction.search,
              cursorColor: AppColors.ink,
              style: TextStyle(fontSize: 14.5, color: _text),
              decoration: InputDecoration(
                hintText: 'Search matches, teams, venues...'.tr,
                hintStyle: const TextStyle(fontSize: 13.5, color: AppColors.ink),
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
                child: const Icon(Icons.close_rounded, color: AppColors.ink, size: 18),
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
        gradient: AppColors.gradient,
      ),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _tint,
          border: Border.all(color: _card, width: 2),
        ),
        alignment: Alignment.center,
        child: photo == null
            ? Text(_initials(name),
                style: TextStyle(
                    fontSize: size * 0.32, fontWeight: FontWeight.w900, color: AppColors.ink))
            : ClipOval(
                child: Image.provider(photo,
                    width: double.infinity, height: double.infinity, fit: BoxFit.cover)),
      ),
    );
  }

  /// Beginner / Intermediate / Pro  (from the number of matches played)
  String _level(int matches) {
    if (matches >= 30) return 'Pro';
    if (matches >= 10) return 'Intermediate';
    return 'Beginner';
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
    final teamLine = team != null
        ? '${team['name']}${(team['tag'] ?? '').toString().isNotEmpty ? '  •  ${team['tag']}' : ''}'
        : 'You are not in a team yet — create or join one';

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: const BorderRadius.all(Radius.circular(26)),
        boxShadow: AppPal.shadow,
      ),
      child: Column(
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: _openProfileSheet,
                child: _avatar(72, name, _photo(u?['profilePhoto']?.toString())),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      children: [
                        _chip(Icons.workspace_premium_rounded, _level(matches).tr, AppColors.pink, AppPal.tint),
                        if (fedId.isNotEmpty)
                          _chip(Icons.verified_rounded, fedId, AppColors.inkSoft, AppPal.tintPurple),
                        if (city.isNotEmpty)
                          _chip(Icons.location_on_rounded, city, AppColors.inkSoft, AppPal.tintPurple),
                      ],
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _goTab(2),
                      child: Row(
                        children: [
                          Icon(team != null ? Icons.shield_rounded : Icons.group_add_rounded,
                              size: 16, color: AppColors.pink),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              teamLine,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: _openProfileSheet,
                child: const Padding(
                  padding: EdgeInsets.only(left: 6),
                  child: Icon(Icons.chevron_right_rounded, color: AppColors.ink, size: 28),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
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
                            fontSize: 21, fontWeight: FontWeight.w800, color: AppColors.ink),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Rank'.tr, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                          const Icon(Icons.chevron_right_rounded, size: 15, color: AppColors.muted),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (matches > 0) ...[
            const SizedBox(height: 18),
            Row(
              children: [
                Text('Win rate'.tr,
                    style: const TextStyle(fontSize: 13, color: AppColors.ink, fontWeight: FontWeight.w500)),
                const SizedBox(width: 12),
                Expanded(
                  child: ClipRRect(
                    borderRadius: const BorderRadius.all(Radius.circular(8)),
                    child: LinearProgressIndicator(
                      value: winRate,
                      minHeight: 9,
                      backgroundColor: const Color(0xFFF1E9F7),
                      valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFD863E0)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text('${(winRate * 100).round()}%',
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppColors.ink)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// "Season Sale - Up to 34% off on Kite Gear"  (only when some product has a discount)
  Widget _buildSaleBanner() {
    int maxOff = 0;
    for (final p in _products) {
      final d = discountPct(p);
      if (d > maxOff) maxOff = d;
    }
    if (maxOff <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
      child: GestureDetector(
        onTap: () => _goTab(3),
        child: Container(
          height: 158,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFF73BA), Color(0xFFB59CFF)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: const BorderRadius.all(Radius.circular(28)),
            boxShadow: [
              BoxShadow(color: AppColors.pink.withValues(alpha: 0.22), blurRadius: 20, offset: const Offset(0, 8)),
            ],
          ),
          child: Stack(
            children: [
              const Positioned(right: -6, bottom: -4, child: IgnorePointer(child: _BannerSky())),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 120, 16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.all(Radius.circular(16)),
                      ),
                      child: Text('Season Sale'.tr,
                          style: const TextStyle(
                              color: AppColors.ink, fontSize: 13, fontWeight: FontWeight.w700)),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(children: [
                            TextSpan(text: '${'Up to'.tr} '),
                            TextSpan(text: '$maxOff% off', style: const TextStyle(color: Color(0xFFFFE08A))),
                          ]),
                          style: const TextStyle(
                              color: Colors.white, fontSize: 25, height: 1.1, fontWeight: FontWeight.w800),
                        ),
                        Text('on Kite Gear'.tr,
                            style: const TextStyle(
                                color: Colors.white, fontSize: 20, height: 1.15, fontWeight: FontWeight.w800)),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.all(Radius.circular(18)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Shop Now'.tr,
                              style: const TextStyle(
                                  color: AppColors.ink, fontSize: 14, fontWeight: FontWeight.w700)),
                          const SizedBox(width: 6),
                          const Icon(Icons.arrow_forward_rounded, size: 16, color: AppColors.ink),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String text, Color fg, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: const BorderRadius.all(Radius.circular(14))),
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
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: AppColors.ink)),
          const SizedBox(height: 2),
          Text(label.tr, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
        ],
      ),
    );
  }

  Widget _statDivider() => Container(width: 1, height: 34, color: AppColors.line);

  // ------------------------------------------------------------------
  // MATCHES NEAR YOU  — one card per screen, swipe / auto slider
  // ------------------------------------------------------------------
  Widget _buildMatchesHeading() {
    final city = (_user?['city'] ?? '').toString().trim();
    String sub = '';
    if (_matchesLoading && _matches.isEmpty) {
      sub = 'Loading...'.tr;
    } else if (_matches.isNotEmpty) {
      sub = '$_liveCount live • $_upcomingCount upcoming${city.isEmpty ? '' : ' in $city'}';
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Matches near you'.tr,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ink, letterSpacing: -0.3)),
              if (sub.isNotEmpty)
                Text(sub, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
            ],
          ),
        ),
        GestureDetector(
          onTap: () => _goTab(1),
          child: Text('View All →'.tr,
              style: const TextStyle(color: AppColors.pink, fontSize: 14.5, fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }

  Widget _buildMatchesSlider() {
    if (_matchesLoading && _matches.isEmpty) {
      return const SizedBox(
        height: 140,
        child: Center(child: CircularProgressIndicator(color: AppColors.ink)),
      );
    }
    if (_matchesError != null && _matches.isEmpty) {
      return _matchesMessage(Icons.wifi_off_rounded, _matchesError!, retry: true);
    }
    if (_matches.isEmpty) {
      final c = (_user?['city'] ?? '').toString().trim();
      return _matchesMessage(
        Icons.flag_rounded,
        c.isEmpty ? 'No matches right now' : 'No matches in $c right now',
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
                  gradient: on ? AppColors.gradient : null,
                  color: on ? null : AppColors.lavenderSoft,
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
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.9),
          borderRadius: const BorderRadius.all(Radius.circular(28)),
          boxShadow: AppPal.shadow,
        ),
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: const BoxDecoration(color: Color(0xFFF8E8F7), shape: BoxShape.circle),
              child: Icon(icon, size: 28, color: AppColors.pinkSoft),
            ),
            const SizedBox(height: 8),
            Text(text.tr,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.inkSoft, fontSize: 16, height: 1.35, fontWeight: FontWeight.w500)),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () => _loadMatches(force: true),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 10),
                decoration: const BoxDecoration(
                  color: Color(0xFFB9A2FF),
                  borderRadius: BorderRadius.all(Radius.circular(22)),
                ),
                child: Text(retry ? 'Retry'.tr : 'Check Later'.tr,
                    style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
              ),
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
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title.tr,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ink, letterSpacing: -0.3)),
                if (sub.isNotEmpty)
                  Text(sub.tr, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
              ],
            ),
          ),
          GestureDetector(
            onTap: onAll,
            child: Text('View All →'.tr,
                style: const TextStyle(color: AppColors.pink, fontSize: 14.5, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _buildShopSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHead('Kite Shop', '', () => _goTab(3)),
        const SizedBox(height: 12),
        if (_shopLoading)
          SizedBox(
            height: 128,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: 3,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, __) => Container(
                width: 176,
                decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.7),
                    borderRadius: const BorderRadius.all(Radius.circular(24))),
              ),
            ),
          )
        else if (_shopError != null && _products.isEmpty)
          _sectionError(_shopError!, _loadShop)
        else if (_products.isEmpty)
          _sectionError('No products yet', null)
        else
          SizedBox(
            height: 146,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              scrollDirection: Axis.horizontal,
              itemCount: _products.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) => _homeProductCard(_products[i]),
            ),
          ),
      ],
    );
  }

  /// Compact product card for the home page: picture + name + rating, price + Add
  Widget _homeProductCard(Map<String, dynamic> p) {
    final off = discountPct(p);
    final rating = (p['rating'] as num?)?.toDouble() ?? 0;
    final reviews = (p['reviews'] as num?)?.toInt() ?? 0;
    final mrp = (p['mrp'] as num?) ?? 0;
    final price = (p['price'] as num?) ?? 0;
    return GestureDetector(
      onTap: () => openProductPage(context, p),
      child: Container(
        width: 178,
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.94),
          borderRadius: const BorderRadius.all(Radius.circular(24)),
          boxShadow: AppPal.shadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 60,
                    height: 64,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: Padding(
                            padding: EdgeInsets.only(top: off > 0 ? 14 : 0),
                            child: ClipRRect(
                              borderRadius: const BorderRadius.all(Radius.circular(14)),
                              child: ProductPic(product: p),
                            ),
                          ),
                        ),
                        if (off > 0)
                          Positioned(
                            left: -2,
                            top: -2,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: const BoxDecoration(
                                color: AppColors.pink,
                                borderRadius: BorderRadius.all(Radius.circular(10)),
                              ),
                              child: Text('$off% OFF',
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800)),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (p['name'] ?? '').toString(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13.5, height: 1.2, fontWeight: FontWeight.w800, color: AppColors.ink),
                        ),
                        const SizedBox(height: 4),
                        if (rating > 0)
                          Row(
                            children: [
                              const Icon(Icons.star_rounded, size: 15, color: Color(0xFFF5B301)),
                              const SizedBox(width: 2),
                              Flexible(
                                child: Text('${rating.toStringAsFixed(1)} ($reviews)',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.inkSoft)),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (mrp > price)
                  Padding(
                    padding: const EdgeInsets.only(right: 4, bottom: 2),
                    child: Text(rupee(mrp),
                        style: const TextStyle(
                            fontSize: 11.5, color: AppColors.muted, decoration: TextDecoration.lineThrough)),
                  ),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(rupee(price),
                        style: const TextStyle(
                            fontSize: 19, height: 1.1, fontWeight: FontWeight.w900, color: AppColors.pink)),
                  ),
                ),
                Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: const BoxDecoration(
                    color: Color(0xFFDCD0FF),
                    borderRadius: BorderRadius.all(Radius.circular(16)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.shopping_cart_outlined, size: 15, color: Color(0xFF6B3FD6)),
                      SizedBox(width: 4),
                      Text('Add',
                          style: TextStyle(
                              color: Color(0xFF6B3FD6), fontSize: 12.5, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionError(String msg, VoidCallback? retry) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: _card, borderRadius: const BorderRadius.all(Radius.circular(16))),
        child: Column(
          children: [
            Text(msg.tr, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.ink, fontSize: 13)),
            if (retry != null)
              TextButton(onPressed: retry, child: Text('Retry'.tr, style: const TextStyle(color: AppColors.ink))),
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
            padding: const EdgeInsets.symmetric(horizontal: 20),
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
    const lift = 30.0;
    const gap = 10.0;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        height: _navHeight + bottomInset + lift + gap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 12,
              right: 12,
              bottom: bottomInset + gap,
              height: _navHeight,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.all(Radius.circular(34)),
                  boxShadow: [
                    BoxShadow(
                        color: AppColors.ink.withValues(alpha: 0.12),
                        blurRadius: 24,
                        offset: const Offset(0, 8)),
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
              bottom: bottomInset + gap,
              child: Align(
                alignment: Alignment.topCenter,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _goTab(1),
                  child: SizedBox(
                    width: 90,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 66,
                          height: 66,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              colors: [Color(0xFFD9BEFF), Color(0xFFAA8BFF)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            border: Border.all(color: Colors.white, width: 5),
                            boxShadow: [
                              BoxShadow(
                                  color: const Color(0xFF8E6BFF).withValues(alpha: 0.35),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6)),
                            ],
                          ),
                          child: const Icon(Icons.gps_fixed_rounded, color: AppColors.ink, size: 30),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Matches'.tr,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: _selectedIndex == 1 ? FontWeight.w800 : FontWeight.w600,
                            color: _selectedIndex == 1 ? AppColors.pink : AppColors.inkSoft,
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
      ),
    ); // end Directionality + SizedBox
  }

  Widget _navItem(int index, String label, IconData icon, IconData activeIcon) {
    final selected = _selectedIndex == index;
    final col = selected ? AppColors.pink : const Color(0xFF6E6A93);
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _goTab(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? activeIcon : icon, size: 26, color: col),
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
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: col,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 3),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: selected ? 18 : 0,
              height: 3,
              decoration: const BoxDecoration(
                color: AppColors.pink,
                borderRadius: BorderRadius.all(Radius.circular(2)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Decorations: kite + clouds (home header) and kite + clouds (sale banner)
// ----------------------------------------------------------------------
class _HomeSky extends StatelessWidget {
  const _HomeSky();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 230,
      height: 190,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(right: 26, top: 0, child: KiteMark(width: 108)),
        ],
      ),
    );
  }

  static Widget _cloud(double w, double a) => SizedBox(
        width: w,
        height: w * 0.42,
        child: CustomPaint(painter: _CloudPainter(AppColors.lavender.withValues(alpha: a * 0.55))),
      );
}

class _BannerSky extends StatelessWidget {
  const _BannerSky();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 190,
      height: 158,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(right: 0, bottom: 0, child: SizedBox(width: 190, height: 70, child: CustomPaint(painter: _CloudPainter(Colors.white.withValues(alpha: 0.35))))),
          const Positioned(right: 34, top: 10, child: KiteMark(width: 92)),
        ],
      ),
    );
  }
}

class _CloudPainter extends CustomPainter {
  final Color color;
  _CloudPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final p = Paint()..color = color;
    canvas.drawCircle(Offset(w * 0.22, h * 0.68), h * 0.32, p);
    canvas.drawCircle(Offset(w * 0.45, h * 0.46), h * 0.46, p);
    canvas.drawCircle(Offset(w * 0.70, h * 0.62), h * 0.36, p);
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.08, h * 0.62, w * 0.84, h * 0.38), Radius.circular(h * 0.19)), p);
  }

  @override
  bool shouldRepaint(covariant _CloudPainter old) => old.color != color;
}
