import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import 'kite_art.dart';
import 'match_card.dart' show MatchFmt;

String rupee(dynamic v) {
  final n = v is num ? v : num.tryParse('$v') ?? 0;
  return '₹${n == n.roundToDouble() ? n.toInt() : n.toStringAsFixed(2)}';
}

int discountPct(Map<String, dynamic> p) {
  final price = (p['price'] as num?) ?? 0;
  final mrp = (p['mrp'] as num?) ?? 0;
  if (mrp <= 0 || price >= mrp) return 0;
  return (((mrp - price) / mrp) * 100).round();
}

const _kPink = Color(0xFFDD7BDF);
const _kPurple = Color(0xFFDD7BDF);

Color _pc1(Map<String, dynamic> p) =>
    hexColor((p['colors'] is List && (p['colors'] as List).isNotEmpty) ? p['colors'][0] : null, Colors.black);
Color _pc2(Map<String, dynamic> p) =>
    hexColor((p['colors'] is List && (p['colors'] as List).length > 1) ? p['colors'][1] : null, Colors.black);

/// Product / post / order-line picture (photo if there is a URL, otherwise the kite illustration)
class ProductPic extends StatelessWidget {
  final Map<String, dynamic> product;
  const ProductPic({super.key, required this.product});

  @override
  Widget build(BuildContext context) => SmartImage(
        url: product['image']?.toString(),
        kind: (product['kind'] ?? product['category'] ?? 'kites').toString(),
        c1: _pc1(product),
        c2: _pc2(product),
      );
}

// ───────────────────────────────────────────────────────────────────────
// PRODUCT CARD
// FIX: the card used to overflow at the bottom (RenderFlex overflow) because the content was taller than
// the card and the user's font-size setting made it even taller. Now: the text size inside the card is
// capped, the image takes a fixed share of the height and the content area uses Expanded + no Spacer
// overflow. Give the card kProductCardHeight (home list) / mainAxisExtent (grid).
// ───────────────────────────────────────────────────────────────────────
const double kProductCardHeight = 280;

class ProductCard extends StatelessWidget {
  final Map<String, dynamic> product;
  final double? width;

  /// Tapping the card
  final VoidCallback? onTap;

  /// Tapping the "Add" button. Opens the product page (from where the user can add to cart / buy now).
  /// If null, [onTap] is used.
  final VoidCallback? onAdd;
  const ProductCard({super.key, required this.product, this.width, this.onTap, this.onAdd});

  @override
  Widget build(BuildContext context) {
    final p = product;
    final off = discountPct(p);
    final tag = (p['tag'] ?? '').toString();
    final rating = (p['rating'] as num?)?.toDouble() ?? 0;
    final reviews = (p['reviews'] as num?)?.toInt() ?? 0;
    final mrp = (p['mrp'] as num?) ?? 0;
    final price = (p['price'] as num?) ?? 0;
    final soldOut = ((p['stock'] as num?) ?? 1) <= 0;

    // keep the card layout stable even if the phone's font size is large
    final mq = MediaQuery.of(context);
    final capped = mq.copyWith(textScaler: mq.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.1));

    return MediaQuery(
      data: capped,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: width,
          decoration: BoxDecoration(
            color: AppPal.card,
            borderRadius: const BorderRadius.all(Radius.circular(16)),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.10), blurRadius: 16, offset: const Offset(0, 6)),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // image: fixed height so the text area below always has the same space
              SizedBox(
                height: 124,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ProductPic(product: p),
                    if (off > 0)
                      Positioned(left: 8, top: 8, child: _chip('$off% OFF', Colors.black)),
                    if (tag.isNotEmpty)
                      Positioned(right: 8, top: 8, child: _chip(tag, Colors.white.withValues(alpha: 0.85))),
                    if (soldOut)
                      Container(
                        color: Colors.white.withValues(alpha: 0.85),
                        alignment: Alignment.center,
                        child: Text('SOLD OUT',
                            style: TextStyle(fontWeight: FontWeight.w900, color: AppPal.text, letterSpacing: 1)),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(11, 8, 11, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (p['category'] ?? '').toString().toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 9.5, letterSpacing: 0.8, fontWeight: FontWeight.w800, color: Colors.black),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        (p['name'] ?? '').toString(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 13, height: 1.2, fontWeight: FontWeight.w700, color: AppPal.text),
                      ),
                      const SizedBox(height: 3),
                      if (rating > 0)
                        Row(
                          children: [
                            const Icon(Icons.star_rounded, size: 14, color: Colors.black),
                            const SizedBox(width: 2),
                            Text(rating.toStringAsFixed(1),
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                            Flexible(
                              child: Text(' ($reviews)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11, color: Colors.black)),
                            ),
                          ],
                        ),
                      const Spacer(),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (mrp > price)
                                  Text(rupee(mrp),
                                      maxLines: 1,
                                      style: const TextStyle(
                                          fontSize: 10.5,
                                          height: 1.1,
                                          color: Colors.black,
                                          decoration: TextDecoration.lineThrough)),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(rupee(price),
                                      style: const TextStyle(
                                          fontSize: 16,
                                          height: 1.15,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.black)),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: onAdd ?? onTap,
                            child: Container(
                              height: 34,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(colors: [Color(0xFFDD7BDF), Color(0xFFDD7BDF)]),
                                borderRadius: BorderRadius.all(Radius.circular(12)),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.add_shopping_cart_rounded, color: Colors.black, size: 15),
                                  SizedBox(width: 4),
                                  Text('Add',
                                      style: TextStyle(
                                          color: Colors.black, fontSize: 12, fontWeight: FontWeight.w800)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String t, Color bg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: bg, borderRadius: const BorderRadius.all(Radius.circular(8))),
        child: Text(t, style: const TextStyle(color: Colors.black, fontSize: 9.5, fontWeight: FontWeight.w800)),
      );
}

// ───────────────────────────────────────────────────────────────────────
// BLOG — NEW DESIGN
//   BlogCarousel   : home page. Swipeable big cards with dots (instead of one big card + rows)
//   BlogCard       : one card of the carousel
//   BlogFeaturedCard: the hero card on top of the Blog screen
//   BlogRowCard    : clean list row (Blog screen)
// ───────────────────────────────────────────────────────────────────────
String _authorOf(Map<String, dynamic> p) => (p['author'] ?? 'Gulabi Charkhi').toString();

Widget _authorAvatar(Map<String, dynamic> p, {double size = 26}) {
  final a = _authorOf(p).trim();
  return Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(colors: [_pc1(p), _pc2(p)]),
    ),
    child: Text(a.isEmpty ? 'G' : a[0].toUpperCase(),
        style: TextStyle(color: Colors.black, fontSize: size * 0.46, fontWeight: FontWeight.w900)),
  );
}

class _Pill extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;
  const _Pill(this.text, {required this.bg, required this.fg});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: bg, borderRadius: const BorderRadius.all(Radius.circular(8))),
        child: Text(text,
            style: TextStyle(fontSize: 10, letterSpacing: 0.7, fontWeight: FontWeight.w800, color: fg)),
      );
}

/// Swipeable blog cards for the home page
class BlogCarousel extends StatefulWidget {
  final List<Map<String, dynamic>> posts;
  final void Function(Map<String, dynamic> post) onOpen;
  const BlogCarousel({super.key, required this.posts, required this.onOpen});

  @override
  State<BlogCarousel> createState() => _BlogCarouselState();
}

class _BlogCarouselState extends State<BlogCarousel> {
  final _ctl = PageController(viewportFraction: 0.88);
  int _page = 0;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final posts = widget.posts;
    return Column(
      children: [
        SizedBox(
          height: 318,
          child: PageView.builder(
            controller: _ctl,
            itemCount: posts.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) => Padding(
              padding: const EdgeInsets.fromLTRB(5, 4, 5, 14),
              child: BlogCard(post: posts[i], onTap: () => widget.onOpen(posts[i])),
            ),
          ),
        ),
        if (posts.length > 1)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(posts.length, (i) {
              final on = i == _page;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                height: 6,
                width: on ? 20 : 6,
                decoration: BoxDecoration(
                  color: on ? Colors.black : Colors.black.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(3),
                ),
              );
            }),
          ),
      ],
    );
  }
}

class BlogCard extends StatelessWidget {
  final Map<String, dynamic> post;
  final VoidCallback? onTap;
  const BlogCard({super.key, required this.post, this.onTap});

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final capped = mq.copyWith(textScaler: mq.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.1));
    final excerpt = (post['excerpt'] ?? '').toString();
    return MediaQuery(
      data: capped,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: AppPal.card,
            borderRadius: const BorderRadius.all(Radius.circular(16)),
            boxShadow: [BoxShadow(color: _pc2(post).withValues(alpha: 0.16), blurRadius: 18, offset: const Offset(0, 8))],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 138,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ProductPic(product: {...post, 'category': post['kind'] ?? 'kites'}),
                    Positioned(
                      left: 12,
                      top: 12,
                      child: _Pill((post['category'] ?? 'Blog').toString().toUpperCase(),
                          bg: Colors.white, fg: _pc2(post)),
                    ),
                    Positioned(
                      right: 12,
                      top: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.85), borderRadius: const BorderRadius.all(Radius.circular(8))),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.schedule_rounded, size: 12, color: Colors.black),
                            const SizedBox(width: 4),
                            Text('${post['readMins'] ?? 3} min',
                                style: const TextStyle(color: Colors.black, fontSize: 10.5, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text((post['title'] ?? '').toString(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 16, height: 1.25, fontWeight: FontWeight.w800, color: AppPal.text)),
                      if (excerpt.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(excerpt,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, height: 1.35, color: AppPal.muted)),
                      ],
                      const Spacer(),
                      Row(
                        children: [
                          _authorAvatar(post),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_authorOf(post),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 12, fontWeight: FontWeight.w700, color: AppPal.text)),
                                Text(MatchFmt.ago(post['publishedAt']),
                                    maxLines: 1,
                                    style: const TextStyle(fontSize: 10.5, color: Colors.black)),
                              ],
                            ),
                          ),
                          Container(
                            width: 34,
                            height: 34,
                            decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(colors: [Color(0xFFDD7BDF), Color(0xFFDD7BDF)])),
                            child: const Icon(Icons.arrow_forward_rounded, color: Colors.black, size: 18),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hero card on top of the Blog screen
class BlogFeaturedCard extends StatelessWidget {
  final Map<String, dynamic> post;
  final VoidCallback? onTap;
  const BlogFeaturedCard({super.key, required this.post, this.onTap});

  @override
  Widget build(BuildContext context) {
    final excerpt = (post['excerpt'] ?? '').toString();
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 260,
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          boxShadow: [BoxShadow(color: _pc2(post).withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 10))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ProductPic(product: {...post, 'category': post['kind'] ?? 'kites'}),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.white.withValues(alpha: 0.85)],
                  stops: const [0.3, 1],
                ),
              ),
            ),
            Positioned(
              left: 16,
              top: 16,
              child: Row(children: [
                const _Pill('FEATURED', bg: Color(0xFFF2F2F2), fg: Colors.black),
                const SizedBox(width: 6),
                _Pill((post['category'] ?? 'Blog').toString().toUpperCase(), bg: Colors.white, fg: _pc2(post)),
              ]),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text((post['title'] ?? '').toString(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.black, fontSize: 20, height: 1.22, fontWeight: FontWeight.w800)),
                  if (excerpt.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(excerpt,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.black, fontSize: 12.5, height: 1.3)),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _authorAvatar(post, size: 24),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(_authorOf(post),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.black, fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 8),
                      Text('· ${post['readMins'] ?? 3} min read',
                          style: const TextStyle(color: Colors.black, fontSize: 11.5)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BlogRowCard extends StatelessWidget {
  final Map<String, dynamic> post;
  final VoidCallback? onTap;
  const BlogRowCard({super.key, required this.post, this.onTap});

  @override
  Widget build(BuildContext context) {
    final excerpt = (post['excerpt'] ?? '').toString();
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppPal.card,
          borderRadius: const BorderRadius.all(Radius.circular(12)),
          boxShadow: [BoxShadow(color: _pc2(post).withValues(alpha: 0.08), blurRadius: 14, offset: const Offset(0, 5))],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(12)),
              child: SizedBox(
                width: 104,
                height: 112,
                child: ProductPic(product: {...post, 'category': post['kind'] ?? 'kites'}),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 112,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text((post['category'] ?? 'Blog').toString().toUpperCase(),
                        style: TextStyle(
                            fontSize: 10, letterSpacing: 0.9, fontWeight: FontWeight.w800, color: _pc2(post))),
                    const SizedBox(height: 3),
                    Text((post['title'] ?? '').toString(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 14.5, height: 1.25, fontWeight: FontWeight.w800, color: AppPal.text)),
                    if (excerpt.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(excerpt,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: AppPal.muted)),
                    ],
                    const Spacer(),
                    Row(
                      children: [
                        _authorAvatar(post, size: 20),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(_authorOf(post),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, color: Colors.black)),
                        ),
                        const Text('  ·  ', style: TextStyle(fontSize: 11, color: Colors.black)),
                        Text('${post['readMins'] ?? 3} min',
                            style: const TextStyle(fontSize: 11, color: Colors.black)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
