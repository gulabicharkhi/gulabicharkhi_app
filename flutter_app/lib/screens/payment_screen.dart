import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../utils/app_theme.dart';
import '../services/subscription_service.dart';
import '../widgets/team_widgets.dart';

/// Payment screen for a subscription plan. Pops with `true` after a successful payment.
///
/// ⚠️ IMPORTANT: [_charge] below is a DEMO. It does not move any real money.
/// Before release, replace it with a real gateway (Razorpay / PhonePe / Cashfree...)
/// and verify the payment on your backend, then activate the plan from the server.
class PaymentScreen extends StatefulWidget {
  final SubPlan plan;
  const PaymentScreen({super.key, required this.plan});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  static const _gstRate = 0.18;

  String _method = 'upi'; // upi | card | netbanking
  bool _paying = false;

  final _upi = TextEditingController();
  final _cardNo = TextEditingController();
  final _cardName = TextEditingController();
  final _expiry = TextEditingController();
  final _cvv = TextEditingController();
  String _bank = 'State Bank of India';

  static const _banks = [
    'State Bank of India',
    'HDFC Bank',
    'ICICI Bank',
    'Axis Bank',
    'Punjab National Bank',
    'Kotak Mahindra Bank',
  ];

  @override
  void dispose() {
    _upi.dispose();
    _cardNo.dispose();
    _cardName.dispose();
    _expiry.dispose();
    _cvv.dispose();
    super.dispose();
  }

  double get _gst => widget.plan.price * _gstRate;
  double get _total => widget.plan.price + _gst;

  String? _validate() {
    switch (_method) {
      case 'upi':
        if (!RegExp(r'^[\w.\-]{2,}@[A-Za-z]{2,}$').hasMatch(_upi.text.trim())) {
          return 'Enter a valid UPI ID (e.g. name@upi)';
        }
        break;
      case 'card':
        if (_cardNo.text.replaceAll(' ', '').length != 16) return 'Enter a valid 16-digit card number';
        if (_cardName.text.trim().length < 2) return 'Enter the name on the card';
        if (!RegExp(r'^(0[1-9]|1[0-2])/\d{2}$').hasMatch(_expiry.text.trim())) return 'Expiry must be MM/YY';
        if (_cvv.text.length != 3) return 'Enter the 3-digit CVV';
        break;
    }
    return null;
  }

  /// DEMO charge. Replace with the real gateway call.
  Future<bool> _charge() async {
    await Future.delayed(const Duration(seconds: 2));
    return true;
  }

  Future<void> _pay() async {
    if (_paying) return;
    final err = _validate();
    if (err != null) {
      AppUi.snack(context, err, error: true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _paying = true);
    final ok = await _charge();
    if (ok) await SubscriptionService.activate(widget.plan);
    if (!mounted) return;
    setState(() => _paying = false);

    if (!ok) {
      AppUi.snack(context, 'Payment failed. Please try again.', error: true);
      return;
    }
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 6),
            const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 64),
            const SizedBox(height: 12),
            const Text('Payment successful',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: AppColors.textDark)),
            const SizedBox(height: 6),
            Text(
              '${widget.plan.name} plan is active.\nYou can now create up to ${widget.plan.maxTeams} teams.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13.5, height: 1.4, color: AppColors.textGrey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Create my team',
                style: TextStyle(color: AppColors.primaryPink, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kTeamPageBg,
      body: Column(
        children: [
          const GradientHeader(title: 'Payment', subtitle: 'Secure checkout'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              children: [
                _summary(),
                const SectionLabel('Pay using'),
                _methodTile('upi', Icons.account_balance_wallet_outlined, 'UPI', 'Google Pay, PhonePe, Paytm'),
                _methodTile('card', Icons.credit_card_rounded, 'Debit / Credit card', 'Visa, Mastercard, RuPay'),
                _methodTile('netbanking', Icons.account_balance_outlined, 'Net banking', 'All major banks'),
                const SizedBox(height: 6),
                WhiteCard(child: _methodForm()),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: GradientButton(
                text: 'Pay ₹${_total.toStringAsFixed(2)}',
                icon: Icons.lock_rounded,
                isLoading: _paying,
                onPressed: _pay,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summary() {
    Widget row(String l, String r, {bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Expanded(
                child: Text(l,
                    style: TextStyle(
                        fontSize: bold ? 15 : 13.5,
                        fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                        color: AppColors.textDark)),
              ),
              Text(r,
                  style: TextStyle(
                      fontSize: bold ? 17 : 13.5,
                      fontWeight: bold ? FontWeight.w900 : FontWeight.w600,
                      color: bold ? AppColors.primaryPink : AppColors.textDark)),
            ],
          ),
        );
    return WhiteCard(
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: kTeamHeaderColors),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.workspace_premium_rounded, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${widget.plan.name} plan',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                    Text('Up to ${widget.plan.maxTeams} teams • 1 month',
                        style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 22),
          row('Plan price', '₹${widget.plan.price}'),
          row('GST (18%)', '₹${_gst.toStringAsFixed(2)}'),
          const Divider(height: 18),
          row('Total', '₹${_total.toStringAsFixed(2)}', bold: true),
        ],
      ),
    );
  }

  Widget _methodTile(String id, IconData icon, String title, String sub) {
    final on = _method == id;
    return GestureDetector(
      onTap: () => setState(() => _method = id),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: on ? AppColors.primaryPink : Colors.transparent, width: 1.6),
        ),
        child: Row(
          children: [
            Icon(icon, color: on ? AppColors.primaryPink : AppColors.textGrey),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                  Text(sub, style: const TextStyle(fontSize: 11.5, color: AppColors.textGrey)),
                ],
              ),
            ),
            Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                color: on ? AppColors.primaryPink : AppColors.textGrey, size: 20),
          ],
        ),
      ),
    );
  }

  InputDecoration _dec(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: AppColors.fieldFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.fieldBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.fieldBorder),
        ),
      );

  Widget _methodForm() {
    const style = TextStyle(fontSize: 14.5, color: AppColors.textDark);
    switch (_method) {
      case 'upi':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('UPI ID',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
            const SizedBox(height: 6),
            TextField(
              controller: _upi,
              style: style,
              keyboardType: TextInputType.emailAddress,
              decoration: _dec('yourname@upi'),
            ),
          ],
        );
      case 'card':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _cardNo,
              style: style,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, _CardNumberFormatter()],
              decoration: _dec('Card number'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _cardName,
              style: style,
              textCapitalization: TextCapitalization.characters,
              decoration: _dec('Name on card'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _expiry,
                    style: style,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9/]')), LengthLimitingTextInputFormatter(5)],
                    decoration: _dec('MM/YY'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _cvv,
                    style: style,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                    decoration: _dec('CVV'),
                  ),
                ),
              ],
            ),
          ],
        );
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Select your bank',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              value: _bank,
              isExpanded: true,
              style: style,
              decoration: _dec('Bank'),
              items: [for (final b in _banks) DropdownMenuItem(value: b, child: Text(b))],
              onChanged: (v) => setState(() => _bank = v ?? _bank),
            ),
          ],
        );
    }
  }
}

class _CardNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue v) {
    final digits = v.text.replaceAll(' ', '');
    final capped = digits.length > 16 ? digits.substring(0, 16) : digits;
    final buf = StringBuffer();
    for (var i = 0; i < capped.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write(' ');
      buf.write(capped[i]);
    }
    final s = buf.toString();
    return TextEditingValue(text: s, selection: TextSelection.collapsed(offset: s.length));
  }
}
