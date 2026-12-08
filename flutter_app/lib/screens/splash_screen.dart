import 'dart:async';
import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import '../utils/app_theme.dart';
import '../services/auth_service.dart';
import 'login_screen.dart';
import 'dashboard_screen.dart';

/// Splash screen: plays the intro video every time the app opens
/// (whether the user is logged in or not), then goes to Dashboard or Login.
///
/// Video file: assets/videos/splash.mp4  (declared in pubspec.yaml)
/// If the video cannot be played for any reason, a short logo animation is
/// shown instead so the app never gets stuck on the splash.
class SplashScreen extends StatefulWidget {
  /// Called when the app is ready (after login check) —
  /// main.dart uses it to handle a pending deep-link invite.
  final VoidCallback? onReady;
  const SplashScreen({super.key, this.onReady});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  static const _videoAsset = 'assets/videos/splash.mp4';

  VideoPlayerController? _vc;
  bool _videoReady = false;
  bool _videoFailed = false;
  bool _showSkip = false;
  String _videoError = '';
  bool _navigated = false;
  Timer? _failsafe;
  Timer? _skipTimer;

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
    _initVideo();
    // "Skip" appears after a moment (the intro is ~25 seconds long)
    _skipTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _showSkip = true);
    });
  }

  // Every video file that is bundled with the app (any name, any folder).
  // The expected file comes first; the rest is found automatically, so it works
  // even if the video was copied with its original name or into another folder.
  Future<List<String>> _videoCandidates() async {
    final list = <String>[_videoAsset];
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final vids = manifest
          .listAssets()
          .where((a) {
            final l = a.toLowerCase();
            return l.endsWith('.mp4') || l.endsWith('.mov') || l.endsWith('.webm') || l.endsWith('.m4v');
          })
          .toList();
      int rank(String a) {
        final l = a.toLowerCase();
        if (l.contains('splash')) return 0;
        if (l.contains('kite') || l.contains('intro')) return 1;
        return 2;
      }
      vids.sort((x, y) => rank(x).compareTo(rank(y)));
      for (final v in vids) {
        if (!list.contains(v)) list.add(v);
      }
    } catch (_) {/* manifest not readable: only the default path is tried */}
    return list;
  }

  Future<void> _initVideo() async {
    final candidates = await _videoCandidates();
    for (final path in candidates) {
      if (!mounted) return;
      final c = VideoPlayerController.asset(
        path,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      try {
        await c.initialize();
        if (!mounted) {
          await c.dispose();
          return;
        }
        await c.setLooping(false);
        c.addListener(_onVideoTick);
        _vc = c;
        await c.play();
        if (!mounted) return;
        setState(() => _videoReady = true);
        // Safety net: never wait longer than video length + 3s
        _failsafe = Timer(c.value.duration + const Duration(seconds: 3), _goNext);
        return;
      } catch (e) {
        _videoError = '$path -> $e';
        debugPrint('Splash video failed: $_videoError');
        await c.dispose();
      }
    }
    if (!mounted) return;
    // No playable video: show the logo for a moment, then continue
    setState(() {
      _videoFailed = true;
      if (candidates.length == 1 && _videoError.isNotEmpty) {
        _videoError = 'No video found in the app. Add  assets/videos/  to pubspec.yaml '
            'and do a full restart (flutter clean, then flutter run).\n$_videoError';
      }
    });
    _failsafe = Timer(const Duration(milliseconds: 2500), _goNext);
  }

  void _onVideoTick() {
    final c = _vc;
    if (c == null) return;
    final v = c.value;
    if (v.hasError) {
      _goNext();
      return;
    }
    if (v.isInitialized &&
        v.duration > Duration.zero &&
        v.position >= v.duration - const Duration(milliseconds: 120)) {
      _goNext();
    }
  }

  Future<void> _goNext() async {
    if (_navigated || !mounted) return;
    _navigated = true;
    _failsafe?.cancel();

    bool loggedIn = false;
    try {
      loggedIn = await AuthService.isLoggedIn();
    } catch (_) {
      loggedIn = false;
    }

    if (!mounted) return;

    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
    );

    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, __, ___) =>
            loggedIn ? const DashboardScreen() : const LoginScreen(),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );

    widget.onReady?.call();
  }

  @override
  void dispose() {
    _failsafe?.cancel();
    _skipTimer?.cancel();
    _vc?.removeListener(_onVideoTick);
    _vc?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final c = _vc;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (_videoReady && c != null)
              // Fill the whole screen (cover) without stretching the video
              FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: c.value.size.width,
                  height: c.value.size.height,
                  child: VideoPlayer(c),
                ),
              )
            else
              _fallback(size),
            if (_showSkip)
              Positioned(
                top: MediaQuery.of(context).padding.top + 10,
                right: 14,
                child: GestureDetector(
                  onTap: _goNext,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      borderRadius: const BorderRadius.all(Radius.circular(12)),
                    ),
                    child: const Text('Skip',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // Shown while the video loads (and if it fails): plain gradient + logo
  Widget _fallback(Size size) {
    return Container(
      width: size.width,
      height: size.height,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2A0A4A), AppColors.primaryPurple, AppColors.primaryPink],
          stops: [0.0, 0.5, 1.0],
        ),
      ),
      child: _videoFailed
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 22),
                    decoration: BoxDecoration(
                      color: AppPal.card,
                      borderRadius: const BorderRadius.all(Radius.circular(16)),
                    ),
                    child: Image.asset(
                      'assets/images/logo.png',
                      height: 72,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) =>
                          const GulabiLogo(size: 60, color: AppColors.primaryPink),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text('Gulabi Charkhi',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w900)),
                  if (kDebugMode && _videoError.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
                      child: Text(_videoError,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70, fontSize: 11)),
                    ),
                ],
              ),
            )
          : const SizedBox.shrink(),
    );
  }
}

/// Logo image widget — reused across splash, login, etc.
class AuthLogoImage extends StatelessWidget {
  final double height;
  const AuthLogoImage({super.key, required this.height});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/logo.png',
      height: height,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) =>
          GulabiLogo(size: height * 0.8, color: AppColors.primaryPink),
    );
  }
}
