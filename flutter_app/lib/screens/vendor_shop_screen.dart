// ============================================================
// lib/screens/vendor_shop_screen.dart
// Individual vendor shop page — banner, info, product grid
// ============================================================

import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../services/vendor_service.dart';
import '../widgets/team_widgets.dart';
import '../widgets/shop_widgets.dart';
import 'cart_screen.dart';
import 'product_detail_screen.dart';

class VendorShopScreen extends StatefulWidget {
  final String shopId;
  const VendorShopScreen({super.key, required this.shopId});

  @override
  State<VendorShopScreen> createState() => _VendorShopScreenState();
}

class _VendorShopScreenState extends State<VendorShopScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _shop;
  List<Map<String, dynamic>> _products = [];
  String _cat = 'all';

  static const _cats = [
    ['all', 'All'],
    ['manjha', 'Manjha'],
    ['kites', 'Kites'],
    ['kits', 'Kits'],
    ['accessories', 'Accessories'],
    ['other', 'Other'],
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    final res = await VendorService.shopDetail(widget.shopId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res['success'] == true && res['shop'] is Map) {
        _shop = Map<String, dynamic>.from(res['shop'] as Map);
        _products = VendorService.asList(res['products']);
        _error = null;
      } else {
        _error = (res['message'] ?? 'Could not load shop').toString();
      }
    });
  }

  Color _c(int i) {
    final colors = _shop?['colors'];
    if (colors is List && colors.length > i) {
      try {
        return Color(
            int.parse(colors[i].toString().replaceFirst('#', '0xFF')));
      } catch (_) {}
    }
    return i == 0 ? const Color(0xFFE93D95) : const Color(0xFFA64CF5);
  }

  List<Map<String, dynamic>> get _filtered {
    if (_cat == 'all') return _products;
    return _products
        .where((p) => p['category']?.toString() == _cat)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kTeamPageBg,
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(
                  color: AppColors.primaryPink))
          : _error != null && _shop == null
              ? _errorBody()
              : _shopBody(),
    );
  }

  Widget _errorBody() {
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.arrow_back_ios_new_rounded,
                        size: 18, color: AppColors.textDark),
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          Icon(Icons.store_mall_directory_outlined,
              size: 60,
              color: AppColors.primaryPink.withValues(alpha: 0.4)),
          const SizedBox(height: 12),
          Text(_error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textGrey)),
          const SizedBox(height: 10),
          TextButton(
              onPressed: () => _load(),
              child: const Text('Retry',
                  style: TextStyle(color: AppColors.primaryPink))),
          const Spacer(),
        ],
      ),
    );
  }

  Widget _shopBody() {
    final shop = _shop!;
    final name = shop['name']?.toString() ?? '';
    final tagline = shop['tagline']?.toString() ?? '';
    final description = shop['description']?.toString() ?? '';
    final city = shop['city']?.toString() ?? '';
    final logo = shop['logo']?.toString() ?? '';
    final banner = shop['banner']?.toString() ?? '';
    final rating =
        double.tryParse(shop['rating']?.toString() ?? '') ?? 0.0;
    final ratingCount =
        int.tryParse(shop['ratingCount']?.toString() ?? '') ?? 0;
    final filtered = _filtered;

    return CustomScrollView(
      slivers: [
        // ── Shop header (SliverAppBar with banner) ─────────────────────
        SliverAppBar(
          expandedHeight: 200,
          pinned: true,
          backgroundColor: _c(0),
          leading: GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              margin: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.arrow_back_ios_new_rounded,
                  size: 18, color: Colors.white),
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: const CartIconButton(),
            ),
          ],
          flexibleSpace: FlexibleSpaceBar(
            background: Stack(
              fit: StackFit.expand,
              children: [
                // Banner or gradient
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                        colors: [_c(0), _c(1)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight),
                  ),
                ),
                if (banner.isNotEmpty)
                  Image.network(banner,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                // Dark overlay
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.5),
                      ],
                    ),
                  ),
                ),
                // Shop name + logo at bottom
                Positioned(
                  bottom: 20,
                  left: 16,
                  right: 16,
                  child: Row(
                    children: [
                      // Logo
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border:
                              Border.all(color: Colors.white, width: 2.5),
                        ),
                        child: logo.isNotEmpty
                            ? ClipOval(
                                child: Image.network(logo,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        _logoFallback(name)))
                            : _logoFallback(name),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name,
                                style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white)),
                            if (tagline.isNotEmpty)
                              Text(tagline,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.white
                                          .withValues(alpha: 0.85))),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // ── Shop meta info ─────────────────────────────────────────────
        SliverToBoxAdapter(
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  if (city.isNotEmpty) ...[
                    Icon(Icons.location_on_outlined,
                        size: 15,
                        color: AppColors.primaryPink
                            .withValues(alpha: 0.8)),
                    const SizedBox(width: 4),
                    Text(city,
                        style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textMuted)),
                    const SizedBox(width: 16),
                  ],
                  if (rating > 0) ...[
                    const Icon(Icons.star_rounded,
                        color: Color(0xFFFFB800), size: 16),
                    const SizedBox(width: 4),
                    Text(
                        '${rating.toStringAsFixed(1)} ($ratingCount reviews)',
                        style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textMuted)),
                  ],
                ]),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(description,
                      style: const TextStyle(
                          fontSize: 13.5,
                          color: AppColors.textDark,
                          height: 1.5)),
                ],
              ],
            ),
          ),
        ),

        // ── Category filter chips ──────────────────────────────────────
        SliverToBoxAdapter(
          child: SizedBox(
            height: 54,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              scrollDirection: Axis.horizontal,
              itemCount: _cats.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final sel = _cat == _cats[i][0];
                return GestureDetector(
                  onTap: () => setState(() => _cat = _cats[i][0]),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: sel
                          ? const LinearGradient(colors: [
                              Color(0xFFE93D95),
                              Color(0xFFA64CF5)
                            ])
                          : null,
                      color: sel ? null : Colors.white,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Text(
                      _cats[i][1],
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: sel ? Colors.white : AppColors.textMuted,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),

        // ── Products grid ──────────────────────────────────────────────
        filtered.isEmpty
            ? SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 60),
                  child: Column(children: const [
                    Icon(Icons.inventory_2_outlined,
                        size: 48, color: Color(0xFFE0C8F0)),
                    SizedBox(height: 10),
                    Text('No products here yet',
                        style: TextStyle(color: AppColors.textGrey)),
                  ]),
                ),
              )
            : SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                sliver: SliverGrid(
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    mainAxisExtent: kProductCardHeight,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (_, i) => ProductCard(
                      product: filtered[i],
                      onTap: () =>
                          openProductPage(context, filtered[i]),
                    ),
                    childCount: filtered.length,
                  ),
                ),
              ),
      ],
    );
  }

  Widget _logoFallback(String name) => Center(
        child: Text(
          name.isEmpty ? '🏪' : name[0].toUpperCase(),
          style: const TextStyle(
              fontSize: 22, fontWeight: FontWeight.w900),
        ),
      );
}
