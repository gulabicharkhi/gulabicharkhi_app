import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/weather_service.dart';
import '../utils/app_theme.dart';

// Kite wind panel: direction, live verdict, day chart, 5 days, hour by hour.
// Used on the Home screen and inside the sheet of the header weather chip.

const _bg = AppColors.cream;
const _tile = AppColors.white;
const _fg = AppColors.ink;
const _sub = AppColors.inkSoft;
const _accent = AppColors.pink;
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

Color _levelColor(KiteLevel l) => switch (l) {
      KiteLevel.poor => const Color(0xFF8E8E8E),
      KiteLevel.okay => const Color(0xFFFFB020),
      KiteLevel.great => AppColors.success,
      KiteLevel.strong => const Color(0xFFFF7A30),
      KiteLevel.danger => const Color(0xFFFF4D4F),
    };

String _verdict(KiteLevel l) => switch (l) {
      KiteLevel.poor => 'Low wind — short penches',
      KiteLevel.okay => 'Light wind — use a light kite',
      KiteLevel.great => 'Good wind — time to fly',
      KiteLevel.strong => 'Strong wind — hold tight',
      KiteLevel.danger => 'Unsafe — do not fly',
    };

String _clock(int h) => '${h % 12 == 0 ? 12 : h % 12} ${h < 12 ? 'AM' : 'PM'}';

bool _wet(HourForecast h) => h.rain >= 50;

/// One line about what is left of today.
String _todaySummary(WeatherInfo w) {
  final left = w.flyingHours(0).where((h) => h.time.hour >= w.cityNow.hour).toList();
  if (left.isEmpty) return 'Flying hours are over for today. Check tomorrow.';
  if (left.any((h) => h.level == KiteLevel.danger)) {
    return 'Storm or very strong wind expected today — stay safe.';
  }
  bool good(HourForecast h) => h.level == KiteLevel.great && !_wet(h);
  final start = left.indexWhere(good);
  if (start >= 0) {
    var end = start;
    while (end + 1 < left.length && good(left[end + 1])) {
      end++;
    }
    return 'Good wind from ${_clock(left[start].time.hour)} to ${_clock(left[end].time.hour + 1)} — best time to fly.';
  }
  if (left.any(_wet)) return 'Rain likely later today — keep your manjha dry.';
  if (left.any((h) => h.level == KiteLevel.strong)) return 'Strong wind for the rest of today — use thick string.';
  if (left.any((h) => h.level == KiteLevel.okay)) return 'Light wind for the rest of today — fly a light kite.';
  return 'Low wind for the rest of today — short penches.';
}

Future<void> showWeatherSheet(BuildContext context, {required String city}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => WeatherSheet(city: city),
  );
}

class WeatherSheet extends StatefulWidget {
  final String city;
  const WeatherSheet({super.key, required this.city});

  @override
  State<WeatherSheet> createState() => _WeatherSheetState();
}

class _WeatherSheetState extends State<WeatherSheet> {
  WeatherInfo? _w;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool force = false}) async {
    if (widget.city.trim().isEmpty) return;
    setState(() => _error = null);
    try {
      final w = await WeatherService.forCity(widget.city, force: force);
      if (mounted) setState(() => _w = w);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(8),
          child: KiteWeatherCard(
            info: _w,
            error: _error,
            hasCity: widget.city.trim().isNotEmpty,
            onRetry: () => _load(force: true),
          ),
        ),
      ),
    );
  }
}

class KiteWeatherCard extends StatefulWidget {
  final WeatherInfo? info;
  final String? error;
  final bool hasCity;
  final VoidCallback onRetry;
  const KiteWeatherCard({
    super.key,
    required this.info,
    required this.error,
    required this.hasCity,
    required this.onRetry,
  });

  @override
  State<KiteWeatherCard> createState() => _KiteWeatherCardState();
}

class _KiteWeatherCardState extends State<KiteWeatherCard> {
  int _day = 0;
  int? _picked; // index on the chart chosen by the user, null = default

  @override
  Widget build(BuildContext context) {
    return (Material(
      color: _bg,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: widget.info == null ? _placeholder() : _content(widget.info!),
      ),
    ));
  }

  Widget _placeholder() {
    final message = !widget.hasCity ? 'Add your city in Profile to see the kite wind.' : widget.error;
    return SizedBox(
      height: 140,
      child: Center(
        child: message == null
            ? const CircularProgressIndicator(color: _accent)
            : Column(mainAxisSize: MainAxisSize.min, children: [
                Text(message, textAlign: TextAlign.center, style: const TextStyle(color: _fg)),
                if (widget.hasCity)
                  TextButton(
                    onPressed: widget.onRetry,
                    child: const Text('Retry', style: TextStyle(color: _accent)),
                  ),
              ]),
      ),
    );
  }

  Widget _content(WeatherInfo w) {
    final hours = w.flyingHours(_day);
    final nowHour = w.cityNow.hour;

    // Default point: today = current hour, other days = best dry hour
    var index = 0;
    if (_picked != null) {
      index = _picked!;
    } else if (_day == 0) {
      index = nowHour - flyFrom;
    } else {
      index = _bestIndex(hours);
    }
    index = hours.isEmpty ? 0 : index.clamp(0, hours.length - 1);

    // "Now" shows live values until the user picks an hour or a day
    final live = _day == 0 && _picked == null;
    final h = hours.isEmpty ? null : hours[index];
    final wind = live || h == null ? w.windSpeed : h.wind;
    final gust = live || h == null ? w.windGust : h.gust;
    final temp = live || h == null ? w.temp : h.temp;
    final dir = live || h == null ? w.windDir : h.dir;
    final level = kiteLevelFor(wind, gust, live || h == null ? w.code : h.code);
    final current = w.hourly.where((x) => x.time.day == w.cityNow.day && x.time.hour == nowHour);
    final rain = live || h == null ? (current.isEmpty ? 0 : current.first.rain) : h.rain;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _directionTile(dir, w.place, live),
      const SizedBox(height: 16),
      Text(live || h == null ? 'Now' : '${_day == 0 ? 'Today' : _weekdays[h.time.weekday - 1]}, ${_clock(h.time.hour)}',
          style: const TextStyle(color: _sub, fontSize: 14)),
      const SizedBox(height: 4),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 8, right: 10),
          child: CircleAvatar(radius: 6, backgroundColor: _levelColor(level)),
        ),
        Expanded(
          child: Text(_verdict(level),
              style: const TextStyle(color: _fg, fontSize: 22, height: 1.3, fontWeight: FontWeight.w800)),
        ),
      ]),
      Text.rich(TextSpan(children: [
        TextSpan(text: '${wind.round()}', style: const TextStyle(color: _fg, fontSize: 64, fontWeight: FontWeight.w800)),
        const TextSpan(text: ' km/h', style: TextStyle(color: _sub, fontSize: 18)),
      ])),
      Text('Gusts up to ${gust.round()} · Rain $rain% · ${temp.round()}°',
          style: const TextStyle(color: _sub, fontSize: 14)),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: _tile, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          const Icon(Icons.calendar_month_outlined, color: _sub, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(_todaySummary(w),
                style: const TextStyle(color: _fg, fontSize: 15, fontWeight: FontWeight.w600)),
          ),
        ]),
      ),
      if (hours.length > 1) ...[
        const SizedBox(height: 14),
        _chart(hours, index),
      ],
      const SizedBox(height: 14),
      Row(children: [for (var d = 0; d < math.min(5, w.daily.length); d++) _dayChip(w, d)]),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: hours.isEmpty ? null : () => _showHours(hours),
          icon: const Icon(Icons.auto_awesome_outlined, color: _accent, size: 18),
          label: const Text('Hour by hour, with the sky ›',
              style: TextStyle(color: _accent, fontWeight: FontWeight.w700)),
        ),
      ),
    ]);
  }

  int _bestIndex(List<HourForecast> hours) {
    var best = 0;
    double score(HourForecast h) =>
        (h.level == KiteLevel.danger || _wet(h) ? -100 : 0) - (h.wind - 18).abs();
    for (var i = 1; i < hours.length; i++) {
      if (score(hours[i]) > score(hours[best])) best = i;
    }
    return best;
  }

  // ---------------- Wind direction ----------------
  static const _sides = [
    'north', 'north-east', 'east', 'south-east', 'south', 'south-west', 'west', 'north-west'
  ];

  Widget _directionTile(int dir, String place, bool live) {
    final i = ((dir % 360) / 45).round() % 8;
    final from = _sides[i];
    final to = _sides[(i + 4) % 8];
    final sun = i == 2 ? ' — the sunrise side' : (i == 6 ? ' — the sunset side' : '');
    final title = 'Wind ${live ? 'now ' : ''}from the $from$sun';
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _showCompass(dir, title, to),
      child: Ink(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: _tile, borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          _Compass(dir: dir, size: 58),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(color: _fg, fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('Your kite flies $to · $place', style: const TextStyle(color: _sub, fontSize: 13)),
            ]),
          ),
          const Icon(Icons.explore_outlined, color: _sub),
        ]),
      ),
    );
  }

  void _showCompass(int dir, String title, String to) {
    showDialog<void>(
      context: context,
      builder: (_) => (AlertDialog(
        backgroundColor: _tile,
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          _Compass(dir: dir, size: 220),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(color: _fg, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(
              'Face the rising sun: that is east, and north is on your left. '
              'Stand so your kite can go $to.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _sub)),
        ]),
      )),
    );
  }

  // ---------------- Day chart (tap or drag to pick an hour) ----------------
  Widget _chart(List<HourForecast> hours, int index) {
    return LayoutBuilder(builder: (_, box) {
      void pick(Offset p) {
        final t = ((p.dx - 20) / (box.maxWidth - 40)).clamp(0.0, 1.0);
        setState(() => _picked = (t * (hours.length - 1)).round());
      }

      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => pick(d.localPosition),
        onHorizontalDragUpdate: (d) => pick(d.localPosition),
        child: CustomPaint(size: Size(box.maxWidth, 170), painter: _WindPainter(hours, index)),
      );
    });
  }

  // ---------------- 5 days ----------------
  Widget _dayChip(WeatherInfo w, int d) {
    final selected = d == _day;
    var hours = w.flyingHours(d);
    if (d == 0) hours = hours.where((h) => h.time.hour >= w.cityNow.hour).toList();
    final best = hours.isEmpty ? null : hours[_bestIndex(hours)];
    final date = w.daily[d].date;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() {
          _day = d;
          _picked = null;
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? _fg : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(children: [
            Text(d == 0 ? 'Today' : _weekdays[date.weekday - 1],
                style: TextStyle(color: selected ? _bg : _sub, fontSize: 13)),
            Text(best == null ? 'done' : '${best.wind.round()}',
                style: TextStyle(color: selected ? _bg : _fg, fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(best == null ? Icons.circle_outlined : Icons.circle,
                  size: 10, color: best == null ? _sub : _levelColor(best.level)),
              if (best != null && w.daily[d].rainChance >= 40)
                const Icon(Icons.water_drop, size: 11, color: Color(0xFF3FC7E0)),
            ]),
          ]),
        ),
      ),
    );
  }

  // ---------------- Hour by hour ----------------
  void _showHours(List<HourForecast> hours) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => (Material(
        color: _bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: ListView(padding: const EdgeInsets.symmetric(vertical: 12), children: [
          for (final h in hours)
            ListTile(
              leading: Icon(WeatherService.conditionIcon(h.code, true), color: _sub),
              title: Text('${_clock(h.time.hour)}  ·  ${h.wind.round()} km/h',
                  style: const TextStyle(color: _fg, fontWeight: FontWeight.w700)),
              subtitle: Text(
                  '${WeatherService.conditionText(h.code)} · Gusts ${h.gust.round()} · Rain ${h.rain}% · ${h.temp.round()}°',
                  style: const TextStyle(color: _sub)),
              trailing: CircleAvatar(radius: 6, backgroundColor: _levelColor(h.level)),
            ),
        ]),
      )),
    );
  }
}

/// Dial with N on top. The arrow points where the wind (and your kite) goes.
class _Compass extends StatelessWidget {
  final int dir; // degrees the wind comes FROM
  final double size;
  const _Compass({required this.dir, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _sub, width: 2)),
      child: Stack(alignment: Alignment.center, children: [
        Positioned(
          top: 2,
          child: Text('N',
              style: TextStyle(color: const Color(0xFFFF4D4F), fontSize: math.max(11, size * 0.1), fontWeight: FontWeight.w800)),
        ),
        Transform.rotate(
          angle: (dir + 180) * math.pi / 180,
          child: Icon(Icons.arrow_upward_rounded, color: _fg, size: size * 0.5),
        ),
      ]),
    );
  }
}

class _WindPainter extends CustomPainter {
  final List<HourForecast> hours;
  final int index;
  _WindPainter(this.hours, this.index);

  @override
  void paint(Canvas canvas, Size size) {
    const side = 20.0, top = 30.0;
    final base = size.height - 28;
    final maxWind = math.max(30.0, hours.map((h) => h.wind).reduce(math.max));
    double x(int i) => side + i * (size.width - side * 2) / (hours.length - 1);
    double y(int i) => base - 12 - (hours[i].wind / maxWind) * (base - 12 - top);

    final line = Path()..moveTo(x(0), y(0));
    for (var i = 1; i < hours.length; i++) {
      final mid = (x(i - 1) + x(i)) / 2;
      line.cubicTo(mid, y(i - 1), mid, y(i), x(i), y(i));
    }
    final area = Path.from(line)
      ..lineTo(x(hours.length - 1), base)
      ..lineTo(x(0), base)
      ..close();
    canvas.drawPath(area, Paint()..color = _accent.withValues(alpha: 0.10));

    // capsule around the picked hour
    final cx = x(index), cy = y(index);
    final capsule = RRect.fromRectAndRadius(Rect.fromLTRB(cx - 20, 2, cx + 20, base), const Radius.circular(12));
    canvas.drawRRect(capsule, Paint()..color = _accent.withValues(alpha: 0.08));
    canvas.drawRRect(
        capsule,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = AppColors.lavender);

    canvas.drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..color = _levelColor(hours[index].level));

    // kite marker with its string
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = _fg;
    canvas.drawLine(Offset(cx, cy + 16), Offset(cx - 18, base), stroke..color = _sub);
    final kite = Path()
      ..moveTo(cx, cy - 17)
      ..lineTo(cx + 14, cy)
      ..lineTo(cx, cy + 17)
      ..lineTo(cx - 14, cy)
      ..close();
    canvas.drawPath(kite, Paint()..color = _levelColor(hours[index].level));
    canvas.drawPath(kite, stroke..color = _fg);
    canvas.drawLine(Offset(cx, cy - 17), Offset(cx, cy + 17), stroke);
    canvas.drawLine(Offset(cx - 14, cy), Offset(cx + 14, cy), stroke);

    for (final hour in const [6, 9, 12, 15, 19]) {
      final i = hours.indexWhere((h) => h.time.hour == hour);
      if (i < 0) continue;
      final t = TextPainter(
        text: TextSpan(text: _clock(hour), style: const TextStyle(color: _sub, fontSize: 11)),
        textDirection: TextDirection.ltr,
      )..layout();
      t.paint(canvas, Offset((x(i) - t.width / 2).clamp(0.0, size.width - t.width), base + 10));
    }
  }

  @override
  bool shouldRepaint(_WindPainter old) => old.index != index || old.hours != hours;
}
