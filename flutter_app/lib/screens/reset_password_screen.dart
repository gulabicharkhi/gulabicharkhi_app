import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../widgets/auth_widgets.dart';
import '../services/auth_service.dart';
import 'login_screen.dart';

/// Forgot Password - Step 3: set a new password after OTP verification.
/// Success -> Login screen (you will have to log in with the new password).
class ResetPasswordScreen extends StatefulWidget {
  final String email;
  final String resetToken;
  const ResetPasswordScreen({
    super.key,
    required this.email,
    required this.resetToken,
  });

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _reset() async {
    FocusScope.of(context).unfocus();
    if (_isLoading || !_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    final result = await AuthService.resetPassword(
      email: widget.email,
      resetToken: widget.resetToken,
      newPassword: _passCtrl.text,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success'] == true) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => LoginScreen(
            prefillEmail: widget.email,
            infoMessage: 'Password reset done! Log in with the new password.',
          ),
        ),
        (route) => false,
      );
    } else {
      AppUi.snack(context, result['message'] ?? 'Could not reset password',
          error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthBackground(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AuthBadge(icon: Icons.lock_outline_rounded),
                  const SizedBox(height: 26),
                  const AuthTitle(
                    first: 'Reset',
                    accent: 'password',
                    subtitle: 'Set a new password for your account',
                  ),
                  const SizedBox(height: 28),
                  AuthCard(
                    child: Column(
                      children: [
                        AuthField(
                          label: 'New password',
                          controller: _passCtrl,
                          hint: 'At least 6 characters',
                          icon: Icons.lock_outline_rounded,
                          isPassword: true,
                          validator: AuthValidators.password,
                        ),
                        const SizedBox(height: 16),
                        AuthField(
                          label: 'Confirm new password',
                          controller: _confirmCtrl,
                          hint: 'Re-enter new password',
                          icon: Icons.lock_reset_rounded,
                          isPassword: true,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _reset(),
                          validator: (v) {
                            if (v == null || v.isEmpty) {
                              return 'Confirm your password';
                            }
                            if (v != _passCtrl.text) {
                              return 'Passwords do not match';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 22),
                        GradientButton(
                          text: 'Reset password',
                          icon: Icons.check_circle_outline_rounded,
                          isLoading: _isLoading,
                          onPressed: _reset,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  TextButton.icon(
                    onPressed: () => Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                      (route) => false,
                    ),
                    style: TextButton.styleFrom(
                        foregroundColor: AppColors.primaryPurple),
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: const Text(
                      'Back to login',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
