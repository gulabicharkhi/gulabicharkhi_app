import 'package:flutter/material.dart';
import '../services/app_settings.dart';

class AppColors {
  // Primary Colors - from screenshots
  // Colour palette (Color Hunt): yellow FFF58A, pink FFBBE1, orchid DD7BDF, periwinkle B3BFFF
  static const Color yellow = Color(0xFFFFF58A);
  static const Color pastelPink = Color(0xFFFFBBE1);
  static const Color orchid = Color(0xFFDD7BDF);
  static const Color periwinkle = Color(0xFFB3BFFF);
  /// text / icons that sit on top of the palette colours (deep plum, easy to read)
  static const Color onBrand = Color(0xFF3B1F4F);
  /// soft header gradient: yellow -> pink -> orchid
  static const List<Color> headerGradient = [Color(0xFFFFF58A), Color(0xFFFFBBE1), Color(0xFFDD7BDF)];
  static const Color bgPink = Color(0xFFFFF58A);       // Light yellow background
  static const Color primaryPink = Color(0xFFDD7BDF);  // Hot pink
  static const Color primaryPurple = Color(0xFFB3BFFF); // Purple
  static const Color accentPink = Color(0xFFDD7BDF);   // Accent pink
  
  // Gradient colors
  static const Color gradientStart = Color(0xFFDD7BDF); // Pink
  static const Color gradientEnd = Color(0xFFB3BFFF);   // Purple
  
  // Input field colors
  static const Color inputBg = Color(0xFFFFFFFF);
  static const Color inputBorder = Color(0xFFFFBBE1);
  
  // Text colors
  static const Color textDark = Color(0xFFDD7BDF);
  static const Color textGrey = Color(0xFF9E9E9E);
  static const Color textMuted = Color(0xFF7A7389);   // subtitles on auth screens
  static const Color textPink = Color(0xFFDD7BDF);
  static const Color fieldFill = Color(0xFFFFF7FC);   // input fill inside white cards
  static const Color fieldBorder = Color(0xFFFFD3EC);
  
  // Status colors
  static const Color success = Color(0xFF4CAF50);
  static const Color error = Color(0xFFF44336);
  static const Color warning = Color(0xFFFF9800);
}


/// Theme-aware colours used by every screen.
/// Light values = the original look; dark values = the dark theme.
/// They are read at build time, and AppSettings rebuilds the whole app when the theme changes,
/// so every page (Shop, Matches, Profile ...) follows the dark / light switch - not just Home.
class AppPal {
  static bool get dark => AppSettings.instance.isDark;

  static Color get pageBg     => dark ? const Color(0xFF14111A) : const Color(0xFFFFF58A);
  static Color get card       => dark ? const Color(0xFF221D2B) : Colors.white;
  static Color get soft       => dark ? const Color(0xFF2C2636) : const Color(0xFFFFF4C2);
  static Color get tint       => dark ? const Color(0xFF3A2447) : const Color(0xFFFFE0F2);
  static Color get tintPurple => dark ? const Color(0xFF2E2340) : const Color(0xFFE6EBFF);
  static Color get line       => dark ? const Color(0xFF3A3345) : const Color(0xFFFFE8A8);

  static Color get text       => dark ? const Color(0xFFF4EEF8) : const Color(0xFFDD7BDF);
  static Color get textSub    => dark ? const Color(0xFFC9C2D3) : const Color(0xFF55505A);
  static Color get muted      => dark ? const Color(0xFFB8B1C2) : const Color(0xFF7A7389);

  // status colours (text + soft background)
  static Color get green      => dark ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
  static Color get greenBg    => dark ? const Color(0xFF16301F) : const Color(0xFFDCFCE7);
  static Color get red        => dark ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
  static Color get redBg      => dark ? const Color(0xFF3A1B1E) : const Color(0xFFFEE2E2);
  static Color get amber      => dark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
  /// colour scheme for date / time pickers so they follow the dark / light switch
  static ColorScheme picker(Color primary) => dark
      ? ColorScheme.dark(primary: primary, onPrimary: Colors.white, surface: const Color(0xFF221D2B))
      : ColorScheme.light(primary: primary, onPrimary: Colors.white, surface: Colors.white);
  static Color get amberBg    => dark ? const Color(0xFF3A311A) : const Color(0xFFFFF58A);
}

class AppTheme {

  /// Dark theme (used by screens that opt in to dark mode - see AppSettings.isDark)
  static ThemeData get darkTheme {
    const bg = Color(0xFF14111A);
    const card = Color(0xFF221D2B);
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      cardColor: card,
      canvasColor: card,
      fontFamily: 'Inter',
      fontFamilyFallback: const ['sans-serif'],
      colorScheme: const ColorScheme.dark(
        primary: AppColors.primaryPink,
        secondary: Color(0xFFB3BFFF),
        surface: card,
        error: AppColors.error,
      ),
      appBarTheme: const AppBarTheme(backgroundColor: bg, foregroundColor: Colors.white, elevation: 0),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryPink,
          foregroundColor: AppColors.onBrand,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
          minimumSize: const Size(double.infinity, 54),
          elevation: 0,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(backgroundColor: card),
      dividerColor: const Color(0xFF3A3345),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Color(0xFF2C2636),
        border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14)), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14)), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: AppColors.primaryPink, width: 1.5),
        ),
        labelStyle: TextStyle(color: Color(0xFFB8B1C2), fontSize: 14),
        hintStyle: TextStyle(color: Color(0xFF8E8798), fontSize: 14),
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ), dialogTheme: const DialogThemeData(backgroundColor: card),
    );
  }
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.bgPink,
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.primaryPink),
      // Inter (bundled in assets/fonts) with a sans-serif fallback
      fontFamily: 'Inter',
      fontFamilyFallback: const ['sans-serif'],
      colorScheme: const ColorScheme.light(
        primary: AppColors.primaryPink,
        secondary: AppColors.primaryPurple,
        surface: AppColors.bgPink, // FFF58A
        error: AppColors.error,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: AppColors.inputBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: AppColors.primaryPink, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: AppColors.error, width: 1.5),
        ),
        labelStyle: TextStyle(color: AppColors.textGrey, fontSize: 14),
        hintStyle: TextStyle(color: AppColors.textGrey, fontSize: 14),
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryPink,
          foregroundColor: AppColors.onBrand,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
          minimumSize: const Size(double.infinity, 54),
          elevation: 0,
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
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
          gradient: const LinearGradient(
            colors: [AppColors.gradientStart, AppColors.gradientEnd],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          boxShadow: [
            BoxShadow(
              color: AppColors.primaryPink.withValues(alpha: 0.35),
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
  const GulabiLogo({super.key, this.size = 48, this.color = AppColors.primaryPink});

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
          content: Text(msg),
          duration: duration,
          backgroundColor: error ? AppColors.error : AppColors.success,
          behavior: SnackBarBehavior.floating,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
          margin: const EdgeInsets.all(16),
        ),
      );
  }
}
