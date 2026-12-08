import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../utils/app_theme.dart';

/// Shared look for all the Menu pages (same gradient header as the rest of the app).
class Hub {
  static const pink = Color(0xFFDD7BDF);
  static const purple = Color(0xFFB3BFFF);
  static Color get bg => AppPal.pageBg;
  /// main text colour (dark ink in light mode, soft white in dark mode)
  static Color get dark => AppPal.text;
  static const grey = Color(0xFF9E9E9E);

  static const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  /// "9 Dec 2026"
  static String date(dynamic iso) {
    final d = DateTime.tryParse((iso ?? '').toString())?.toLocal();
    if (d == null) return '';
    return '${d.day} ${_mon[d.month - 1]} ${d.year}';
  }

  /// "9 Dec, 7:30 PM"
  static String dateTime(dynamic iso) {
    final d = DateTime.tryParse((iso ?? '').toString())?.toLocal();
    if (d == null) return '';
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '${d.day} ${_mon[d.month - 1]}, $h:${d.minute.toString().padLeft(2, '0')} ${d.hour >= 12 ? 'PM' : 'AM'}';
  }

  static void toast(BuildContext c, String msg, {bool error = false}) {
    ScaffoldMessenger.of(c)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: error ? const Color(0xFFEF4444) : const Color(0xFFDD7BDF),
        behavior: SnackBarBehavior.floating,
      ));
  }

  static InputDecoration field(String label, {String? hint, IconData? icon}) => InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: icon == null ? null : Icon(icon, size: 20, color: pink),
        filled: true,
        fillColor: AppPal.card,
        border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14)), borderSide: BorderSide.none),
      );

  static BoxDecoration card({double r = 18}) => BoxDecoration(
        color: AppPal.card,
        borderRadius: BorderRadius.circular(r),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 12, offset: const Offset(0, 4))],
      );
}

/// Page shell: gradient header (back button + title + optional actions) and a pink body.
class HubScaffold extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget body;
  final Widget? fab;
  final Widget? bottom; // e.g. a TabBar placed inside the header
  const HubScaffold({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    required this.body,
    this.fab,
    this.bottom,
  });

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: Hub.bg,
      floatingActionButton: fab,
      body: Column(children: [
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Color(0xFFFFF58A), Color(0xFFFFBBE1), Color(0xFFDD7BDF)], begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
          ),
          padding: EdgeInsets.fromLTRB(14, top + 10, 14, bottom == null ? 18 : 6),
          child: Column(children: [
            Row(children: [
              GestureDetector(
                onTap: () => Navigator.maybePop(context),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: const BorderRadius.all(Radius.circular(11))),
                  child: const Icon(Icons.arrow_back_rounded, color: Color(0xFF3B1F4F)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xFF3B1F4F), fontSize: 19, fontWeight: FontWeight.w800)),
                  if (subtitle != null)
                    Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF6B4A7E), fontSize: 12)),
                ]),
              ),
              ...actions,
            ]),
            if (bottom != null) ...[const SizedBox(height: 8), bottom!],
          ]),
        ),
        Expanded(child: body),
      ]),
    );
  }
}

/// Header icon button (white translucent square)
class HubIconBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const HubIconBtn(this.icon, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          margin: const EdgeInsets.only(left: 8),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: const BorderRadius.all(Radius.circular(11))),
          child: Icon(icon, color: const Color(0xFF3B1F4F), size: 21),
        ),
      );
}

/// loading / error (with retry) / empty / content
class HubState extends StatelessWidget {
  final bool loading;
  final String? error;
  final bool empty;
  final String emptyText;
  final IconData emptyIcon;
  final VoidCallback onRetry;
  final Widget child;
  const HubState({
    super.key,
    required this.loading,
    required this.error,
    required this.empty,
    required this.onRetry,
    required this.child,
    this.emptyText = 'Nothing here yet.',
    this.emptyIcon = Icons.inbox_rounded,
  });

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator(color: Hub.pink));
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_rounded, size: 44, color: Hub.grey),
            const SizedBox(height: 10),
            Text(error!, textAlign: TextAlign.center, style: const TextStyle(color: Hub.grey)),
            const SizedBox(height: 12),
            TextButton(onPressed: onRetry, child: const Text('Retry', style: TextStyle(color: Hub.pink, fontWeight: FontWeight.w800))),
          ]),
        ),
      );
    }
    if (empty) {
      return RefreshIndicator(
        color: Hub.pink,
        onRefresh: () async => onRetry(),
        child: ListView(children: [
          const SizedBox(height: 90),
          Icon(emptyIcon, size: 54, color: Hub.pink.withValues(alpha: 0.4)),
          const SizedBox(height: 10),
          Center(child: Text(emptyText, style: const TextStyle(color: Hub.grey, fontWeight: FontWeight.w600))),
        ]),
      );
    }
    return child;
  }
}

/// Pink gradient button
class HubButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool busy;
  final IconData? icon;
  const HubButton(this.label, this.onTap, {super.key, this.busy = false, this.icon});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: busy ? null : onTap,
        child: Opacity(
          opacity: onTap == null ? 0.5 : 1,
          child: Container(
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Hub.pink, Hub.purple]),
              borderRadius: const BorderRadius.all(Radius.circular(14)),
              boxShadow: [BoxShadow(color: Hub.pink.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    if (icon != null) ...[Icon(icon, color: Colors.white, size: 19), const SizedBox(width: 8)],
                    Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                  ]),
          ),
        ),
      );
}

/// Small coloured chip
class HubChip extends StatelessWidget {
  final String text;
  final Color color;
  const HubChip(this.text, this.color, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: const BorderRadius.all(Radius.circular(8))),
        child: Text(text, style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.3)),
      );
}

/// A link line with a copy button (no url_launcher dependency needed)
class HubLink extends StatelessWidget {
  final String url;
  const HubLink(this.url, {super.key});
  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(color: AppPal.tintPurple, borderRadius: const BorderRadius.all(Radius.circular(16))),
      child: Row(children: [
        const Icon(Icons.link_rounded, size: 18, color: Hub.purple),
        const SizedBox(width: 8),
        Expanded(child: Text(url, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Hub.purple, fontSize: 12.5, fontWeight: FontWeight.w600))),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.copy_rounded, size: 18, color: Hub.purple),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: url));
            Hub.toast(context, 'Link copied');
          },
        ),
      ]),
    );
  }
}

/// Network image with a graceful fallback
class HubImage extends StatelessWidget {
  final String url;
  final double height;
  const HubImage(this.url, {super.key, this.height = 170});
  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        child: Image.network(
          url,
          height: height,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            height: 70,
            alignment: Alignment.center,
            color: AppPal.tintPurple,
            child: const Text('Image could not be loaded', style: TextStyle(color: Hub.grey, fontSize: 12)),
          ),
        ),
      ),
    );
  }
}
