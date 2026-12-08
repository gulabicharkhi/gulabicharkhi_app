import 'package:flutter/material.dart';
import '../utils/app_theme.dart';

/// Shared building blocks for Login / Register / Forgot / Reset / OTP screens.
/// Look: cream page, pink + lavender circles, a kite at the top-right,
/// big indigo title with a pink accent word, white pill fields (no card).

// ─────────────────────────────────────────────────────────────────────────
// Background: cream + pastel circles + dotted grid + kite
// ─────────────────────────────────────────────────────────────────────────
class AuthBackground extends StatelessWidget {
  final Widget child;
  const AuthBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: PastelBackground(
        kite: true,
        child: SafeArea(child: child),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Logo: pink "G" with a thread line on both sides
// ─────────────────────────────────────────────────────────────────────────
class AuthLogo extends StatelessWidget {
  final double height;
  const AuthLogo({super.key, this.height = 56});

  @override
  Widget build(BuildContext context) => GulabiLogo(size: height * 0.9);
}

// ─────────────────────────────────────────────────────────────────────────
// Round white back button
// ─────────────────────────────────────────────────────────────────────────
class AuthBackButton extends StatelessWidget {
  const AuthBackButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 18, top: 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: GestureDetector(
          onTap: () => Navigator.maybePop(context),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.92),
              borderRadius: const BorderRadius.all(Radius.circular(15)),
              boxShadow: AppPal.shadow,
            ),
            child: const Icon(Icons.arrow_back_ios_new_rounded, size: 17, color: AppColors.ink),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Title: indigo word + pink accent word, subtitle, optional ornament line
// ─────────────────────────────────────────────────────────────────────────
class AuthTitle extends StatelessWidget {
  final String first;
  final String accent;
  final String subtitle;
  final bool divider;
  const AuthTitle({
    super.key,
    required this.first,
    required this.accent,
    required this.subtitle,
    this.divider = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$first ',
                style: const TextStyle(
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: AppColors.ink,
                ),
              ),
              ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (r) => AppColors.textGradient.createShader(r),
                child: Text(
                  accent,
                  style: const TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            height: 1.5,
            fontWeight: FontWeight.w500,
            color: AppColors.ink,
          ),
        ),
        if (divider) ...[
          const SizedBox(height: 16),
          const OrnamentDivider(width: 290),
        ],
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Form holder (the new design has no card - the fields sit on the page)
// ─────────────────────────────────────────────────────────────────────────
class AuthCard extends StatelessWidget {
  final Widget child;
  const AuthCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) => SizedBox(width: double.infinity, child: child);
}

// ─────────────────────────────────────────────────────────────────────────
// Text field: label above, white pill, leading icon, show/hide toggle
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
        borderRadius: const BorderRadius.all(Radius.circular(24)),
        borderSide: BorderSide(color: c, width: w),
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            widget.label,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.circular(24)),
            boxShadow: AppPal.shadow,
          ),
          child: TextFormField(
            controller: widget.controller,
            keyboardType: widget.keyboardType,
            textInputAction: widget.textInputAction,
            textCapitalization: widget.textCapitalization,
            autofillHints: widget.autofillHints,
            obscureText: widget.isPassword && _obscure,
            onFieldSubmitted: widget.onSubmitted,
            cursorColor: AppColors.pink,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w500,
              color: AppColors.ink,
            ),
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w400,
                color: AppColors.muted,
              ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
              prefixIcon: widget.icon == null
                  ? null
                  : Icon(widget.icon, size: 23, color: AppColors.ink),
              suffixIcon: widget.isPassword
                  ? IconButton(
                      splashRadius: 20,
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        size: 22,
                        color: AppColors.ink,
                      ),
                    )
                  : null,
              border: _border(Colors.transparent),
              enabledBorder: _border(Colors.transparent),
              focusedBorder: _border(AppColors.pink, 1.4),
              errorBorder: _border(AppColors.error, 1.2),
              focusedErrorBorder: _border(AppColors.error, 1.4),
              errorStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.error),
            ),
            validator: widget.validator,
          ),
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
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF3A6EA), Color(0xFFB9C3FF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.all(Radius.circular(26)),
        boxShadow: [
          BoxShadow(
            color: AppColors.pink.withValues(alpha: 0.22),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: 40),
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
