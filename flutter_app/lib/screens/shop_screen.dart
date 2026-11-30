import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../services/shop_service.dart';
import '../services/sample_data.dart';
import '../widgets/team_widgets.dart';
import '../widgets/shop_widgets.dart';
import 'cart_screen.dart';
import 'orders_screen.dart';
import 'product_detail_screen.dart';

/// Shop tab: category chips + product grid (GET /api/shop/products)
class ShopScreen extends StatefulWidget {
  final double bottomPadding;
  const ShopScreen({super.key, this.bottomPadding = 24});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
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
    return Scaffold(
      backgroundColor: kTeamPageBg,
      body: Column(
        children: [
          GradientHeader(
            title: 'Kite Shop',
            subtitle: 'Gear up for the season',
            showBack: false,
            actions: [
              GestureDetector(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyOrdersScreen())),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.inventory_2_outlined, color: Colors.white, size: 21),
                ),
              ),
              const SizedBox(width: 10),
              const CartIconButton(),
            ],
          ),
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
                          ? const LinearGradient(colors: [Color(0xFFE93D95), Color(0xFFA64CF5)])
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
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primaryPink,
              onRefresh: () => _load(silent: true),
              child: _body(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return ListView(children: const [
        SizedBox(height: 160),
        Center(child: CircularProgressIndicator(color: AppColors.primaryPink)),
      ]);
    }
    if (_error != null && _products.isEmpty) {
      return ListView(padding: const EdgeInsets.all(30), children: [
        const SizedBox(height: 80),
        Icon(Icons.wifi_off_rounded, size: 44, color: AppColors.primaryPink.withValues(alpha: 0.5)),
        const SizedBox(height: 10),
        Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textGrey)),
        TextButton(onPressed: _load, child: const Text('Retry', style: TextStyle(color: AppColors.primaryPink))),
      ]);
    }
    if (_products.isEmpty) {
      return ListView(children: const [
        SizedBox(height: 120),
        Center(child: Text('No products in this category yet', style: TextStyle(color: AppColors.textGrey))),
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
