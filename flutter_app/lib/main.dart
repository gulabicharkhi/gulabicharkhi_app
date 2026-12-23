import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'screens/splash_screen.dart';
import 'screens/match_detail_screen.dart';
import 'screens/pench_screen.dart';
import 'services/team_service.dart';
import 'services/notification_service.dart';
import 'utils/app_theme.dart';
import 'utils/dark_mode.dart' show DarkMode;
import 'services/app_settings.dart';

// Use the app_links package for deep link handling:
// Add to pubspec.yaml:
//   app_links: ^6.3.2

// Also add this to pubspec.yaml (for FCM):
//   firebase_core: ^3.6.0
//   firebase_messaging: ^15.1.3
//   flutter_local_notifications: ^18.0.1

// ══════════════════════════════════════════════════════════════════════════
// Deep link format:  gulabicharkhi://join/RHVJWH
//                    https://api.yourdomain.com/join/RHVJWH  (web fallback)
// ══════════════════════════════════════════════════════════════════════════

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  // Load saved Theme + Language
  await AppSettings.instance.load();

  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Set up FCM + local notifications
  await NotificationService.init();

  runApp(const GulabiCharkhiApp());
}

class GulabiCharkhiApp extends StatefulWidget {
  const GulabiCharkhiApp({super.key});

  @override
  State<GulabiCharkhiApp> createState() => _GulabiCharkhiAppState();
}

class _GulabiCharkhiAppState extends State<GulabiCharkhiApp> {
  final _navKey = GlobalKey<NavigatorState>();
  StreamSubscription? _linkSub;

  // Pending invite code — if the app was closed and opened via a link
  String? _pendingInviteCode;

  @override
  void initState() {
    super.initState();
    _initDeepLinks();
    _setupFcmNavigation();
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    super.dispose();
  }

  // ── FCM notification tap → navigate to the screen ───────────────────────
  void _setupFcmNavigation() {
    NotificationService.onTap = (data) {
      final refType = data['refType'] ?? '';
      final refId   = data['refId']   ?? '';

      if (refType.toString().startsWith('Pench:')) {
        final ctx = _navKey.currentState?.overlay?.context;
        if (ctx != null) openPenchInvite(ctx, refType.toString().substring(6));
      } else if (refType == 'Battle' && refId.isNotEmpty) {
        final nav = _navKey.currentState;
        if (nav == null) return;
        nav.push(MaterialPageRoute(
          builder: (_) => MatchDetailScreen(matchId: refId),
        ));
      }
      // You can add more types:
      // else if (refType == 'Team') { ... }
      // else if (refType == 'Tournament') { ... }
    };
  }

  Future<void> _initDeepLinks() async {
    // ── uncomment the app_links package once it is installed ──────────────
    //
    // final appLinks = AppLinks();
    //
    // // The app was closed, opened via a link (cold start)
    // try {
    //   final uri = await appLinks.getInitialLink();
    //   if (uri != null) _handleLink(uri);
    // } catch (_) {}
    //
    // // The app is already running, a link arrived (warm start)
    // _linkSub = appLinks.uriLinkStream.listen(
    //   _handleLink,
    //   onError: (_) {},
    // );
  }

  void _handleLink(Uri uri) {
    // gulabicharkhi://join/RHVJWH  or  https://domain.com/join/RHVJWH
    final segments = uri.pathSegments;
    final joinIdx  = segments.indexOf('join');
    if (joinIdx == -1 || joinIdx + 1 >= segments.length) return;

    final code = segments[joinIdx + 1].toUpperCase().trim();
    if (code.isEmpty) return;

    // Is the Navigator ready?
    final nav = _navKey.currentState;
    if (nav == null) {
      // Splash is still running — store it, it will be handled later
      setState(() => _pendingInviteCode = code);
      return;
    }
    _openJoinWithCode(nav, code);
  }

  void _openJoinWithCode(NavigatorState nav, String code) {
    nav.push(MaterialPageRoute(
      builder: (_) => _InviteCodeLandingScreen(inviteCode: code),
    ));
  }

  /// SplashScreen calls this callback after login —
  /// then check for a pending invite
  void _onAppReady() {
    final code = _pendingInviteCode;
    if (code == null) return;
    setState(() => _pendingInviteCode = null);
    final nav = _navKey.currentState;
    if (nav != null) _openJoinWithCode(nav, code);
  }

  @override
  Widget build(BuildContext context) {
    // Rebuilds when the language / theme changes (AppSettings)
    return AnimatedBuilder(
      animation: AppSettings.instance,
      builder: (context, _) {
        final settings = AppSettings.instance;
        return MaterialApp(
          title: 'Gulabi Charkhi',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          themeMode: settings.themeMode,
          locale: settings.locale,
          navigatorKey: _navKey,
          // Urdu / Arabic are right-to-left
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: settings.isDark ? Brightness.light : Brightness.dark,
              statusBarBrightness: settings.isDark ? Brightness.dark : Brightness.light,
              systemNavigationBarIconBrightness: settings.isDark ? Brightness.light : Brightness.dark,
            ),
            // dark mode: brightness of the whole app is flipped (see DarkMode)
            child: DarkMode.wrap(Directionality(
              textDirection: settings.isRtl ? TextDirection.rtl : TextDirection.ltr,
              child: child ?? const SizedBox.shrink(),
            )),
          ),
          home: SplashScreen(onReady: _onAppReady),
        );
      },
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Invite Code Landing Screen
// When someone opens a /join/CODE link:
//   → Find the team from the backend
//   → Confirm dialog → Join
// ════════════════════════════════════════════════════════════════════════════
class _InviteCodeLandingScreen extends StatefulWidget {
  final String inviteCode;
  const _InviteCodeLandingScreen({required this.inviteCode});

  @override
  State<_InviteCodeLandingScreen> createState() => _InviteCodeLandingScreenState();
}

class _InviteCodeLandingScreenState extends State<_InviteCodeLandingScreen> {
  static const _pink   = AppColors.pink;
  static const _purple = AppColors.pink;

  bool _loading = true;
  bool _joining = false;
  Map<String, dynamic>? _team;
  String? _error;

  @override
  void initState() {
    super.initState();
    _lookup();
  }

  Future<void> _lookup() async {
    setState(() { _loading = true; _error = null; });
    final res = await TeamService.findByCode(widget.inviteCode);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res['success'] == true) {
        _team = TeamService.asMap(res['team']);
      } else {
        _error = (res['message'] ?? 'Team not found').toString();
      }
    });
  }

  Future<void> _join() async {
    if (_joining) return;
    setState(() => _joining = true);
    final res = await TeamService.join(inviteCode: widget.inviteCode);
    if (!mounted) return;
    setState(() => _joining = false);

    final ok = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text((res['message'] ?? (ok ? 'Team joined!' : 'Could not join')).toString()),
      backgroundColor: Colors.white,
      behavior: SnackBarBehavior.floating,
    ));
    if (ok) Navigator.pop(context, TeamService.asMap(res['team']));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: AppColors.headerGradient),
        ),
        child: SafeArea(
          child: Column(children: [
            // Back button
            Align(
              alignment: Alignment.topLeft,
              child: IconButton(
                icon: const Icon(Icons.close_rounded, color: AppColors.ink),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(28, 0, 28, 28),
                  child: _loading
                      ? const CircularProgressIndicator(color: AppColors.ink)
                      : _error != null
                          ? _errorCard()
                          : _teamCard(),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _teamCard() {
    if (_team == null) return const SizedBox();
    final name   = (_team!['name']   ?? '').toString();
    final tag    = (_team!['tag']    ?? '').toString();
    final region = (_team!['region'] ?? _team!['city'] ?? '').toString();
    final count  = _team!['memberCount'] ?? 0;
    final max    = _team!['maxMembers']  ?? 10;
    final isFull = _team!['status'] == 'full';

    return Container(
      decoration: BoxDecoration(
        color: AppPal.card,
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      child: Column(children: [
        // Avatar
        Container(
          width: 72, height: 72,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: AppColors.headerGradient),
            borderRadius: BorderRadius.circular(18),
          ),
          alignment: Alignment.center,
          child: Text(
            tag.length > 3 ? tag.substring(0, 3) : tag,
            style: const TextStyle(
                color: AppColors.ink, fontWeight: FontWeight.w900, fontSize: 20),
          ),
        ),
        const SizedBox(height: 14),

        // Team name
        Text(name,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 22, fontWeight: FontWeight.w900, color: AppPal.text)),
        const SizedBox(height: 4),

        // Location + members
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (region.isNotEmpty) ...[
            const Icon(Icons.location_on_outlined, size: 14, color: AppColors.ink),
            const SizedBox(width: 3),
            Text(region, style: const TextStyle(fontSize: 13, color: AppColors.ink)),
            const Text('  ·  ', style: TextStyle(color: AppColors.ink)),
          ],
          const Icon(Icons.group_outlined, size: 14, color: AppColors.ink),
          const SizedBox(width: 3),
          Text('$count/$max', style: const TextStyle(fontSize: 13, color: AppColors.ink)),
        ]),
        const SizedBox(height: 6),

        // Status badge
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: isFull ? AppPal.redBg : AppPal.greenBg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            isFull ? 'Team Full' : 'Open to Join',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: isFull ? AppColors.ink : AppPal.green,
            ),
          ),
        ),
        const SizedBox(height: 20),

        // Invite code display
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            color: AppPal.tint,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            widget.inviteCode,
            style: const TextStyle(
                fontSize: 24, fontWeight: FontWeight.w900,
                letterSpacing: 7, color: AppColors.ink),
          ),
        ),
        const SizedBox(height: 20),

        // Join button
        if (!isFull)
          GestureDetector(
            onTap: _joining ? null : _join,
            child: Container(
              width: double.infinity,
              height: 52,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: AppColors.softColors),
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: _joining
                  ? const CircularProgressIndicator(color: AppColors.ink, strokeWidth: 2.5)
                  : const Text('Join Team 🪁',
                      style: TextStyle(color: AppColors.ink,
                          fontWeight: FontWeight.w800, fontSize: 16)),
            ),
          )
        else
          Container(
            width: double.infinity,
            height: 52,
            decoration: BoxDecoration(
              color: AppPal.line,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: const Text('Team is full',
                style: TextStyle(color: AppColors.ink,
                    fontWeight: FontWeight.w700, fontSize: 15)),
          ),

        const SizedBox(height: 10),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel',
              style: TextStyle(color: AppColors.ink)),
        ),
      ]),
    );
  }

  Widget _errorCard() {
    return Container(
      decoration: BoxDecoration(
        color: AppPal.card,
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      child: Column(children: [
        const Icon(Icons.link_off_rounded, size: 56, color: AppColors.ink),
        const SizedBox(height: 14),
        Text('The link did not work',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppPal.text)),
        const SizedBox(height: 8),
        Text(
          _error ?? 'The invite code is wrong or has expired.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13.5, color: AppColors.ink, height: 1.4),
        ),
        const SizedBox(height: 20),
        GestureDetector(
          onTap: _lookup,
          child: Container(
            width: double.infinity, height: 48,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: AppColors.softColors),
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: const Text('Try again',
                style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800)),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Go back', style: TextStyle(color: AppColors.ink)),
        ),
      ]),
    );
  }
}
