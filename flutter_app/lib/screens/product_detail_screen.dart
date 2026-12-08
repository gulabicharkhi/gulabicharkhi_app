import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../services/shop_service.dart';
import '../widgets/team_widgets.dart';
import '../widgets/shop_widgets.dart';
import 'cart_screen.dart';
import 'checkout_screen.dart';

const _pink = Color(0xFFDD7BDF);
const _purple = Color(0xFFB3BFFF);

void openProductPage(BuildContext context, Map<String, dynamic> product) {
  Navigator.push(context, MaterialPageRoute(builder: (_) => ProductDetailScreen(product: product)));
}

/// Full product page: photo, price, description, quantity, "Add to cart" and "Buy now".
class ProductDetailScreen extends StatefulWidget {
  final Map<String, dynamic> product;
  const ProductDetailScreen({super.key, required this.product});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late Map<String, dynamic> _p = widget.product;
  int _qty = 1;
  List<Map<String, dynamic>> _related = [];

  String get _id => _p['id'].toString();
  bool get _isSample => _id.startsWith('sample-');
  int? get _stock => (_p['stock'] as num?)?.toInt();
  bool get _soldOut => _stock != null && _stock! <= 0;
  int get _maxQty {
    final s = _stock;
    if (s == null) return 20;
    return s.clamp(1, 20).toInt();
  }

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  /// Fetch the latest price / stock, then similar products
  Future<void> _refresh() async {
    if (!_isSample) {
      final res = await ShopService.product(_id);
      if (mounted && res['success'] == true && res['product'] is Map) {
        setState(() => _p = Map<String, dynamic>.from(res['product']));
      }
    }
    final cat = (_p['category'] ?? '').toString();
    if (cat.isEmpty) return;
    final r = await ShopService.products(category: cat, limit: 8);
    if (!mounted || r['success'] != true) return;
    setState(() {
      _related = ShopService.asList(r['products']).where((e) => e['id'].toString() != _id).toList();
    });
  }

  void _addToCart() {
    Cart.add(_p, qty: _qty);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
        backgroundColor: AppPal.text,
        content: Text('${_p['name']} added to cart'),
        action: SnackBarAction(label: 'VIEW CART', textColor: const Color(0xFFDD7BDF), onPressed: () => openCart(context)),
      ));
  }

  void _buyNow() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(lines: [
          {'product': _p, 'qty': _qty}
        ], fromCart: false),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final off = discountPct(p);
    final rating = (p['rating'] as num?)?.toDouble() ?? 0;
    final price = (p['price'] as num?) ?? 0;
    final mrp = (p['mrp'] as num?) ?? 0;
    final tag = (p['tag'] ?? '').toString();
    final desc = (p['description'] ?? '').toString();
    final topPad = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: kTeamPageBg,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    SizedBox(
                      height: 330,
                      child: Stack(fit: StackFit.expand, children: [
                        Hero(tag: 'product-$_id', child: ProductPic(product: p)),
                        if (off > 0)
                          Positioned(
                            left: 16,
                            bottom: 40,
                            child: _badge('$off% OFF', const Color(0xFF16A34A)),
                          ),
                        if (tag.isNotEmpty)
                          Positioned(right: 16, bottom: 40, child: _badge(tag, Colors.black.withValues(alpha: 0.55))),
                      ]),
                    ),
                    Transform.translate(
                      offset: const Offset(0, -26),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
                        decoration: BoxDecoration(
                          color: kTeamPageBg,
                          borderRadius: const BorderRadius.all(Radius.circular(16)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text((p['category'] ?? '').toString().toUpperCase(),
                                style: const TextStyle(
                                    fontSize: 11, letterSpacing: 1, fontWeight: FontWeight.w800, color: _purple)),
                            const SizedBox(height: 4),
                            Text((p['name'] ?? '').toString(),
                                style: TextStyle(
                                    fontSize: 23, height: 1.2, fontWeight: FontWeight.w800, color: AppPal.text)),
                            const SizedBox(height: 10),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(rupee(price),
                                    style: const TextStyle(
                                        fontSize: 27, fontWeight: FontWeight.w900, color: AppColors.primaryPink)),
                                const SizedBox(width: 10),
                                if (mrp > price)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Text(rupee(mrp),
                                        style: const TextStyle(
                                            fontSize: 14,
                                            color: AppColors.textGrey,
                                            decoration: TextDecoration.lineThrough)),
                                  ),
                                const Spacer(),
                                if (rating > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                        color: AppPal.card, borderRadius: const BorderRadius.all(Radius.circular(8))),
                                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                                      const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 18),
                                      const SizedBox(width: 3),
                                      Text(rating.toStringAsFixed(1),
                                          style: const TextStyle(fontWeight: FontWeight.w800)),
                                      Text(' (${p['reviews'] ?? 0})',
                                          style: const TextStyle(color: AppColors.textGrey, fontSize: 12)),
                                    ]),
                                  ),
                              ],
                            ),
                            if (mrp > price)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text('You save ${rupee(mrp - price)}',
                                    style: TextStyle(
                                        color: AppPal.green, fontSize: 12.5, fontWeight: FontWeight.w700)),
                              ),
                            const SizedBox(height: 14),
                            _stockLine(),
                            const SizedBox(height: 14),
                            _qtyRow(),
                            const SizedBox(height: 16),
                            _perks(price),
                            const SizedBox(height: 16),
                            Text('About this product',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppPal.text)),
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration:
                                  BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.all(Radius.circular(16))),
                              child: Text(
                                desc.isEmpty ? 'No description yet.' : desc,
                                style: TextStyle(fontSize: 13.5, height: 1.55, color: AppPal.muted),
                              ),
                            ),
                            if (_related.isNotEmpty) ...[
                              const SizedBox(height: 22),
                              Text('You may also like',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppPal.text)),
                              const SizedBox(height: 10),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (_related.isNotEmpty)
                      Transform.translate(
                        offset: const Offset(0, -26),
                        child: SizedBox(
                          height: kProductCardHeight + 8,
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                            scrollDirection: Axis.horizontal,
                            itemCount: _related.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 12),
                            itemBuilder: (_, i) => ProductCard(
                              product: _related[i],
                              width: 164,
                              onTap: () => Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(builder: (_) => ProductDetailScreen(product: _related[i])),
                              ),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                  ],
                ),
                // floating back + cart buttons
                Positioned(
                  top: topPad + 8,
                  left: 14,
                  right: 14,
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.maybePop(context),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), shape: BoxShape.circle),
                          child: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                        ),
                      ),
                      const Spacer(),
                      const _DarkCartButton(),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _bottomBar(),
        ],
      ),
    );
  }

  Widget _badge(String t, Color bg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: bg, borderRadius: const BorderRadius.all(Radius.circular(8))),
        child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
      );

  Widget _stockLine() {
    final s = _stock;
    if (s == null) return const SizedBox.shrink();
    if (s <= 0) {
      return const _StatusLine(Icons.cancel_rounded, 'Out of stock', Color(0xFFDC2626));
    }
    if (s <= 10) {
      return _StatusLine(Icons.local_fire_department_rounded, 'Hurry! Only $s left in stock', const Color(0xFFD97706));
    }
    return const _StatusLine(Icons.check_circle_rounded, 'In stock', Color(0xFF16A34A));
  }

  Widget _qtyRow() {
    return Row(children: [
      Text('Quantity', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppPal.text)),
      const Spacer(),
      Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.all(Radius.circular(12))),
        child: Row(children: [
          _qBtn(Icons.remove_rounded, _qty > 1 ? () => setState(() => _qty--) : null),
          SizedBox(
            width: 38,
            child: Text('$_qty', textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ),
          _qBtn(Icons.add_rounded, _qty < _maxQty ? () => setState(() => _qty++) : null),
        ]),
      ),
    ]);
  }

  Widget _qBtn(IconData i, VoidCallback? onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
              color: onTap == null ? AppPal.line : AppPal.tint,
              borderRadius: const BorderRadius.all(Radius.circular(10))),
          child: Icon(i, size: 18, color: onTap == null ? AppColors.textGrey : AppColors.primaryPink),
        ),
      );

  Widget _perks(num price) {
    Widget perk(IconData i, String t) => Expanded(
          child: Column(children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: AppPal.tintPurple, shape: BoxShape.circle),
              child: Icon(i, size: 20, color: const Color(0xFFB3BFFF)),
            ),
            const SizedBox(height: 6),
            Text(t,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, height: 1.25, fontWeight: FontWeight.w600, color: AppPal.muted)),
          ]),
        );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
      decoration: BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.all(Radius.circular(16))),
      child: Row(children: [
        perk(Icons.local_shipping_outlined, 'Free delivery\non ${rupee(ShopConfig.freeShippingAbove)}+'),
        perk(Icons.payments_outlined, 'Cash on\ndelivery'),
        perk(Icons.verified_user_outlined, 'Secure\ncheckout'),
      ]),
    );
  }

  Widget _bottomBar() {
    final disabled = _soldOut;
    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: AppPal.card,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 14, offset: const Offset(0, -4))],
      ),
      child: Row(children: [
        Expanded(
          child: GestureDetector(
            onTap: disabled ? null : _addToCart,
            child: Container(
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppPal.card,
                borderRadius: const BorderRadius.all(Radius.circular(14)),
                border: Border.all(color: disabled ? const Color(0xFFDDDDDD) : _pink, width: 1.6),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.add_shopping_cart_rounded, size: 19, color: disabled ? AppColors.textGrey : _pink),
                const SizedBox(width: 6),
                Text('Add to cart',
                    style: TextStyle(
                        fontSize: 14.5, fontWeight: FontWeight.w800, color: disabled ? AppColors.textGrey : _pink)),
              ]),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: GestureDetector(
            onTap: disabled ? null : _buyNow,
            child: Container(
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: disabled ? null : const LinearGradient(colors: [_pink, _purple]),
                color: disabled ? AppPal.line : null,
                borderRadius: const BorderRadius.all(Radius.circular(14)),
                boxShadow: disabled
                    ? null
                    : [BoxShadow(color: _pink.withValues(alpha: 0.32), blurRadius: 12, offset: const Offset(0, 5))],
              ),
              child: Text(disabled ? 'Out of stock' : 'Buy now',
                  style: TextStyle(
                      fontSize: 15.5, fontWeight: FontWeight.w800, color: disabled ? AppColors.textGrey : Colors.white)),
            ),
          ),
        ),
      ]),
    );
  }
}

class _StatusLine extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _StatusLine(this.icon, this.text, this.color);

  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 6),
        Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color)),
      ]);
}

/// Cart button on top of the product photo (dark glass style)
class _DarkCartButton extends StatelessWidget {
  const _DarkCartButton();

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
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), shape: BoxShape.circle),
              child: const Icon(Icons.shopping_bag_outlined, color: Colors.white, size: 21),
            ),
            if (Cart.count > 0)
              Positioned(
                right: -3,
                top: -3,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: const BoxDecoration(color: Color(0xFFEF4444), borderRadius: BorderRadius.all(Radius.circular(10))),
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
