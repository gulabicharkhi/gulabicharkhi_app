import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../services/shop_service.dart';
import '../widgets/team_widgets.dart';
import '../widgets/shop_widgets.dart';
import 'product_detail_screen.dart';
import 'checkout_screen.dart';

const _pink = Color(0xFFDD7BDF);
const _purple = Color(0xFFB3BFFF);

void openCart(BuildContext context) {
  Navigator.push(context, MaterialPageRoute(builder: (_) => const CartScreen()));
}

/// Shopping-bag icon with the item count badge (used in headers)
class CartIconButton extends StatelessWidget {
  const CartIconButton({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: Cart.items,
      builder: (_, __, ___) => GestureDetector(
        onTap: () => openCart(context),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.22),
                borderRadius: const BorderRadius.all(Radius.circular(11)),
              ),
              child: const Icon(Icons.shopping_bag_outlined, color: Colors.white, size: 22),
            ),
            if (Cart.count > 0)
              Positioned(
                right: -4,
                top: -4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration:
                      const BoxDecoration(color: Color(0xFFEF4444), borderRadius: BorderRadius.all(Radius.circular(10))),
                  child: Text('${Cart.count}',
                      style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w900)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kTeamPageBg,
      body: Column(
        children: [
          const GradientHeader(title: 'My Cart', subtitle: 'Review your items'),
          Expanded(
            child: ValueListenableBuilder<Map<String, Map<String, dynamic>>>(
              valueListenable: Cart.items,
              builder: (ctx, items, _) {
                final list = items.values.toList();
                if (list.isEmpty) return _empty(ctx);
                final subtotal = Cart.total;
                final ship = ShopConfig.shippingFor(subtotal);
                final total = subtotal + ship;
                final toFree = ShopConfig.freeShippingAbove - subtotal;
                return Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                        children: [
                          _freeShipBar(subtotal, toFree),
                          const SizedBox(height: 12),
                          for (final line in list) ...[
                            _line(ctx, Map<String, dynamic>.from(line['product']), line['qty'] as int),
                            const SizedBox(height: 10),
                          ],
                          const SizedBox(height: 4),
                          _summary(subtotal, ship, total),
                        ],
                      ),
                    ),
                    _checkoutBar(ctx, total),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(color: AppPal.tintPurple, shape: BoxShape.circle),
                child: const Icon(Icons.shopping_bag_outlined, size: 44, color: Color(0xFFB3BFFF)),
              ),
              const SizedBox(height: 18),
              Text('Your cart is empty',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: AppPal.text)),
              const SizedBox(height: 6),
              const Text('Add some manjha, kites or kits and they will show up here.',
                  textAlign: TextAlign.center, style: TextStyle(color: AppColors.textGrey, height: 1.4)),
              const SizedBox(height: 22),
              GestureDetector(
                onTap: () => Navigator.maybePop(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(colors: [_pink, _purple]),
                    borderRadius: BorderRadius.all(Radius.circular(20)),
                  ),
                  child: const Text('Continue shopping',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _freeShipBar(num subtotal, num toFree) {
    final done = toFree <= 0;
    final progress = (subtotal / ShopConfig.freeShippingAbove).clamp(0.0, 1.0).toDouble();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.all(Radius.circular(16))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(done ? Icons.check_circle_rounded : Icons.local_shipping_outlined,
                size: 18, color: done ? const Color(0xFF16A34A) : _purple),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                done
                    ? 'Yay! You get FREE delivery on this order'
                    : 'Add ${rupee(toFree)} more for FREE delivery',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppPal.text),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(6)),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: AppPal.tintPurple,
              valueColor: AlwaysStoppedAnimation(done ? const Color(0xFF16A34A) : _pink),
            ),
          ),
        ],
      ),
    );
  }

  Widget _line(BuildContext context, Map<String, dynamic> prod, int qty) {
    final id = prod['id'].toString();
    final stock = (prod['stock'] as num?)?.toInt();
    final atMax = qty >= 20 || (stock != null && qty >= stock);
    return Dismissible(
      key: ValueKey('cart-$id'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => Cart.remove(id),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 22),
        decoration: const BoxDecoration(color: Color(0xFFEF4444), borderRadius: BorderRadius.all(Radius.circular(16))),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      child: GestureDetector(
        onTap: () => openProductPage(context, prod),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.all(Radius.circular(12))),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.all(Radius.circular(12)),
                child: SizedBox(width: 72, height: 72, child: ProductPic(product: prod)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${prod['name']}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppPal.text)),
                    const SizedBox(height: 4),
                    Row(children: [
                      Text(rupee(prod['price']),
                          style: const TextStyle(color: AppColors.primaryPink, fontWeight: FontWeight.w900)),
                      if (qty > 1) ...[
                        const SizedBox(width: 6),
                        Text('= ${rupee((prod['price'] as num? ?? 0) * qty)}',
                            style: const TextStyle(fontSize: 11.5, color: AppColors.textGrey)),
                      ],
                    ]),
                  ],
                ),
              ),
              Column(
                children: [
                  Row(children: [
                    _qtyBtn(Icons.remove_rounded, () => Cart.setQty(id, qty - 1)),
                    SizedBox(
                      width: 30,
                      child: Text('$qty',
                          textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    _qtyBtn(Icons.add_rounded, atMax ? null : () => Cart.setQty(id, qty + 1)),
                  ]),
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: () => Cart.remove(id),
                    child: const Text('Remove',
                        style: TextStyle(fontSize: 11, color: AppColors.textGrey, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _qtyBtn(IconData i, VoidCallback? onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
              color: onTap == null ? AppPal.line : AppPal.tint,
              borderRadius: const BorderRadius.all(Radius.circular(8))),
          child: Icon(i, size: 16, color: onTap == null ? AppColors.textGrey : AppColors.primaryPink),
        ),
      );

  Widget _summary(num subtotal, num ship, num total) {
    Widget row(String l, String r, {bool bold = false, Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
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
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.all(Radius.circular(16))),
      child: Column(children: [
        row('Subtotal (${Cart.count} items)', rupee(subtotal)),
        row('Delivery', ship == 0 ? 'FREE' : rupee(ship), color: ship == 0 ? const Color(0xFF16A34A) : null),
        const Divider(height: 20),
        row('Total', rupee(total), bold: true),
      ]),
    );
  }

  Widget _checkoutBar(BuildContext context, num total) {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: AppPal.card,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 14, offset: const Offset(0, -4))],
      ),
      child: Row(children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Total', style: TextStyle(fontSize: 11.5, color: AppColors.textGrey)),
            Text(rupee(total),
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppPal.text)),
          ],
        ),
        const SizedBox(width: 18),
        Expanded(
          child: GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => CheckoutScreen(lines: Cart.lines, fromCart: true)),
            ),
            child: Container(
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [_pink, _purple]),
                borderRadius: const BorderRadius.all(Radius.circular(14)),
                boxShadow: [BoxShadow(color: _pink.withValues(alpha: 0.32), blurRadius: 12, offset: const Offset(0, 5))],
              ),
              child: const Text('Proceed to checkout',
                  style: TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w800)),
            ),
          ),
        ),
      ]),
    );
  }
}
