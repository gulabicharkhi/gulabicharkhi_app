import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../widgets/auth_widgets.dart';
import '../services/auth_service.dart';
import 'otp_screen.dart';

/// Register -> OTP is sent to the email -> OtpScreen
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _cityCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _refCtrl.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    FocusScope.of(context).unfocus();
    if (_isLoading || !_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    final email = _emailCtrl.text.trim().toLowerCase();
    final result = await AuthService.register(
      email: email,
      password: _passCtrl.text,
      name: _nameCtrl.text.trim(),
      city: _cityCtrl.text.trim(),
      referralCode: _refCtrl.text.trim(),
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success'] == true) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => OtpScreen(
            email: (result['email'] ?? email).toString(),
            emailSent: result['emailSent'] != false,
            emailError: result['emailError']?.toString(),
            devOtp: result['devOtp']?.toString(),
          ),
        ),
      );
    } else {
      AppUi.snack(context, (result['message'] ?? 'Registration failed').toString(),
          error: true);
    }
  }

  String? _required(String? v, String msg) =>
      (v == null || v.trim().isEmpty) ? msg : null;

  @override
  Widget build(BuildContext context) {
    return AuthBackground(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AuthLogo(height: 52),
                  const SizedBox(height: 24),
                  const AuthTitle(
                    first: 'Create',
                    accent: 'Account',
                    subtitle: 'Join the Kite Battle Arena',
                  ),
                  const SizedBox(height: 24),
                  AuthCard(
                    child: Column(
                      children: [
                        AuthField(
                          label: 'Full Name',
                          controller: _nameCtrl,
                          hint: 'Enter your full name',
                          icon: Icons.person_outline_rounded,
                          textCapitalization: TextCapitalization.words,
                          validator: (v) => _required(v, 'Name required'),
                        ),
                        const SizedBox(height: 16),
                        AuthField(
                          label: 'City',
                          controller: _cityCtrl,
                          hint: 'e.g. Jaipur',
                          icon: Icons.location_on_outlined,
                          textCapitalization: TextCapitalization.words,
                          validator: (v) => _required(v, 'City required'),
                        ),
                        const SizedBox(height: 16),
                        AuthField(
                          label: 'Email',
                          controller: _emailCtrl,
                          hint: 'you@example.com',
                          icon: Icons.mail_outline_rounded,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          validator: AuthValidators.email,
                        ),
                        const SizedBox(height: 16),
                        AuthField(
                          label: 'Password',
                          controller: _passCtrl,
                          hint: 'Create a password',
                          icon: Icons.lock_outline_rounded,
                          isPassword: true,
                          validator: AuthValidators.password,
                        ),
                        const SizedBox(height: 16),
                        AuthField(
                          label: 'Referral Code (Optional)',
                          controller: _refCtrl,
                          hint: 'Enter referral code',
                          icon: Icons.card_giftcard_rounded,
                          textCapitalization: TextCapitalization.characters,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _register(),
                        ),
                        const SizedBox(height: 20),
                        GradientButton(
                          text: 'Register',
                          icon: Icons.person_add_alt_1_rounded,
                          isLoading: _isLoading,
                          onPressed: _register,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('Already have an account? ',
                          style: const TextStyle(color: AppColors.ink, fontSize: 15, fontWeight: FontWeight.w500)),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => Navigator.maybePop(context),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 6),
                          child: Text('Sign in',
                              style: TextStyle(
                                  color: AppColors.pink,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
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
