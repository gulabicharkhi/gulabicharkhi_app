import 'package:flutter/material.dart';
import '../utils/app_theme.dart';

/// Shared building blocks for Login / Register / Forgot / Reset screens.
/// Font: Inter (set globally in AppTheme). Logo: assets/images/logo.png

// ─────────────────────────────────────────────────────────────────────────
// Background: soft pink with two blurred colour blobs
// ─────────────────────────────────────────────────────────────────────────
class AuthBackground extends StatelessWidget {
  final Widget child;
  const AuthBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPal.pageBg,
      body: Stack(
        children: [
          // top-right pink glow
          Positioned(
            top: -120,
            right: -90,
            child: _blob(300, AppColors.primaryPink.withValues(alpha: 0.28)),
          ),
          // top-left purple glow
          Positioned(
            top: -80,
            left: -130,
            child: _blob(280, AppColors.primaryPurple.withValues(alpha: 0.22)),
          ),
          // bottom glow
          Positioned(
            bottom: -140,
            right: -60,
            child: _blob(300, AppColors.primaryPurple.withValues(alpha: 0.14)),
          ),
          SafeArea(child: child),
        ],
      ),
    );
  }

  Widget _blob(double size, Color color) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
          ),
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────
// Logo (the user's logo image; falls back to the drawn G logo)
// ─────────────────────────────────────────────────────────────────────────
class AuthLogo extends StatelessWidget {
  final double height;
  const AuthLogo({super.key, this.height = 56});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/logo.png',
      height: height,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => GulabiLogo(size: height * 0.8),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Round white back button
// ─────────────────────────────────────────────────────────────────────────
class AuthBackButton extends StatelessWidget {
  const AuthBackButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 20, top: 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Material(
          color: AppPal.card,
          elevation: 0,
          shadowColor: Colors.black12,
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          child: InkWell(
            borderRadius: const BorderRadius.all(Radius.circular(12)),
            onTap: () => Navigator.maybePop(context),
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.all(Radius.circular(12)),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryPink.withValues(alpha: 0.10),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(Icons.arrow_back_ios_new_rounded,
                  size: 16, color: AppPal.text),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Title with a gradient accent word + subtitle
// ─────────────────────────────────────────────────────────────────────────
class AuthTitle extends StatelessWidget {
  final String first;
  final String accent;
  final String subtitle;
  const AuthTitle({
    super.key,
    required this.first,
    required this.accent,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              '$first ',
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
                color: AppPal.text,
              ),
            ),
            ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (r) => const LinearGradient(
                colors: [AppColors.gradientStart, AppColors.gradientEnd],
              ).createShader(r),
              child: Text(
                accent,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14.5,
            height: 1.45,
            fontWeight: FontWeight.w400,
            color: AppPal.muted,
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// White rounded card that holds the form
// ─────────────────────────────────────────────────────────────────────────
class AuthCard extends StatelessWidget {
  final Widget child;
  const AuthCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
      decoration: BoxDecoration(
        color: AppPal.card,
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        border: Border.all(color: Colors.white.withValues(alpha: 0.9)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryPurple.withValues(alpha: 0.10),
            blurRadius: 32,
            offset: const Offset(0, 14),
          ),
          BoxShadow(
            color: AppColors.primaryPink.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Text field with label above, optional leading icon and show/hide toggle
// ─────────────────────────────────────────────────────────────────────────
class AuthField extends StatefulWidget {
  final String label;
  final TextEditingController controller;
  final String hint;
  final IconData? icon;
  final bool isPassword;
  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final TextCapitalization textCapitalization;
  final String? Function(String?)? validator;
  final void Function(String)? onSubmitted;
  final Iterable<String>? autofillHints;

  const AuthField({
    super.key,
    required this.label,
    required this.controller,
    required this.hint,
    this.icon,
    this.isPassword = false,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.next,
    this.textCapitalization = TextCapitalization.none,
    this.validator,
    this.onSubmitted,
    this.autofillHints,
  });

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  bool _obscure = true;

  OutlineInputBorder _border(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: c, width: w),
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 7),
          child: Text(
            widget.label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppPal.text,
            ),
          ),
        ),
        TextFormField(
          controller: widget.controller,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          textCapitalization: widget.textCapitalization,
          autofillHints: widget.autofillHints,
          obscureText: widget.isPassword && _obscure,
          onFieldSubmitted: widget.onSubmitted,
          cursorColor: AppColors.primaryPink,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: AppPal.text,
          ),
          decoration: InputDecoration(
            hintText: widget.hint,
            hintStyle: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w400,
              color: Color(0xFFB4ABC0),
            ),
            filled: true,
            fillColor: AppPal.soft,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            prefixIcon: widget.icon == null
                ? null
                : Icon(widget.icon, size: 20, color: const Color(0xFFB08FB0)),
            suffixIcon: widget.isPassword
                ? IconButton(
                    splashRadius: 20,
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                      color: const Color(0xFFB08FB0),
                    ),
                  )
                : null,
            border: _border(AppPal.line),
            enabledBorder: _border(AppPal.line),
            focusedBorder: _border(AppColors.primaryPink, 1.6),
            errorBorder: _border(AppColors.error),
            focusedErrorBorder: _border(AppColors.error, 1.6),
            errorStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
          ),
          validator: widget.validator,
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Gradient icon badge (Forgot / Reset screens)
// ─────────────────────────────────────────────────────────────────────────
class AuthBadge extends StatelessWidget {
  final IconData icon;
  const AuthBadge({super.key, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 76,
      height: 76,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.gradientStart, AppColors.gradientEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryPink.withValues(alpha: 0.35),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: 36),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Small helpers for validation (shared)
// ─────────────────────────────────────────────────────────────────────────
class AuthValidators {
  static final _email = RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$');

  static String? email(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Email required';
    if (!_email.hasMatch(t)) return 'Enter a valid email';
    return null;
  }

  static String? password(String? v) {
    if (v == null || v.isEmpty) return 'Password required';
    if (v.length < 6) return 'Min 6 characters';
    return null;
  }
}
