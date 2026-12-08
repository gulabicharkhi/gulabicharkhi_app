// ============================================================
// lib/screens/shop_screen.dart — UPDATED
// Now has two tabs:
//   • "Products"  — platform products (original)
//   • "Shops"     — vendor shops listing + tap to open shop page
// ============================================================

import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../services/shop_service.dart';
import '../services/vendor_service.dart';
import '../services/sample_data.dart';
import '../widgets/team_widgets.dart';
import '../widgets/shop_widgets.dart';
import 'cart_screen.dart';
import 'orders_screen.dart';
import 'product_detail_screen.dart';
import 'vendor_shop_screen.dart';

/// Shop tab: two sub-tabs — Products (platform) + Shops (vendors)
class ShopScreen extends StatefulWidget {
  final double bottomPadding;
  const ShopScreen({super.key, this.bottomPadding = 24});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

// ── Coming Soon overlay widget ────────────────────────────────────────────────
class _ComingSoonOverlay extends StatelessWidget {
  final String title;
  final String subtitle;
  const _ComingSoonOverlay({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.55),
        child: Center(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 32),
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
            decoration: BoxDecoration(
              color: AppPal.card,
              borderRadius: const BorderRadius.all(Radius.circular(16)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 30,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFFDD7BDF), Color(0xFFB3BFFF)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.all(Radius.circular(14)),
                  ),
                  child: const Icon(Icons.rocket_launch_rounded,
                      color: Colors.white, size: 36),
                ),
                const SizedBox(height: 20),
                Text('Coming Soon',
                    style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: AppPal.text)),
                const SizedBox(height: 10),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF333333)),
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 13.5,
                      color: Color(0xFF888888),
                      height: 1.4),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppPal.tint,
                    borderRadius: const BorderRadius.all(Radius.circular(12)),
                  ),
                  child: const Text(
                    '🪁  Stay tuned!',
                    style: TextStyle(
                        color: Color(0xFFDD7BDF),
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShopScreenState extends State<ShopScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kTeamPageBg,
      body: Stack(
        children: [
          Column(
            children: [
              GradientHeader(
                title: 'Kite Shop',
                subtitle: 'Gear up for the season',
                showBack: false,
                actions: [
                  GestureDetector(
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const MyOrdersScreen())),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: const BorderRadius.all(Radius.circular(11)),
                      ),
                      child: const Icon(Icons.inventory_2_outlined,
                          color: Colors.white, size: 21),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const CartIconButton(),
                ],
              ),
              // Sub-tab bar
              Container(
                color: AppPal.card,
                child: TabBar(
                  controller: _tabCtrl,
                  labelColor: AppColors.primaryPink,
                  unselectedLabelColor: AppPal.muted,
                  indicatorColor: AppColors.primaryPink,
                  indicatorWeight: 2.5,
                  labelStyle: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700),
                  tabs: const [
                    Tab(text: 'Products'),
                    Tab(text: 'Shops'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabCtrl,
                  children: [
                    _ProductsTab(bottomPadding: widget.bottomPadding),
                    _ShopsTab(bottomPadding: widget.bottomPadding),
                  ],
                ),
              ),
            ],
          ),
          // ── Coming Soon overlay ──────────────────────────────────
          const _ComingSoonOverlay(
            title: 'Kite Shop',
            subtitle:
                'Our marketplace is under construction.\nAmazing kites, manjha & gear will be available here soon.',
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// Products tab (platform products — unchanged behaviour)
// ════════════════════════════════════════════════════════════
class _ProductsTab extends StatefulWidget {
  final double bottomPadding;
  const _ProductsTab({this.bottomPadding = 24});

  @override
  State<_ProductsTab> createState() => _ProductsTabState();
}

class _ProductsTabState extends State<_ProductsTab>
    with AutomaticKeepAliveClientMixin {
  static const _cats = [
    ['all', 'All'],
    ['manjha', 'Manjha'],
    ['kites', 'Kites'],
    ['kits', 'Kits'],
    ['accessories', 'Accessories'],
  ];

  String _cat = 'all';
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _products = [];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    final cat = _cat;
    final res = await ShopService.products(category: cat, limit: 60);
    if (!mounted || cat != _cat) return;
    setState(() {
      _loading = false;
      if (res['success'] == true) {
        _products = ShopService.asList(res['products']);
        _error = null;
      } else {
        _error = (res['message'] ?? 'Could not load products').toString();
      }
      if (_products.isEmpty) {
        _products = SampleData.products(category: cat);
        _error = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      children: [
        SizedBox(
          height: 54,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            scrollDirection: Axis.horizontal,
            itemCount: _cats.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final sel = _cat == _cats[i][0];
              return GestureDetector(
                onTap: () {
                  if (sel) return;
                  setState(() => _cat = _cats[i][0]);
                  _load();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: sel
                        ? const LinearGradient(
                            colors: [Color(0xFFDD7BDF), Color(0xFFB3BFFF)])
                        : null,
                    color: sel ? null : AppPal.card,
                    borderRadius: const BorderRadius.all(Radius.circular(16)),
                  ),
                  child: Text(
                    _cats[i][1],
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: sel ? const Color(0xFF3B1F4F) : AppPal.muted,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.primaryPink,
            onRefresh: () => _load(silent: true),
            child: _body(),
          ),
        ),
      ],
    );
  }

  Widget _body() {
    if (_loading) {
      return ListView(children: const [
        SizedBox(height: 160),
        Center(
            child: CircularProgressIndicator(color: AppColors.primaryPink)),
      ]);
    }
    if (_error != null && _products.isEmpty) {
      return ListView(padding: const EdgeInsets.all(30), children: [
        const SizedBox(height: 80),
        Icon(Icons.wifi_off_rounded,
            size: 44, color: AppColors.primaryPink.withValues(alpha: 0.5)),
        const SizedBox(height: 10),
        Text(_error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textGrey)),
        TextButton(
            onPressed: _load,
            child: const Text('Retry',
                style: TextStyle(color: AppColors.primaryPink))),
      ]);
    }
    if (_products.isEmpty) {
      return ListView(children: const [
        SizedBox(height: 120),
        Center(
            child: Text('No products in this category yet',
                style: TextStyle(color: AppColors.textGrey))),
      ]);
    }
    return GridView.builder(
      padding: EdgeInsets.fromLTRB(16, 8, 16, widget.bottomPadding),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        mainAxisExtent: kProductCardHeight,
      ),
      itemCount: _products.length,
      itemBuilder: (_, i) => ProductCard(
        product: _products[i],
        onTap: () => openProductPage(context, _products[i]),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// Shops tab — vendor shops listing
// ════════════════════════════════════════════════════════════
class _ShopsTab extends StatefulWidget {
  final double bottomPadding;
  const _ShopsTab({this.bottomPadding = 24});

  @override
  State<_ShopsTab> createState() => _ShopsTabState();
}

class _ShopsTabState extends State<_ShopsTab>
    with AutomaticKeepAliveClientMixin {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _shops = [];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    final res = await VendorService.shops(limit: 50);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res['success'] == true) {
        _shops = VendorService.asList(res['shops']);
        _error = null;
      } else {
        _error = (res['message'] ?? 'Could not load shops').toString();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RefreshIndicator(
      color: AppColors.primaryPink,
      onRefresh: () => _load(silent: true),
      child: _body(),
    );
  }

  Widget _body() {
    if (_loading) {
      return ListView(children: const [
        SizedBox(height: 160),
        Center(
            child: CircularProgressIndicator(color: AppColors.primaryPink)),
      ]);
    }
    if (_error != null && _shops.isEmpty) {
      return ListView(padding: const EdgeInsets.all(30), children: [
        const SizedBox(height: 80),
        Icon(Icons.store_mall_directory_outlined,
            size: 44, color: AppColors.primaryPink.withValues(alpha: 0.5)),
        const SizedBox(height: 10),
        Text(_error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textGrey)),
        TextButton(
            onPressed: _load,
            child: const Text('Retry',
                style: TextStyle(color: AppColors.primaryPink))),
      ]);
    }
    if (_shops.isEmpty) {
      return ListView(
          padding: const EdgeInsets.all(30),
          children: [
            const SizedBox(height: 100),
            const Icon(Icons.storefront_outlined,
                size: 56, color: Color(0xFFFFBBE1)),
            const SizedBox(height: 14),
            Text('No shops yet',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppPal.text)),
            const SizedBox(height: 6),
            const Text('Vendor shops will appear here once approved.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textGrey, fontSize: 13)),
          ]);
    }
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16, 12, 16, widget.bottomPadding),
      itemCount: _shops.length,
      itemBuilder: (_, i) => _ShopCard(
        shop: _shops[i],
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) =>
                  VendorShopScreen(shopId: _shops[i]['id'].toString())),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// Shop list card widget
// ════════════════════════════════════════════════════════════
class _ShopCard extends StatelessWidget {
  final Map<String, dynamic> shop;
  final VoidCallback onTap;
  const _ShopCard({required this.shop, required this.onTap});

  Color _c(int i) {
    final colors = shop['colors'];
    if (colors is List && colors.length > i) {
      try {
        return Color(int.parse(
            colors[i].toString().replaceFirst('#', '0xFF')));
      } catch (_) {}
    }
    return i == 0 ? const Color(0xFFDD7BDF) : const Color(0xFFB3BFFF);
  }

  @override
  Widget build(BuildContext context) {
    final name = shop['name']?.toString() ?? '';
    final tagline = shop['tagline']?.toString() ?? '';
    final city = shop['city']?.toString() ?? '';
    final rating = (shop['rating'] as num?)?.toDouble() ?? 0.0;
    final productCount =
        int.tryParse(shop['productCount']?.toString() ?? '') ?? 0;
    final previews = VendorService.asList(shop['previewProducts']);
    final logo = shop['logo']?.toString() ?? '';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: AppPal.card,
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          boxShadow: [
            BoxShadow(
              color: _c(0).withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
            )
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Banner / gradient header
            Container(
              height: 90,
              decoration: BoxDecoration(
                gradient:
                    LinearGradient(colors: [_c(0), _c(1)]),
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(18)),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (shop['banner']?.toString().isNotEmpty == true)
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(18)),
                      child: Image.network(
                        shop['banner'].toString(),
                        width: double.infinity,
                        height: 90,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox(),
                      ),
                    ),
                  // Logo circle
                  Positioned(
                    bottom: -20,
                    left: 16,
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppPal.card,
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: Colors.white, width: 2),
                        boxShadow: [
                          BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 8)
                        ],
                      ),
                      child: logo.isNotEmpty
                          ? ClipOval(
                              child: Image.network(logo,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      _logoFallback(name)))
                          : _logoFallback(name),
                    ),
                  ),
                  // Rating badge
                  if (rating > 0)
                    Positioned(
                      top: 10,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: const BorderRadius.all(Radius.circular(8)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.star_rounded,
                                color: Color(0xFFFFB800), size: 14),
                            const SizedBox(width: 3),
                            Text(rating.toStringAsFixed(1),
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppPal.text)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Info
            Padding(
              padding:
                  const EdgeInsets.fromLTRB(16, 26, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(name,
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppPal.text)),
                      ),
                      Icon(Icons.arrow_forward_ios_rounded,
                          size: 14,
                          color: AppPal.muted
                              .withValues(alpha: 0.7)),
                    ],
                  ),
                  if (tagline.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(tagline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textGrey)),
                  ],
                  const SizedBox(height: 8),
                  Row(children: [
                    if (city.isNotEmpty) ...[
                      Icon(Icons.location_on_outlined,
                          size: 13,
                          color: AppColors.primaryPink
                              .withValues(alpha: 0.7)),
                      const SizedBox(width: 3),
                      Text(city,
                          style: TextStyle(
                              fontSize: 12,
                              color: AppPal.muted)),
                      const SizedBox(width: 10),
                    ],
                    Icon(Icons.inventory_2_outlined,
                        size: 13,
                        color: AppColors.primaryPink
                            .withValues(alpha: 0.7)),
                    const SizedBox(width: 3),
                    Text('$productCount products',
                        style: TextStyle(
                            fontSize: 12,
                            color: AppPal.muted)),
                  ]),
                  // Preview products row
                  if (previews.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 56,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: previews.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final p = previews[i];
                          final img = p['image']?.toString() ?? '';
                          final pc = (p['colors'] is List)
                              ? (p['colors'] as List)
                              : [];
                          Color pc0 = const Color(0xFFDD7BDF);
                          if (pc.isNotEmpty) {
                            try {
                              pc0 = Color(int.parse(pc[0]
                                  .toString()
                                  .replaceFirst('#', '0xFF')));
                            } catch (_) {}
                          }
                          return Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                  colors: [
                                    pc0.withValues(alpha: 0.15),
                                    pc0.withValues(alpha: 0.08)
                                  ]),
                              borderRadius: const BorderRadius.all(Radius.circular(16)),
                            ),
                            child: img.isNotEmpty
                                ? ClipRRect(
                                    borderRadius:
                                        const BorderRadius.all(Radius.circular(16)),
                                    child: Image.network(img,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            _productFallback(p['name']
                                                    ?.toString() ??
                                                '')))
                                : _productFallback(
                                    p['name']?.toString() ?? ''),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _logoFallback(String name) => Center(
        child: Text(
          name.isEmpty ? '🏪' : name[0].toUpperCase(),
          style: const TextStyle(
              fontSize: 20, fontWeight: FontWeight.w900),
        ),
      );

  Widget _productFallback(String name) => Center(
        child: Text(name.isEmpty ? '📦' : name[0].toUpperCase(),
            style: const TextStyle(
                fontSize: 18, fontWeight: FontWeight.w700)),
      );
}
