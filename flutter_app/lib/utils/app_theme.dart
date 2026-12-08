import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/app_settings.dart';

/// ─────────────────────────────────────────────────────────────────────────
/// Gulabi Charkhi design tokens  (cream background, indigo text, pink + lavender)
/// Every screen uses these, so the whole app stays in ONE theme.
/// ─────────────────────────────────────────────────────────────────────────
class AppColors {
  // ---- brand ----
  static const Color ink = Color(0xFF2B0F7A);        // main text / icons (deep indigo)
  static const Color inkSoft = Color(0xFF5B4BA8);    // secondary text
  static const Color muted = Color(0xFF8C84BE);      // hints, labels, sub-titles
  static const Color pink = Color(0xFFFF4FA3);       // accent pink (titles, prices, links)
  static const Color pinkSoft = Color(0xFFFFB9DC);   // soft pink blobs / chips
  static const Color lavender = Color(0xFFC9B9FF);   // soft purple
  static const Color lavenderSoft = Color(0xFFE6E0FF);
  static const Color cream = Color(0xFFFEF9E9);      // page background

  /// Used behind plain buttons (Sign in, Add, Check later ...)
  static const Color button = Color(0xFFCFC0FF);

  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF000000);
  static const Color line = Color(0xFFECE4F8);

  // ---- gradients ----
  /// pink -> purple  (Season Sale banner, active chips, avatar ring)
  static const LinearGradient gradient = LinearGradient(
    colors: [Color(0xFFFF6FB2), Color(0xFFB79CFF)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const List<Color> softColors = [Color(0xFFF9A8EE), Color(0xFFC6CCFF)];

  /// pastel pink -> lavender (Register / Send OTP / Explore Teams buttons)
  static const LinearGradient softGradient = LinearGradient(
    colors: softColors,
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  /// "Welcome" -> "back" style accent text
  static const LinearGradient textGradient = LinearGradient(
    colors: [Color(0xFFFF6FB2), Color(0xFFFF3D9A)],
  );

  // ---- kept so older code keeps compiling ----
  static const Color onBrand = ink;
  static const List<Color> headerGradient = [Color(0xFFFFE3F1), Color(0xFFE6E0FF)];
  static const Color bgPink = cream;
  static const Color primaryPink = pink;
  static const Color primaryPurple = Color(0xFF8E6BFF);
  static const Color accentPink = pink;
  static const Color gradientStart = Color(0xFFFF6FB2);
  static const Color gradientEnd = Color(0xFFB79CFF);
  static const Color inputBg = white;
  static const Color inputBorder = line;
  static const Color textDark = ink;
  static const Color textGrey = muted;
  static const Color textMuted = muted;
  static const Color textPink = pink;
  static const Color fieldFill = white;
  static const Color fieldBorder = line;
  static const Color success = Color(0xFF1FA971);
  static const Color error = Color(0xFFE5484D);
  static const Color warning = Color(0xFFE59E0B);
}

/// Colours used by every screen.
/// (dark mode is switched off - AppSettings.isDark is always false)
class AppPal {
  static bool get dark => false;

  static Color get pageBg     => AppColors.cream;
  static Color get card       => Colors.white;
  static Color get soft       => const Color(0xFFF7F2FF);   // very light lavender
  static Color get tint       => const Color(0xFFFFE6F2);   // light pink
  static Color get tintPurple => const Color(0xFFEEE9FF);   // light purple
  static Color get line       => AppColors.line;

  static Color get text       => AppColors.ink;
  static Color get textSub    => AppColors.inkSoft;
  static Color get muted      => AppColors.muted;

  static Color get green      => const Color(0xFF1FA971);
  static Color get greenBg    => const Color(0xFFDDF6EA);
  static Color get red        => const Color(0xFFE5484D);
  static Color get redBg      => const Color(0xFFFFE4E6);
  static Color get amber      => const Color(0xFFD98A00);
  static Color get amberBg    => const Color(0xFFFFF1D6);
  /// date / time picker colours (buttons use the brand colour)
  static ColorScheme picker(Color primary) => const ColorScheme.light(
      primary: AppColors.pink, onPrimary: Colors.white, surface: Colors.white, onSurface: AppColors.ink);

  /// soft card shadow used everywhere (indigo tinted, very light)
  static List<BoxShadow> get shadow => [
        BoxShadow(color: AppColors.ink.withValues(alpha: 0.07), blurRadius: 18, offset: const Offset(0, 6)),
      ];
}

class AppTheme {
  static const String fontFamily = 'Poppins';

  /// kept for compatibility - dark mode is off
  static ThemeData get darkTheme => lightTheme;

  static ThemeData get lightTheme {
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(22)),
      borderSide: BorderSide(color: AppColors.line),
    );
    const focus = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(22)),
      borderSide: BorderSide(color: AppColors.pink, width: 1.4),
    );
    final btnShape = const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(22)));
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.cream,
      canvasColor: AppColors.cream,
      cardColor: Colors.white,
      dividerColor: AppColors.line,
      fontFamily: fontFamily,
      fontFamilyFallback: const ['sans-serif'],
      colorScheme: const ColorScheme.light(
        primary: AppColors.pink,
        onPrimary: Colors.white,
        secondary: AppColors.lavender,
        onSecondary: AppColors.ink,
        surface: Colors.white,
        onSurface: AppColors.ink,
        error: AppColors.error,
        onError: Colors.white,
        surfaceTint: Colors.transparent,
      ),
      textTheme: ThemeData.light().textTheme.apply(
            fontFamily: fontFamily,
            bodyColor: AppColors.ink,
            displayColor: AppColors.ink,
          ),
      iconTheme: const IconThemeData(color: AppColors.ink),
      primaryIconTheme: const IconThemeData(color: AppColors.ink),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.pink),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.cream,
        foregroundColor: AppColors.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.ink),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28)))),
      dialogTheme: const DialogThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(24)))),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.ink,
        contentTextStyle: const TextStyle(color: Colors.white, fontFamily: fontFamily),
        actionTextColor: AppColors.pinkSoft,
      ),
      navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: Colors.white, surfaceTintColor: Colors.transparent, indicatorColor: AppColors.lavenderSoft),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : AppColors.lavender),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? AppColors.pink : AppColors.lavenderSoft),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.pink : Colors.white),
        checkColor: const WidgetStatePropertyAll(Colors.white),
        side: const BorderSide(color: AppColors.lavender, width: 1.5),
      ),
      radioTheme: const RadioThemeData(fillColor: WidgetStatePropertyAll(AppColors.pink)),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: AppColors.button, foregroundColor: AppColors.ink, elevation: 2),
      textSelectionTheme: const TextSelectionThemeData(cursorColor: AppColors.pink, selectionHandleColor: AppColors.pink),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: border,
        enabledBorder: border,
        disabledBorder: border,
        focusedBorder: focus,
        errorBorder: border,
        focusedErrorBorder: focus,
        labelStyle: TextStyle(color: AppColors.muted, fontSize: 14),
        hintStyle: TextStyle(color: AppColors.muted, fontSize: 14),
        errorStyle: TextStyle(color: AppColors.error),
        contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.button,
          foregroundColor: AppColors.ink,
          disabledBackgroundColor: AppColors.button.withValues(alpha: 0.5),
          disabledForegroundColor: AppColors.muted,
          shape: btnShape,
          minimumSize: const Size(double.infinity, 54),
          elevation: 0,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, fontFamily: fontFamily),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.button,
          foregroundColor: AppColors.ink,
          shape: btnShape,
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontFamily: fontFamily),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.ink,
          side: const BorderSide(color: AppColors.lavender),
          shape: btnShape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.pink),
      ),
    );
  }
}

// ------------------------------------------------------------------
// Gradient button widget (pastel pink -> lavender, like Register / Send OTP)
// ------------------------------------------------------------------
class GradientButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  /// true  = flat lavender button (Sign in)   false = pink -> lavender gradient
  final bool flat;

  const GradientButton({
    super.key,
    required this.text,
    this.onPressed,
    this.icon,
    this.isLoading = false,
    this.flat = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isLoading ? null : onPressed,
      child: Container(
        width: double.infinity,
        height: 58,
        decoration: BoxDecoration(
          color: flat ? AppColors.button : null,
          gradient: flat ? null : AppColors.softGradient,
          borderRadius: const BorderRadius.all(Radius.circular(22)),
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.10),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Center(
          child: isLoading
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    color: AppColors.ink,
                    strokeWidth: 2.5,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, color: AppColors.ink, size: 22),
                      const SizedBox(width: 10),
                    ],
                    Text(
                      text,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 17,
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
}

// ------------------------------------------------------------------
// Gulabi Charkhi "G" logo (pink ring with G, a thread line on both sides)
// ------------------------------------------------------------------
class GulabiLogo extends StatelessWidget {
  final double size;
  final Color color;
  const GulabiLogo({super.key, this.size = 48, this.color = AppColors.pink});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size * 1.7,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(child: CustomPaint(painter: _LogoLinesPainter(color))),
          Container(
            width: size * 0.78,
            height: size * 0.78,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color, width: size * 0.07),
            ),
            child: Text(
              'G',
              style: TextStyle(
                color: color,
                fontSize: size * 0.48,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LogoLinesPainter extends CustomPainter {
  final Color color;
  _LogoLinesPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = size.height * 0.06
      ..strokeCap = StrokeCap.round;
    final cy = size.height / 2;
    canvas.drawLine(Offset(0, cy), Offset(size.width * 0.18, cy), p);
    canvas.drawLine(Offset(size.width * 0.82, cy), Offset(size.width, cy), p);
    final tick = size.height * 0.16;
    canvas.drawLine(Offset(0, cy - tick), Offset(0, cy + tick), p);
    canvas.drawLine(Offset(size.width, cy - tick), Offset(size.width, cy + tick), p);
  }

  @override
  bool shouldRepaint(covariant _LogoLinesPainter old) => old.color != color;
}

// ------------------------------------------------------------------
// Pastel page decoration: big pink + lavender circles (top-left, bottom-left),
// a dotted grid (bottom-right). Put it BEHIND the page content.
// ------------------------------------------------------------------
class PastelBackground extends StatelessWidget {
  final Widget child;
  /// small kite illustration at the top-right (login / register / teams)
  final bool kite;
  /// bottom-left circles + dots (hide on pages where the bottom is busy)
  final bool bottomDecor;
  /// pink / lavender circles at the top-left (hide inside the app tabs)
  final bool topBubbles;
  final Color? color;
  const PastelBackground({
    super.key,
    required this.child,
    this.kite = false,
    this.bottomDecor = true,
    this.topBubbles = true,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: color ?? AppColors.cream,
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _PastelPainter(bottomDecor, topBubbles)),
            ),
          ),
          if (kite)
            Positioned(
              top: MediaQuery.of(context).padding.top + 30,
              right: 18,
              child: const IgnorePointer(child: KiteMark(width: 112)),
            ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}

class _PastelPainter extends CustomPainter {
  final bool bottom;
  final bool top;
  _PastelPainter(this.bottom, [this.top = true]);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final pink = Paint()..color = AppColors.pinkSoft.withValues(alpha: 0.85);
    final lav = Paint()..color = AppColors.lavender.withValues(alpha: 0.45);
    // top-left
    if (top) {
      canvas.drawCircle(Offset(-w * 0.02, -w * 0.03), w * 0.28, pink);
      canvas.drawCircle(Offset(w * 0.21, w * 0.17), w * 0.085, lav);
    }
    if (!bottom) return;
    // bottom-left
    canvas.drawCircle(Offset(w * 0.04, h + w * 0.02), w * 0.19, pink);
    canvas.drawCircle(Offset(w * 0.28, h + w * 0.10), w * 0.28, lav);
    // dots (bottom-right)
    final dot = Paint()..color = AppColors.pink.withValues(alpha: 0.75);
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 4; c++) {
        canvas.drawCircle(Offset(w * (0.81 + c * 0.047), h - w * (0.215 - r * 0.052)), w * 0.0065, dot);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PastelPainter old) => old.bottom != bottom || old.top != top;
}

// ------------------------------------------------------------------
// Pink + lavender kite with a ribbon tail (decoration)
// ------------------------------------------------------------------
class KiteMark extends StatelessWidget {
  final double width;
  const KiteMark({super.key, this.width = 110});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: width * 1.25,
      child: CustomPaint(painter: _KiteMarkPainter()),
    );
  }
}

class _KiteMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.save();
    canvas.translate(w * 0.5, h * 0.3);
    canvas.rotate(-0.38);
    canvas.translate(-w * 0.5, -h * 0.3);

    Offset o(double x, double y) => Offset(w * x, h * y);
    final t = o(0.50, 0.00), r = o(0.97, 0.30), b = o(0.50, 0.66), l = o(0.03, 0.30), c = o(0.50, 0.30);

    Path tri(Offset a, Offset b2, Offset c2) => Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(b2.dx, b2.dy)
      ..lineTo(c2.dx, c2.dy)
      ..close();

    // tail ribbons (drawn first, behind the kite)
    Paint ribbon(Color col) => Paint()
      ..color = col
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.045
      ..strokeCap = StrokeCap.round;
    final tail1 = Path()
      ..moveTo(b.dx, b.dy)
      ..cubicTo(w * 0.42, h * 0.78, w * 0.62, h * 0.86, w * 0.50, h * 1.00);
    final tail2 = Path()
      ..moveTo(b.dx, b.dy)
      ..cubicTo(w * 0.60, h * 0.76, w * 0.36, h * 0.88, w * 0.40, h * 0.98);
    canvas.drawPath(tail1, ribbon(AppColors.pinkSoft));
    canvas.drawPath(tail2, ribbon(AppColors.lavender));

    canvas.drawPath(tri(t, l, c), Paint()..color = const Color(0xFFFFB3D9));
    canvas.drawPath(tri(t, r, c), Paint()..color = const Color(0xFFC9B9FF));
    canvas.drawPath(tri(l, b, c), Paint()..color = const Color(0xFFFF9CCB));
    canvas.drawPath(tri(r, b, c), Paint()..color = const Color(0xFFB7A4FF));

    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.012;
    canvas.drawLine(t, b, line);
    canvas.drawLine(l, r, line);
    canvas.drawPath(
        Path()
          ..moveTo(t.dx, t.dy)
          ..lineTo(r.dx, r.dy)
          ..lineTo(b.dx, b.dy)
          ..lineTo(l.dx, l.dy)
          ..close(),
        line);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

// ------------------------------------------------------------------
// Soft cloud (decoration)
// ------------------------------------------------------------------
class CloudMark extends StatelessWidget {
  final double width;
  final Color? color;
  const CloudMark({super.key, this.width = 140, this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: width * 0.42,
      child: CustomPaint(painter: _CloudMarkPainter(color ?? AppColors.lavender.withValues(alpha: 0.28))),
    );
  }
}

class _CloudMarkPainter extends CustomPainter {
  final Color color;
  _CloudMarkPainter(this.color);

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
  bool shouldRepaint(covariant _CloudMarkPainter old) => old.color != color;
}

// ------------------------------------------------------------------
// ----  line ---- ◆ ---- ornament (under the big titles)
// ------------------------------------------------------------------
class OrnamentDivider extends StatelessWidget {
  final double width;
  const OrnamentDivider({super.key, this.width = 320});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: 16,
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 1.6,
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [Color(0x00FF4FA3), AppColors.pink]),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Transform.rotate(
            angle: math.pi / 4,
            child: Container(width: 10, height: 10, color: AppColors.pink),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 1.6,
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [AppColors.pink, Color(0x00FF4FA3)]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------
// Common SnackBar helper
// ------------------------------------------------------------------
class AppUi {
  static void snack(BuildContext context, String msg,
      {bool error = false, Duration duration = const Duration(seconds: 4)}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg, style: const TextStyle(color: Colors.white)),
          duration: duration,
          backgroundColor: error ? const Color(0xFFB3261E) : AppColors.ink,
          behavior: SnackBarBehavior.floating,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
          margin: const EdgeInsets.all(16),
        ),
      );
  }
}
