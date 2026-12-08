import 'package:flutter/material.dart';
import '../services/app_settings.dart';

class AppColors {
  /// Only brand colour left in the app: used behind every button.
  static const Color button = Color(0xFFDD7BDF);

  // everything else is plain white / black
  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF000000);
  static const Color line = Color(0xFFE0E0E0);

  // kept so older code keeps compiling - all neutral now
  static const Color onBrand = Color(0xFF000000);        // text on buttons
  static const List<Color> headerGradient = [Color(0xFFFFFFFF), Color(0xFFFFFFFF)];
  static const Color bgPink = Color(0xFFFFFFFF);
  static const Color primaryPink = Color(0xFFDD7BDF);    // button colour
  static const Color primaryPurple = Color(0xFFDD7BDF);  // button colour
  static const Color accentPink = Color(0xFFDD7BDF);     // button colour
  static const Color gradientStart = Color(0xFFDD7BDF);
  static const Color gradientEnd = Color(0xFFDD7BDF);
  static const Color inputBg = Color(0xFFFFFFFF);
  static const Color inputBorder = Color(0xFFE0E0E0);
  static const Color textDark = Color(0xFF000000);
  static const Color textGrey = Color(0xFF000000);
  static const Color textMuted = Color(0xFF000000);
  static const Color textPink = Color(0xFF000000);
  static const Color fieldFill = Color(0xFFFFFFFF);
  static const Color fieldBorder = Color(0xFFE0E0E0);
  static const Color success = Color(0xFF000000);
  static const Color error = Color(0xFF000000);
  static const Color warning = Color(0xFF000000);
}


/// Colours used by every screen. The app is white background + black text only.
/// (dark mode is switched off - AppSettings.isDark is always false)
class AppPal {
  static bool get dark => false;

  static Color get pageBg     => Colors.white;
  static Color get card       => Colors.white;
  static Color get soft       => Colors.white;
  static Color get tint       => Colors.white;
  static Color get tintPurple => Colors.white;
  static Color get line       => const Color(0xFFE0E0E0);

  static Color get text       => Colors.black;
  static Color get textSub    => Colors.black;
  static Color get muted      => Colors.black;

  static Color get green      => Colors.black;
  static Color get greenBg    => Colors.white;
  static Color get red        => Colors.black;
  static Color get redBg      => Colors.white;
  static Color get amber      => Colors.black;
  static Color get amberBg    => Colors.white;
  /// date / time picker colours (buttons use the brand colour)
  static ColorScheme picker(Color primary) => const ColorScheme.light(
      primary: AppColors.button, onPrimary: Colors.black, surface: Colors.white, onSurface: Colors.black);
}

class AppTheme {
  static const String fontFamily = 'Poppins';

  /// kept for compatibility - the app is white-only, so "dark" is the same as light
  static ThemeData get darkTheme => lightTheme;

  static ThemeData get lightTheme {
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: Color(0xFFE0E0E0)),
    );
    const focus = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: Colors.black, width: 1.5),
    );
    final btnShape = const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14)));
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: Colors.white,
      canvasColor: Colors.white,
      cardColor: Colors.white,
      dividerColor: const Color(0xFFE0E0E0),
      // Poppins (bundled in assets/fonts) with a sans-serif fallback
      fontFamily: fontFamily,
      fontFamilyFallback: const ['sans-serif'],
      colorScheme: const ColorScheme.light(
        primary: AppColors.button,
        onPrimary: Colors.black,
        secondary: AppColors.button,
        onSecondary: Colors.black,
        surface: Colors.white,
        onSurface: Colors.black,
        error: Colors.black,
        onError: Colors.white,
        surfaceTint: Colors.transparent,
      ),
      textTheme: ThemeData.light().textTheme.apply(
            fontFamily: fontFamily,
            bodyColor: Colors.black,
            displayColor: Colors.black,
          ),
      iconTheme: const IconThemeData(color: Colors.black),
      primaryIconTheme: const IconThemeData(color: Colors.black),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: Colors.black),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.black),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Colors.white, surfaceTintColor: Colors.transparent),
      dialogTheme: const DialogThemeData(backgroundColor: Colors.white, surfaceTintColor: Colors.transparent),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: Colors.white,
        contentTextStyle: const TextStyle(color: Colors.black, fontFamily: fontFamily),
        actionTextColor: Colors.black,
      ),
      navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: Colors.white, surfaceTintColor: Colors.transparent, indicatorColor: Color(0xFFDD7BDF)),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.black : Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? AppColors.button : const Color(0xFFE0E0E0)),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.button : Colors.white),
        checkColor: const WidgetStatePropertyAll(Colors.black),
        side: const BorderSide(color: Colors.black),
      ),
      radioTheme: const RadioThemeData(fillColor: WidgetStatePropertyAll(Colors.black)),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: AppColors.button, foregroundColor: Colors.black, elevation: 0),
      textSelectionTheme: const TextSelectionThemeData(cursorColor: Colors.black, selectionHandleColor: AppColors.button),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: border,
        enabledBorder: border,
        disabledBorder: border,
        focusedBorder: focus,
        errorBorder: focus,
        focusedErrorBorder: focus,
        labelStyle: TextStyle(color: Colors.black, fontSize: 14),
        hintStyle: TextStyle(color: Colors.black54, fontSize: 14),
        errorStyle: TextStyle(color: Colors.black),
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      // every button sits on #DD7BDF with black text
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.button,
          foregroundColor: Colors.black,
          disabledBackgroundColor: AppColors.button.withValues(alpha: 0.5),
          disabledForegroundColor: Colors.black54,
          shape: btnShape,
          minimumSize: const Size(double.infinity, 54),
          elevation: 0,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, fontFamily: fontFamily),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.button,
          foregroundColor: Colors.black,
          shape: btnShape,
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontFamily: fontFamily),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.button,
          foregroundColor: Colors.black,
          side: BorderSide.none,
          shape: btnShape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: Colors.black),
      ),
    );
  }
}

// Gradient button widget
class GradientButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;

  const GradientButton({
    super.key,
    required this.text,
    this.onPressed,
    this.icon,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isLoading ? null : onPressed,
      child: Container(
        width: double.infinity,
        height: 54,
        decoration: BoxDecoration(
          color: AppColors.button,
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Center(
          child: isLoading
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    color: AppColors.onBrand,
                    strokeWidth: 2.5,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, color: AppColors.onBrand, size: 20),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      text,
                      style: const TextStyle(
                        color: AppColors.onBrand,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.3,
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
// Gulabi Charkhi "G" logo (as in the screenshots: G in the middle, a line on both sides)
// ------------------------------------------------------------------
class GulabiLogo extends StatelessWidget {
  final double size;
  final Color color;
  const GulabiLogo({super.key, this.size = 48, this.color = Colors.black});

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
    // left & right thread lines
    canvas.drawLine(Offset(0, cy), Offset(size.width * 0.18, cy), p);
    canvas.drawLine(Offset(size.width * 0.82, cy), Offset(size.width, cy), p);
    // small end ticks
    final tick = size.height * 0.16;
    canvas.drawLine(Offset(0, cy - tick), Offset(0, cy + tick), p);
    canvas.drawLine(Offset(size.width, cy - tick), Offset(size.width, cy + tick), p);
  }

  @override
  bool shouldRepaint(covariant _LogoLinesPainter old) => old.color != color;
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
          content: Text(msg, style: const TextStyle(color: Colors.black)),
          duration: duration,
          backgroundColor: Colors.white,
          behavior: SnackBarBehavior.floating,
          shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(12)), side: BorderSide(color: Color(0xFFE0E0E0))),
          margin: const EdgeInsets.all(16),
        ),
      );
  }
}
