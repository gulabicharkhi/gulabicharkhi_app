import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../widgets/auth_widgets.dart';
import '../services/auth_service.dart';
import 'otp_screen.dart';

/// Forgot Password - Step 1: enter email -> OTP is sent -> OTP screen
class ForgotPasswordScreen extends StatefulWidget {
  final String? prefillEmail;
  const ForgotPasswordScreen({super.key, this.prefillEmail});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.prefillEmail != null) _emailCtrl.text = widget.prefillEmail!;
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    FocusScope.of(context).unfocus();
    if (_isLoading || !_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    final email = _emailCtrl.text.trim().toLowerCase();
    final result = await AuthService.forgotPassword(email: email);

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success'] == true) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => OtpScreen(
            email: email,
            isReset: true,
            emailSent: result['emailSent'] != false,
            emailError: result['emailError'],
            devOtp: result['devOtp'],
          ),
        ),
      );
    } else {
      AppUi.snack(context, result['message'] ?? 'Could not send OTP',
          error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthBackground(
      child: Column(
        children: [
          const AuthBackButton(),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const AuthBadge(icon: Icons.lock_reset_rounded),
                        const SizedBox(height: 26),
                        const AuthTitle(
                          first: 'Forgot',
                          accent: 'password?',
                          subtitle:
                              'Enter your registered email.\nWe will send you a 6-digit OTP.',
                          divider: false,
                        ),
                        const SizedBox(height: 28),
                        AuthCard(
                          child: Column(
                            children: [
                              AuthField(
                                label: 'Email',
                                controller: _emailCtrl,
                                hint: 'you@example.com',
                                icon: Icons.mail_outline_rounded,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.email],
                                onSubmitted: (_) => _sendOtp(),
                                validator: AuthValidators.email,
                              ),
                              const SizedBox(height: 22),
                              GradientButton(
                                text: 'Send OTP',
                                icon: Icons.send_rounded,
                                isLoading: _isLoading,
                                onPressed: _sendOtp,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        TextButton.icon(
                          onPressed: () => Navigator.pop(context),
                          style: TextButton.styleFrom(
                              foregroundColor: AppColors.ink),
                          icon: const Icon(Icons.arrow_back_rounded, size: 18),
                          label: const Text(
                            'Back to login',
                            style: TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
