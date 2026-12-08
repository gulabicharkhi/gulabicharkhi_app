import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../utils/app_theme.dart';
import '../services/auth_service.dart';
import '../services/shop_service.dart';
import '../services/referral_service.dart';
import '../widgets/team_widgets.dart';
import '../widgets/shop_widgets.dart';
import 'orders_screen.dart';

const _pink = Color(0xFFDD7BDF);
const _purple = Color(0xFFDD7BDF);

/// Checkout: delivery address -> payment method -> place order.
/// [lines] = [{product, qty}]. [fromCart] = true when it came from the cart (the cart is cleared after the order).
/// "Buy now" passes a single line with fromCart = false (the cart stays as it is).
class CheckoutScreen extends StatefulWidget {
  final List<Map<String, dynamic>> lines;
  final bool fromCart;
  const CheckoutScreen({super.key, required this.lines, required this.fromCart});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _line1 = TextEditingController();
  final _line2 = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _pin = TextEditingController();

  String _method = 'cod'; // cod | online
  bool _placing = false;
  int _points = 0;          // my Refer & Earn points balance
  bool _usePoints = true;   // pay with points (on by default when I have some)

  num get _subtotal => widget.lines.fold<num>(
      0, (s, l) => s + ((l['product']['price'] as num? ?? 0) * (l['qty'] as int)));
  num get _ship => ShopConfig.shippingFor(_subtotal);
  int get _redeem => _usePoints ? ReferralConfig.redeemable(_points, _subtotal) : 0;
  num get _total => _subtotal + _ship - _redeem;
  int get _count => widget.lines.fold(0, (s, l) => s + (l['qty'] as int));

  @override
  void initState() {
    super.initState();
    _prefill();
    _loadPoints();
  }

  Future<void> _loadPoints() async {
    final r = await ReferralService.me();
    if (!mounted || r['success'] != true) return;
    setState(() => _points = (r['points'] as num?)?.toInt() ?? 0);
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _line1, _line2, _city, _state, _pin]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _prefill() async {
    // 1) the address of the last order, 2) otherwise name / phone / city from the profile
    final res = await ShopService.lastAddress();
    if (!mounted) return;
    final a = res['address'];
    if (res['success'] == true && a is Map) {
      _name.text = (a['name'] ?? '').toString();
      _phone.text = (a['phone'] ?? '').toString();
      _line1.text = (a['line1'] ?? '').toString();
      _line2.text = (a['line2'] ?? '').toString();
      _city.text = (a['city'] ?? '').toString();
      _state.text = (a['state'] ?? '').toString();
      _pin.text = (a['pincode'] ?? '').toString();
      setState(() {});
      return;
    }
    final u = await AuthService.getCurrentUser();
    if (!mounted || u == null) return;
    _name.text = (u['name'] ?? '').toString();
    _phone.text = (u['phone'] ?? '').toString().replaceAll(RegExp(r'\D'), '');
    _city.text = (u['city'] ?? '').toString();
    setState(() {});
  }

  Future<void> _place() async {
    if (_placing) return;
    if (!(_formKey.currentState?.validate() ?? false)) {
      AppUi.snack(context, 'Please fix the highlighted fields', error: true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _placing = true);

    final phone = _phone.text.replaceAll(RegExp(r'\D'), '');
    final res = await ShopService.placeOrder(
      items: [
        for (final l in widget.lines) {'productId': l['product']['id'].toString(), 'qty': l['qty']}
      ],
      address: {
        'name': _name.text.trim(),
        'phone': phone.length > 10 ? phone.substring(phone.length - 10) : phone,
        'line1': _line1.text.trim(),
        'line2': _line2.text.trim(),
        'city': _city.text.trim(),
        'state': _state.text.trim(),
        'pincode': _pin.text.trim(),
      },
      paymentMethod: _method,
      usePoints: _redeem > 0,
    );
    if (!mounted) return;
    setState(() => _placing = false);

    if (res['success'] != true || res['order'] is! Map) {
      AppUi.snack(context, (res['message'] ?? 'Could not place the order').toString(), error: true);
      return;
    }
    if (widget.fromCart) Cart.clear();
    final order = Map<String, dynamic>.from(res['order']);
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => OrderSuccessScreen(order: order)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kTeamPageBg,
      body: Column(
        children: [
          const GradientHeader(title: 'Checkout', subtitle: 'Delivery & payment'),
          Expanded(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                children: [
                  _card(
                    title: 'Delivery address',
                    icon: Icons.location_on_outlined,
                    child: Column(children: [
                      _field(_name, 'Full name', icon: Icons.person_outline_rounded,
                          validator: (v) => (v ?? '').trim().length < 2 ? 'Enter your name' : null),
                      _field(_phone, 'Mobile number',
                          icon: Icons.phone_outlined,
                          keyboard: TextInputType.phone,
                          formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                          validator: (v) => RegExp(r'^[6-9]\d{9}$').hasMatch((v ?? '').trim())
                              ? null
                              : 'Enter a valid 10-digit number'),
                      _field(_line1, 'House no., building, street',
                          icon: Icons.home_outlined,
                          validator: (v) => (v ?? '').trim().length < 5 ? 'Enter your address' : null),
                      _field(_line2, 'Landmark / area (optional)', icon: Icons.flag_outlined),
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          child: _field(_city, 'City',
                              validator: (v) => (v ?? '').trim().length < 2 ? 'Enter city' : null),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _field(_pin, 'Pincode',
                              keyboard: TextInputType.number,
                              formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                              validator: (v) => RegExp(r'^\d{6}$').hasMatch((v ?? '').trim()) ? null : '6 digits'),
                        ),
                      ]),
                      _field(_state, 'State',
                          validator: (v) => (v ?? '').trim().length < 2 ? 'Enter state' : null, last: true),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  _card(
                    title: 'Payment method',
                    icon: Icons.payments_outlined,
                    child: Column(children: [
                      _methodTile('cod', 'Cash on delivery', 'Pay when the order arrives', Icons.money_rounded),
                      const SizedBox(height: 8),
                      _methodTile('online', 'UPI / Card / Netbanking', 'Test mode - no real money is charged yet',
                          Icons.account_balance_wallet_outlined),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  if (_points > 0 && ReferralConfig.redeemable(_points, _subtotal) > 0) ...[
                    _card(
                      title: 'Reward points',
                      icon: Icons.stars_rounded,
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: Color(0xFFDD7BDF),
                        title: Text('Use ${ReferralConfig.redeemable(_points, _subtotal)} points',
                            style: const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text(
                            'Save ${rupee(ReferralConfig.redeemable(_points, _subtotal))} on this order  •  You have $_points points',
                            style: const TextStyle(fontSize: 12)),
                        value: _usePoints,
                        onChanged: (v) => setState(() => _usePoints = v),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  _card(
                    title: 'Order summary ($_count ${_count == 1 ? 'item' : 'items'})',
                    icon: Icons.receipt_long_outlined,
                    child: Column(children: [
                      for (final l in widget.lines) _summaryLine(l),
                      const Divider(height: 22),
                      _row('Subtotal', rupee(_subtotal)),
                      _row('Delivery', _ship == 0 ? 'FREE' : rupee(_ship),
                          color: _ship == 0 ? Colors.black : null),
                      if (_redeem > 0) _row('Points discount', '- ${rupee(_redeem)}', color: Color(0xFFF2F2F2)),
                      const Divider(height: 22),
                      _row('Total', rupee(_total), bold: true),
                    ]),
                  ),
                ],
              ),
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.of(context).padding.bottom),
            decoration: BoxDecoration(
              color: AppPal.card,
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 14, offset: const Offset(0, -4))],
            ),
            child: GestureDetector(
              onTap: _placing ? null : _place,
              child: Container(
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFFDD7BDF), Color(0xFFDD7BDF)]),
                  borderRadius: const BorderRadius.all(Radius.circular(14)),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.32), blurRadius: 12, offset: const Offset(0, 5))],
                ),
                child: _placing
                    ? const SizedBox(
                        width: 24, height: 24, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2.6))
                    : Text(_method == 'cod' ? 'Place order · ${rupee(_total)}' : 'Pay & place order · ${rupee(_total)}',
                        style: const TextStyle(color: Colors.black, fontSize: 16, fontWeight: FontWeight.w800)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({required String title, required IconData icon, required Widget child}) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.all(Radius.circular(16))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: 19, color: Colors.black),
            const SizedBox(width: 8),
            Text(title, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppPal.text)),
          ]),
          const SizedBox(height: 14),
          child,
        ]),
      );

  Widget _field(
    TextEditingController c,
    String label, {
    IconData? icon,
    TextInputType? keyboard,
    List<TextInputFormatter>? formatters,
    String? Function(String?)? validator,
    bool last = false,
  }) =>
      Padding(
        padding: EdgeInsets.only(bottom: last ? 0 : 12),
        child: TextFormField(
          controller: c,
          keyboardType: keyboard,
          inputFormatters: formatters,
          validator: validator,
          textInputAction: last ? TextInputAction.done : TextInputAction.next,
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            labelText: label,
            labelStyle: const TextStyle(fontSize: 13.5, color: Colors.black),
            prefixIcon: icon == null ? null : Icon(icon, size: 19, color: Colors.black),
            filled: true,
            fillColor: AppPal.soft,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14)), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(
                borderRadius: const BorderRadius.all(Radius.circular(14)), borderSide: BorderSide(color: AppPal.line)),
            focusedBorder: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(14)), borderSide: BorderSide(color: Color(0xFFE0E0E0), width: 1.5)),
            errorBorder: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(14)), borderSide: BorderSide(color: Color(0xFFE0E0E0))),
            focusedErrorBorder: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(14)), borderSide: BorderSide(color: Color(0xFFE0E0E0), width: 1.5)),
          ),
        ),
      );

  Widget _methodTile(String id, String title, String sub, IconData icon) {
    final sel = _method == id;
    return GestureDetector(
      onTap: () => setState(() => _method = id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: sel ? AppPal.tint : AppPal.soft,
          borderRadius: const BorderRadius.all(Radius.circular(12)),
          border: Border.all(color: sel ? Color(0xFFE0E0E0) : AppPal.line, width: sel ? 1.6 : 1),
        ),
        child: Row(children: [
          Icon(icon, color: sel ? Colors.black : AppPal.muted),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppPal.text)),
              Text(sub, style: const TextStyle(fontSize: 11.5, color: Colors.black)),
            ]),
          ),
          Icon(sel ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
              color: sel ? Colors.black : Colors.black),
        ]),
      ),
    );
  }

  Widget _summaryLine(Map<String, dynamic> l) {
    final p = Map<String, dynamic>.from(l['product']);
    final qty = l['qty'] as int;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(12)),
          child: SizedBox(width: 48, height: 48, child: ProductPic(product: p)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text('${p['name']}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppPal.text)),
        ),
        const SizedBox(width: 8),
        Text('x$qty', style: const TextStyle(color: Colors.black, fontSize: 12.5)),
        const SizedBox(width: 10),
        Text(rupee((p['price'] as num? ?? 0) * qty), style: const TextStyle(fontWeight: FontWeight.w800)),
      ]),
    );
  }

  Widget _row(String l, String r, {bool bold = false, Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Text(l,
              style: TextStyle(
                  fontSize: bold ? 15 : 13.5,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                  color: bold ? AppPal.text : AppPal.muted)),
          const Spacer(),
          Text(r,
              style: TextStyle(
                  fontSize: bold ? 18 : 13.5,
                  fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
                  color: color ?? AppPal.text)),
        ]),
      );
}
