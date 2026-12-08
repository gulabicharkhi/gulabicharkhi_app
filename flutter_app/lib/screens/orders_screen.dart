import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../services/shop_service.dart';
import '../widgets/team_widgets.dart';
import '../widgets/shop_widgets.dart';

const _pink = Color(0xFFDD7BDF);
const _purple = Color(0xFFB3BFFF);

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String _fmtDate(dynamic iso) {
  final d = DateTime.tryParse((iso ?? '').toString())?.toLocal();
  if (d == null) return '';
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '${d.day} ${_months[d.month - 1]} ${d.year}, $h:$m ${d.hour >= 12 ? 'PM' : 'AM'}';
}

class _St {
  final String label;
  final Color fg;
  final Color bg;
  const _St(this.label, this.fg, this.bg);
}

_St _statusOf(String s) {
  switch (s) {
    case 'confirmed':
      return _St('Confirmed', const Color(0xFFB3BFFF), AppPal.tintPurple);
    case 'shipped':
      return const _St('Shipped', Color(0xFF0369A1), Color(0xFFE0F2FE));
    case 'delivered':
      return _St('Delivered', AppPal.green, AppPal.greenBg);
    case 'cancelled':
      return _St('Cancelled', AppPal.red, AppPal.redBg);
    default:
      return _St('Placed', AppPal.amber, AppPal.amberBg);
  }
}

String _payLabel(Map<String, dynamic> o) {
  final cod = o['paymentMethod'] == 'cod';
  final st = (o['paymentStatus'] ?? '').toString();
  if (cod) return st == 'paid' ? 'Cash on delivery (paid)' : 'Cash on delivery';
  if (st == 'refunded') return 'Online (refunded)';
  return 'Online (${st == 'paid' ? 'paid' : 'pending'})';
}

// ─────────────────────────────────────────────────────────────────────────
// ORDER PLACED (success)
// ─────────────────────────────────────────────────────────────────────────
class OrderSuccessScreen extends StatelessWidget {
  final Map<String, dynamic> order;
  const OrderSuccessScreen({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.popUntil(context, (r) => r.isFirst);
      },
      child: Scaffold(
        backgroundColor: kTeamPageBg,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Spacer(),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.3, end: 1),
                  duration: const Duration(milliseconds: 650),
                  curve: Curves.elasticOut,
                  builder: (_, v, child) => Transform.scale(scale: v, child: child),
                  child: Container(
                    width: 112,
                    height: 112,
                    decoration: const BoxDecoration(
                        shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFF22C55E), Color(0xFF16A34A)])),
                    child: const Icon(Icons.check_rounded, color: Colors.white, size: 68),
                  ),
                ),
                const SizedBox(height: 22),
                Text('Order placed!',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppPal.text)),
                const SizedBox(height: 8),
                Text('Thank you for shopping with Gulabi Charkhi.\nWe will get your order ready.',
                    textAlign: TextAlign.center, style: TextStyle(color: AppPal.muted, height: 1.45)),
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.all(Radius.circular(16))),
                  child: Column(children: [
                    _kv('Order no.', '#${order['orderNo']}'),
                    const SizedBox(height: 8),
                    _kv('Total', rupee(order['total'])),
                    const SizedBox(height: 8),
                    _kv('Payment', _payLabel(order)),
                  ]),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () => Navigator.pushReplacement(
                      context, MaterialPageRoute(builder: (_) => OrderDetailScreen(order: order))),
                  child: Container(
                    height: 54,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(colors: [_pink, _purple]),
                      borderRadius: BorderRadius.all(Radius.circular(14)),
                    ),
                    child: const Text('Track order',
                        style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                  ),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
                  child: const Text('Continue shopping',
                      style: TextStyle(color: AppColors.primaryPink, fontWeight: FontWeight.w800, fontSize: 15)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _kv(String k, String v) => Row(children: [
        Text(k, style: const TextStyle(color: AppColors.textGrey, fontSize: 13.5)),
        const Spacer(),
        Flexible(
          child: Text(v,
              textAlign: TextAlign.right,
              style: TextStyle(fontWeight: FontWeight.w800, color: AppPal.text, fontSize: 14)),
        ),
      ]);
}

// ─────────────────────────────────────────────────────────────────────────
// MY ORDERS (list)
// ─────────────────────────────────────────────────────────────────────────
class MyOrdersScreen extends StatefulWidget {
  const MyOrdersScreen({super.key});

  @override
  State<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends State<MyOrdersScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _orders = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await ShopService.orders();
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res['success'] == true) {
        _orders = ShopService.asList(res['orders']);
        _error = null;
      } else {
        _error = (res['message'] ?? 'Could not load your orders').toString();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kTeamPageBg,
      body: Column(
        children: [
          const GradientHeader(title: 'My Orders', subtitle: 'Track and manage your orders'),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: AppColors.primaryPink))
                : RefreshIndicator(
                    color: AppColors.primaryPink,
                    onRefresh: _load,
                    child: _orders.isEmpty
                        ? ListView(padding: const EdgeInsets.all(24), children: [
                            const SizedBox(height: 50),
                            EmptyState(
                              icon: _error != null ? Icons.wifi_off_rounded : Icons.inventory_2_outlined,
                              title: _error != null ? 'Could not load orders' : 'No orders yet',
                              message: _error ?? 'When you buy something from the Kite Shop it will show up here.',
                            ),
                          ])
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
                            itemCount: _orders.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 12),
                            itemBuilder: (_, i) => _orderCard(_orders[i]),
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _orderCard(Map<String, dynamic> o) {
    final st = _statusOf((o['status'] ?? '').toString());
    final items = ShopService.asList(o['items']);
    return GestureDetector(
      onTap: () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => OrderDetailScreen(order: o)));
        if (mounted) _load();
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.all(Radius.circular(16))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text('#${o['orderNo']}',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5, color: AppPal.text)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: st.bg, borderRadius: const BorderRadius.all(Radius.circular(8))),
              child: Text(st.label, style: TextStyle(color: st.fg, fontSize: 11.5, fontWeight: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 2),
          Text(_fmtDate(o['createdAt']), style: const TextStyle(fontSize: 11.5, color: AppColors.textGrey)),
          const SizedBox(height: 12),
          Row(children: [
            for (final it in items.take(4))
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ClipRRect(
                  borderRadius: const BorderRadius.all(Radius.circular(12)),
                  child: SizedBox(width: 46, height: 46, child: ProductPic(product: it)),
                ),
              ),
            if (items.length > 4)
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppPal.tintPurple, borderRadius: const BorderRadius.all(Radius.circular(13))),
                child: Text('+${items.length - 4}',
                    style: const TextStyle(color: _purple, fontWeight: FontWeight.w800)),
              ),
            const Spacer(),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(rupee(o['total']),
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppColors.primaryPink)),
              Text('${items.fold<int>(0, (s, e) => s + ((e['qty'] as num?)?.toInt() ?? 0))} items',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textGrey)),
            ]),
          ]),
        ]),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// ORDER DETAIL (timeline + items + address + cancel)
// ─────────────────────────────────────────────────────────────────────────
class OrderDetailScreen extends StatefulWidget {
  final Map<String, dynamic> order;
  const OrderDetailScreen({super.key, required this.order});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  late Map<String, dynamic> _o = widget.order;
  bool _cancelling = false;

  static const _flow = ['placed', 'confirmed', 'shipped', 'delivered'];

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final res = await ShopService.order(_o['id'].toString());
    if (mounted && res['success'] == true && res['order'] is Map) {
      setState(() => _o = Map<String, dynamic>.from(res['order']));
    }
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20))),
        title: const Text('Cancel this order?', style: TextStyle(fontWeight: FontWeight.w800)),
        content: const Text('The items will go back to stock. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep order')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel order', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _cancelling = true);
    final res = await ShopService.cancelOrder(_o['id'].toString());
    if (!mounted) return;
    setState(() => _cancelling = false);
    if (res['success'] == true && res['order'] is Map) {
      setState(() => _o = Map<String, dynamic>.from(res['order']));
      AppUi.snack(context, 'Order cancelled');
    } else {
      AppUi.snack(context, (res['message'] ?? 'Could not cancel').toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = _o;
    final status = (o['status'] ?? 'placed').toString();
    final st = _statusOf(status);
    final items = ShopService.asList(o['items']);
    final addr = o['address'] is Map ? Map<String, dynamic>.from(o['address']) : <String, dynamic>{};
    final canCancel = status == 'placed' || status == 'confirmed';

    return Scaffold(
      backgroundColor: kTeamPageBg,
      body: Column(
        children: [
          GradientHeader(title: 'Order #${o['orderNo']}', subtitle: _fmtDate(o['createdAt'])),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primaryPink,
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
                children: [
                  _box(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Text('Order status',
                            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppPal.text)),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: st.bg, borderRadius: const BorderRadius.all(Radius.circular(8))),
                          child: Text(st.label, style: TextStyle(color: st.fg, fontSize: 11.5, fontWeight: FontWeight.w800)),
                        ),
                      ]),
                      const SizedBox(height: 14),
                      if (status == 'cancelled') _cancelledTimeline(o) else _timeline(o, status),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  _box(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Items',
                          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppPal.text)),
                      const SizedBox(height: 12),
                      for (final it in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(children: [
                            ClipRRect(
                              borderRadius: const BorderRadius.all(Radius.circular(12)),
                              child: SizedBox(width: 54, height: 54, child: ProductPic(product: it)),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('${it['name']}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                                Text('${rupee(it['price'])}  x  ${it['qty']}',
                                    style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
                              ]),
                            ),
                            Text(rupee((it['price'] as num? ?? 0) * (it['qty'] as num? ?? 0)),
                                style: const TextStyle(fontWeight: FontWeight.w800)),
                          ]),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  _box(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Delivery address',
                          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppPal.text)),
                      const SizedBox(height: 8),
                      Text('${addr['name'] ?? ''}  ·  ${addr['phone'] ?? ''}',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 3),
                      Text(
                        [
                          addr['line1'],
                          addr['line2'],
                          '${addr['city'] ?? ''}, ${addr['state'] ?? ''} - ${addr['pincode'] ?? ''}',
                        ].where((e) => (e ?? '').toString().trim().isNotEmpty).join('\n'),
                        style: TextStyle(color: AppPal.muted, height: 1.45),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  _box(
                    child: Column(children: [
                      _row('Payment', _payLabel(o)),
                      const SizedBox(height: 6),
                      _row('Subtotal', rupee(o['subtotal'])),
                      const SizedBox(height: 6),
                      _row('Delivery', ((o['shipping'] as num?) ?? 0) == 0 ? 'FREE' : rupee(o['shipping'])),
                      if (((o['discount'] as num?) ?? 0) > 0) ...[
                        const SizedBox(height: 6),
                        _row('Points discount', '- ${rupee(o['discount'])}'),
                      ],
                      const Divider(height: 22),
                      _row('Total', rupee(o['total']), bold: true),
                    ]),
                  ),
                  if (canCancel) ...[
                    const SizedBox(height: 16),
                    GestureDetector(
                      onTap: _cancelling ? null : _cancel,
                      child: Container(
                        height: 50,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppPal.card,
                          borderRadius: const BorderRadius.all(Radius.circular(14)),
                          border: Border.all(color: Colors.redAccent, width: 1.4),
                        ),
                        child: _cancelling
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(color: Colors.redAccent, strokeWidth: 2.4))
                            : const Text('Cancel order',
                                style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w800, fontSize: 15)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _box({required Widget child}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.all(Radius.circular(16))),
        child: child,
      );

  Widget _row(String l, String r, {bool bold = false}) => Row(children: [
        Text(l,
            style: TextStyle(
                fontSize: bold ? 15 : 13.5,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                color: bold ? AppPal.text : AppPal.muted)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(r,
              textAlign: TextAlign.right,
              style: TextStyle(
                  fontSize: bold ? 18 : 13.5, fontWeight: bold ? FontWeight.w900 : FontWeight.w700)),
        ),
      ]);

  DateTime? _timeOf(Map<String, dynamic> o, String status) {
    final tl = ShopService.asList(o['timeline']);
    for (final e in tl) {
      if (e['status'] == status) return DateTime.tryParse('${e['at']}')?.toLocal();
    }
    return null;
  }

  Widget _timeline(Map<String, dynamic> o, String status) {
    final cur = _flow.indexOf(status);
    const labels = {
      'placed': ['Order placed', 'We have received your order'],
      'confirmed': ['Confirmed', 'Your order is being packed'],
      'shipped': ['Shipped', 'On the way to you'],
      'delivered': ['Delivered', 'Enjoy your kite gear!'],
    };
    return Column(children: [
      for (var i = 0; i < _flow.length; i++)
        _step(
          title: labels[_flow[i]]![0],
          sub: labels[_flow[i]]![1],
          time: _timeOf(o, _flow[i]),
          done: i <= cur,
          last: i == _flow.length - 1,
          active: i == cur,
        ),
    ]);
  }

  Widget _cancelledTimeline(Map<String, dynamic> o) => Column(children: [
        _step(title: 'Order placed', sub: '', time: _timeOf(o, 'placed'), done: true, last: false, active: false),
        _step(
            title: 'Cancelled',
            sub: 'This order was cancelled',
            time: _timeOf(o, 'cancelled'),
            done: true,
            last: true,
            active: true,
            color: Colors.redAccent),
      ]);

  Widget _step({
    required String title,
    required String sub,
    required DateTime? time,
    required bool done,
    required bool last,
    required bool active,
    Color color = const Color(0xFF16A34A),
  }) {
    final c = done ? color : AppPal.line;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 28,
          child: Column(children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(color: c, shape: BoxShape.circle),
              child: Icon(done ? Icons.check_rounded : null, size: 13, color: Colors.white),
            ),
            if (!last) Expanded(child: Container(width: 2, color: c)),
          ]),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: TextStyle(
                      fontWeight: active ? FontWeight.w900 : FontWeight.w700,
                      fontSize: 13.5,
                      color: done ? AppPal.text : AppColors.textGrey)),
              if (sub.isNotEmpty && done) Text(sub, style: const TextStyle(fontSize: 11.5, color: AppColors.textGrey)),
              if (time != null) Text(_fmtDate(time.toIso8601String()), style: const TextStyle(fontSize: 11, color: AppColors.textGrey)),
            ]),
          ),
        ),
      ]),
    );
  }
}
