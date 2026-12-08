import 'dart:math' as math;
import '../utils/app_theme.dart';
import 'package:flutter/material.dart' hide Image;
import '../utils/dark_mode.dart';

/// Hex string ("#E93D95" / "E93D95") -> Color
Color hexColor(dynamic v, Color fallback) {
  var s = (v ?? '').toString().replaceAll('#', '').trim();
  if (s.length == 6) s = 'FF$s';
  final n = int.tryParse(s, radix: 16);
  return n == null ? fallback : Color(n);
}

/// A picture for products / blog posts.
///  - If the backend gave an image URL -> shows that photo.
///  - If there is no URL (or it fails to load) -> a drawn kite / manjha spool
///    illustration, so a card never looks empty.
class SmartImage extends StatelessWidget {
  final String? url;
  final String kind; // manjha | kites | kits | accessories | tips | season ...
  final Color c1;
  final Color c2;
  final BoxFit fit;

  const SmartImage({
    super.key,
    this.url,
    this.kind = 'kites',
    this.c1 = AppColors.line,
    this.c2 = const Color(0xFFBDBDBD),
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    final art = KiteArt(kind: kind, c1: c1, c2: c2);
    final u = (url ?? '').trim();
    if (u.isEmpty || !u.startsWith('http')) return art;
    return Image.network(
      u,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, __, ___) => art,
      loadingBuilder: (ctx, child, p) => p == null ? child : art,
    );
  }
}

class KiteArt extends StatelessWidget {
  final String kind;
  final Color c1;
  final Color c2;
  const KiteArt({
    super.key,
    this.kind = 'kites',
    this.c1 = AppColors.line,
    this.c2 = const Color(0xFFBDBDBD),
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: CustomPaint(painter: _KitePainter(kind, c1, c2)),
    );
  }
}

class _KitePainter extends CustomPainter {
  final String kind;
  final Color c1, c2;
  _KitePainter(this.kind, this.c1, this.c2);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;

    // background
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c1, c2],
        ).createShader(rect),
    );

    // soft bubbles
    final bubble = Paint()..color = Colors.white.withValues(alpha: 0.10);
    canvas.drawCircle(Offset(w * 0.12, h * 0.18), w * 0.16, bubble);
    canvas.drawCircle(Offset(w * 0.92, h * 0.82), w * 0.22, bubble);
    canvas.drawCircle(Offset(w * 0.78, h * 0.12), w * 0.07, bubble);

    // little clouds
    _cloud(canvas, Offset(w * 0.2, h * 0.78), w * 0.12);
    _cloud(canvas, Offset(w * 0.82, h * 0.3), w * 0.09);

    switch (kind) {
      case 'manjha':
        _spool(canvas, Offset(w * 0.5, h * 0.52), math.min(w, h) * 0.34);
        break;
      case 'kits':
        _kite(canvas, Offset(w * 0.40, h * 0.40), math.min(w, h) * 0.24);
        _spool(canvas, Offset(w * 0.72, h * 0.70), math.min(w, h) * 0.18);
        break;
      case 'accessories':
        _spool(canvas, Offset(w * 0.34, h * 0.60), math.min(w, h) * 0.16);
        _kite(canvas, Offset(w * 0.62, h * 0.42), math.min(w, h) * 0.20);
        break;
      default:
        _kite(canvas, Offset(w * 0.5, h * 0.42), math.min(w, h) * 0.28);
    }
  }

  void _cloud(Canvas c, Offset o, double r) {
    final p = Paint()..color = Colors.white.withValues(alpha: 0.18);
    c.drawCircle(o, r, p);
    c.drawCircle(o + Offset(r * 0.9, r * 0.2), r * 0.8, p);
    c.drawCircle(o + Offset(-r * 0.9, r * 0.25), r * 0.7, p);
  }

  void _kite(Canvas c, Offset ctr, double hw) {
    final hh = hw * 1.3;
    final top = Offset(ctr.dx, ctr.dy - hh);
    final right = Offset(ctr.dx + hw, ctr.dy - hh * 0.15);
    final bottom = Offset(ctr.dx, ctr.dy + hh * 0.95);
    final left = Offset(ctr.dx - hw, ctr.dy - hh * 0.15);

    // tail (wavy line with bows)
    final tail = Path()..moveTo(bottom.dx, bottom.dy);
    final tailPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.4, hw * 0.05)
      ..color = Colors.white.withValues(alpha: 0.9)
      ..strokeCap = StrokeCap.round;
    var y = bottom.dy;
    final step = hw * 0.55;
    for (var i = 0; i < 4; i++) {
      final dir = i.isEven ? 1 : -1;
      tail.quadraticBezierTo(bottom.dx + dir * hw * 0.35, y + step * 0.5,
          bottom.dx, y + step);
      final bow = Path()
        ..moveTo(bottom.dx, y + step)
        ..lineTo(bottom.dx - hw * 0.14, y + step + hw * 0.1)
        ..lineTo(bottom.dx - hw * 0.14, y + step - hw * 0.1)
        ..close()
        ..moveTo(bottom.dx, y + step)
        ..lineTo(bottom.dx + hw * 0.14, y + step + hw * 0.1)
        ..lineTo(bottom.dx + hw * 0.14, y + step - hw * 0.1)
        ..close();
      c.drawPath(bow, Paint()..color = Colors.white.withValues(alpha: 0.9));
      y += step;
    }
    c.drawPath(tail, tailPaint);

    // shadow
    c.drawShadow(
      Path()
        ..moveTo(top.dx, top.dy)
        ..lineTo(right.dx, right.dy)
        ..lineTo(bottom.dx, bottom.dy)
        ..lineTo(left.dx, left.dy)
        ..close(),
      AppColors.ink.withValues(alpha: 0.5),
      6,
      false,
    );

    // 4 triangles = 2-tone sail
    final fills = [
      AppColors.ink.withValues(alpha: 0.96),
      AppColors.ink.withValues(alpha: 0.78),
      AppColors.ink.withValues(alpha: 0.66),
      AppColors.ink.withValues(alpha: 0.88),
    ];
    final centre = Offset(ctr.dx, ctr.dy - hh * 0.15);
    final tris = [
      [top, right],
      [right, bottom],
      [bottom, left],
      [left, top],
    ];
    for (var i = 0; i < 4; i++) {
      c.drawPath(
        Path()
          ..moveTo(centre.dx, centre.dy)
          ..lineTo(tris[i][0].dx, tris[i][0].dy)
          ..lineTo(tris[i][1].dx, tris[i][1].dy)
          ..close(),
        Paint()..color = fills[i],
      );
    }
    // spars
    final spar = Paint()
      ..color = c1.withValues(alpha: 0.55)
      ..strokeWidth = math.max(1.2, hw * 0.04);
    c.drawLine(top, bottom, spar);
    c.drawLine(left, right, spar);
    // outline
    c.drawPath(
      Path()
        ..moveTo(top.dx, top.dy)
        ..lineTo(right.dx, right.dy)
        ..lineTo(bottom.dx, bottom.dy)
        ..lineTo(left.dx, left.dy)
        ..close(),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.4, hw * 0.05)
        ..color = c2.withValues(alpha: 0.7),
    );
  }

  void _spool(Canvas c, Offset ctr, double r) {
    final bodyW = r * 1.5, bodyH = r * 1.5;
    final body = Rect.fromCenter(center: ctr, width: bodyW, height: bodyH);

    c.drawShadow(
      Path()..addRRect(RRect.fromRectAndRadius(body, Radius.circular(r * 0.12))),
      AppColors.ink.withValues(alpha: 0.5),
      6,
      false,
    );
    // wound string (lines)
    c.drawRRect(
      RRect.fromRectAndRadius(body, Radius.circular(r * 0.12)),
      Paint()..color = Colors.white.withValues(alpha: 0.95),
    );
    final line = Paint()
      ..color = c1.withValues(alpha: 0.6)
      ..strokeWidth = math.max(1.0, r * 0.035);
    for (var i = 1; i < 14; i++) {
      final yy = body.top + body.height * i / 14;
      c.drawLine(Offset(body.left + r * 0.1, yy), Offset(body.right - r * 0.1, yy), line);
    }
    // flanges
    final flange = Paint()..color = c2.withValues(alpha: 0.95);
    final fh = r * 0.22;
    final top = Rect.fromCenter(
        center: Offset(ctr.dx, body.top - fh * 0.2), width: bodyW * 1.22, height: fh);
    final bot = Rect.fromCenter(
        center: Offset(ctr.dx, body.bottom + fh * 0.2), width: bodyW * 1.22, height: fh);
    c.drawRRect(RRect.fromRectAndRadius(top, Radius.circular(fh / 2)), flange);
    c.drawRRect(RRect.fromRectAndRadius(bot, Radius.circular(fh / 2)), flange);
    // loose thread
    final thread = Path()
      ..moveTo(body.right, body.top + body.height * 0.3)
      ..cubicTo(body.right + r * 0.6, body.top + body.height * 0.1,
          body.right + r * 0.5, body.top - r * 0.5, body.right + r * 0.9, body.top - r * 0.7);
    c.drawPath(
      thread,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, r * 0.04)
        ..color = Colors.white.withValues(alpha: 0.9),
    );
  }

  @override
  bool shouldRepaint(covariant _KitePainter o) =>
      o.kind != kind || o.c1 != c1 || o.c2 != c2;
}
