import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../services/shop_service.dart';
import '../services/sample_data.dart';
import '../widgets/kite_art.dart';
import '../widgets/team_widgets.dart';
import '../widgets/shop_widgets.dart';
import '../widgets/match_card.dart' show MatchFmt;

/// All blog posts (Home > Kite Blog > View All)
class BlogListScreen extends StatefulWidget {
  const BlogListScreen({super.key});

  @override
  State<BlogListScreen> createState() => _BlogListScreenState();
}

class _BlogListScreenState extends State<BlogListScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _posts = [];
  String _cat = 'All';

  List<String> get _cats {
    final set = <String>{};
    for (final p in _posts) {
      final c = (p['category'] ?? '').toString().trim();
      if (c.isNotEmpty) set.add(c);
    }
    return ['All', ...set];
  }

  List<Map<String, dynamic>> get _shown =>
      _cat == 'All' ? _posts : _posts.where((p) => (p['category'] ?? '').toString() == _cat).toList();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await ShopService.posts(limit: 50);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res['success'] == true) {
        _posts = ShopService.asList(res['posts']);
        _error = null;
      } else {
        _error = (res['message'] ?? 'Could not load posts').toString();
      }
      if (_posts.isEmpty) {
        _posts = SampleData.posts();
        _error = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    return Scaffold(
      backgroundColor: kTeamPageBg,
      body: Column(
        children: [
          const GradientHeader(title: 'Kite Blog', subtitle: 'Tips, tricks & kite culture'),
          if (!_loading && _posts.isNotEmpty) _chips(),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: AppColors.primaryPink))
                : _error != null && _posts.isEmpty
                    ? Center(child: Text(_error!, style: const TextStyle(color: AppColors.textGrey)))
                    : RefreshIndicator(
                        color: AppColors.primaryPink,
                        onRefresh: _load,
                        child: shown.isEmpty
                            ? ListView(children: const [
                                SizedBox(height: 100),
                                Center(child: Text('No posts in this category', style: TextStyle(color: AppColors.textGrey))),
                              ])
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(16, 6, 16, 30),
                                itemCount: shown.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 14),
                                itemBuilder: (_, i) => i == 0
                                    ? BlogFeaturedCard(post: shown[i], onTap: () => _open(shown[i]))
                                    : BlogRowCard(post: shown[i], onTap: () => _open(shown[i])),
                              ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _chips() {
    final cats = _cats;
    return SizedBox(
      height: 54,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        scrollDirection: Axis.horizontal,
        itemCount: cats.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final sel = _cat == cats[i];
          return GestureDetector(
            onTap: () => setState(() => _cat = cats[i]),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: sel ? const LinearGradient(colors: [Color(0xFFE93D95), Color(0xFFA64CF5)]) : null,
                color: sel ? null : Colors.white,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Text(cats[i],
                  style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w700, color: sel ? Colors.white : AppColors.textMuted)),
            ),
          );
        },
      ),
    );
  }

  void _open(Map<String, dynamic> p) => openBlogPost(context, p);
}

void openBlogPost(BuildContext context, Map<String, dynamic> p) {
  Navigator.push(context, MaterialPageRoute(builder: (_) => BlogDetailScreen(post: p)));
}

/// One blog post (full content loaded from GET /api/shop/posts/:id)
class BlogDetailScreen extends StatefulWidget {
  final Map<String, dynamic> post;
  const BlogDetailScreen({super.key, required this.post});

  @override
  State<BlogDetailScreen> createState() => _BlogDetailScreenState();
}

class _BlogDetailScreenState extends State<BlogDetailScreen> {
  late Map<String, dynamic> _post = widget.post;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await ShopService.post(widget.post['id'].toString());
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res['success'] == true && res['post'] is Map) {
        _post = Map<String, dynamic>.from(res['post']);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c1 = hexColor((_post['colors'] is List && (_post['colors'] as List).isNotEmpty) ? _post['colors'][0] : null, const Color(0xFFE93D95));
    final c2 = hexColor((_post['colors'] is List && (_post['colors'] as List).length > 1) ? _post['colors'][1] : null, const Color(0xFFA64CF5));
    final content = (_post['content'] ?? '').toString();
    final paras = content.split(RegExp(r'\n\s*\n')).where((s) => s.trim().isNotEmpty).toList();

    return Scaffold(
      backgroundColor: kTeamPageBg,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: c2,
            foregroundColor: Colors.white,
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: GestureDetector(
                onTap: () => Navigator.maybePop(context),
                child: Container(
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.3), shape: BoxShape.circle),
                  child: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                ),
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  SmartImage(url: _post['image']?.toString(), kind: (_post['kind'] ?? 'kites').toString(), c1: c1, c2: c2),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black.withValues(alpha: 0.5)],
                        stops: const [0.5, 1],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Transform.translate(
              offset: const Offset(0, -22),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 40),
                decoration: const BoxDecoration(
                  color: kTeamPageBg,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                          color: const Color(0xFFFCE4F1), borderRadius: BorderRadius.circular(20)),
                      child: Text((_post['category'] ?? 'Blog').toString().toUpperCase(),
                          style: const TextStyle(
                              fontSize: 10.5, letterSpacing: 0.8, fontWeight: FontWeight.w800, color: AppColors.primaryPink)),
                    ),
                    const SizedBox(height: 12),
                    Text((_post['title'] ?? '').toString(),
                        style: const TextStyle(
                            fontSize: 24, height: 1.25, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(Icons.person_outline_rounded, size: 15, color: AppColors.textGrey),
                        const SizedBox(width: 4),
                        Text((_post['author'] ?? 'Gulabi Charkhi').toString(),
                            style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey)),
                        const SizedBox(width: 12),
                        const Icon(Icons.schedule_rounded, size: 14, color: AppColors.textGrey),
                        const SizedBox(width: 4),
                        Text('${_post['readMins'] ?? 3} min read',
                            style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey)),
                        const SizedBox(width: 12),
                        Text(MatchFmt.ago(_post['publishedAt']),
                            style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey)),
                      ],
                    ),
                    const SizedBox(height: 18),
                    if ((_post['excerpt'] ?? '').toString().isNotEmpty)
                      Container(
                        padding: const EdgeInsets.fromLTRB(14, 4, 0, 4),
                        decoration: const BoxDecoration(
                            border: Border(left: BorderSide(color: AppColors.primaryPink, width: 3))),
                        child: Text(_post['excerpt'].toString(),
                            style: const TextStyle(
                                fontSize: 15, height: 1.5, fontStyle: FontStyle.italic, color: AppColors.textMuted)),
                      ),
                    const SizedBox(height: 18),
                    if (_loading && paras.isEmpty)
                      const Center(child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(color: AppColors.primaryPink),
                      ))
                    else
                      ...paras.map((t) => Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Text(t.trim(),
                                style: const TextStyle(fontSize: 15, height: 1.65, color: AppColors.textDark)),
                          )),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
