import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../services/auth_service.dart';
import '../utils/app_theme.dart';

part 'pench_multiplayer.dart';

// Gulabi Pench: home -> level -> kite -> how to play -> kite fight (solo vs bots)

class _Level {
  final String name;
  final int target, bots;
  final double power; // how fast a bot cuts your string
  final Color sky;
  const _Level(this.name, this.target, this.bots, this.power, this.sky);
}

const _levels = [
  _Level('Mohalle ki Chhat', 3, 2, 0.20, Color(0xFFFFD6E8)),
  _Level('Talab Kinara', 5, 3, 0.27, Color(0xFFCDEBFF)),
  _Level('Registan', 7, 3, 0.34, Color(0xFFFFE2B8)),
  _Level('Sankranti Raat', 9, 4, 0.40, Color(0xFFC9B9FF)),
];

class _Kite {
  final String name;
  final Color a, b;
  final double speed, sharp;
  final int shape; // 0 Patang, 1 Guddi, 2 Tukkal
  const _Kite(this.name, this.a, this.b, this.speed, this.sharp, this.shape);
}

const _shapes = ['Patang', 'Guddi', 'Tukkal'];
const _colours = [
  ('Gulabo', AppColors.pink, AppColors.lavender, 1.0, 1.0),
  ('Neelam', Color(0xFF2F6BFF), Color(0xFF9BE7FF), 1.3, 0.85),
  ('Kesari', Color(0xFFFF8A1F), Color(0xFFFFE066), 0.85, 1.3),
  ('Hariyali', Color(0xFF1FA971), Color(0xFFD7F76B), 1.15, 1.05),
  ('Raat Rani', AppColors.ink, AppColors.pinkSoft, 0.95, 1.2),
  ('Lal Toofan', Color(0xFFE5484D), Colors.white, 1.4, 0.75),
];

/// index = shape * 6 + colour (the server uses the same rule)
final List<_Kite> _kites = [
  for (var s = 0; s < 3; s++)
    for (final c in _colours)
      _Kite('${c.$1} ${_shapes[s]}', c.$2, c.$3, c.$4 * const [1.0, 1.1, 0.9][s], c.$5 * const [1.0, 0.9, 1.1][s], s),
];

const _manjha = [
  ('Safed', Colors.white),
  ('Gulabi', AppColors.pink),
  ('Peela', Color(0xFFE5A800)),
  ('Neela', Color(0xFF2F6BFF)),
  ('Hara', Color(0xFF1FA971)),
  ('Kaala', Color(0xFF222222)),
];
int _myManjha = 1;

/// Line let out changes the look: more line = kite is farther (smaller) and the line sags.
void _drawLine(Canvas c, Offset from, Offset to, Color color, double width, double len) {
  final mid = Offset.lerp(from, to, 0.5)! + Offset(len * 28, len * 22);
  c.drawPath(
      Path()
        ..moveTo(from.dx, from.dy)
        ..quadraticBezierTo(mid.dx, mid.dy, to.dx, to.dy),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color);
}

double _size(double base, double len) => base * (1.35 - 0.8 * len);

void _drawKite(Canvas c, Offset p, double r, _Kite k, [double tilt = 0]) {
  c.save();
  c.translate(p.dx, p.dy);
  c.rotate(tilt);
  final top = Offset(0, -r), right = Offset(r * 0.85, 0), bottom = Offset(0, r), left = Offset(-r * 0.85, 0);
  final body = k.shape == 2
      ? (Path()
        ..moveTo(0, -r)
        ..quadraticBezierTo(r * 1.3, -r * 0.5, 0, r)
        ..quadraticBezierTo(-r * 1.3, -r * 0.5, 0, -r))
      : (Path()..addPolygon([top, right, bottom, left], true));
  if (k.shape == 1) {
    c.drawPath(
        Path()
          ..moveTo(0, r)
          ..cubicTo(r * 0.7, r * 1.4, -r * 0.7, r * 1.8, 0, r * 2.3),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = k.a);
  }
  c.drawPath(body, Paint()..color = k.a);
  c.drawPath(Path()..addPolygon([top, right, Offset.zero], true), Paint()..color = k.b);
  c.drawPath(Path()..addPolygon([bottom, left, Offset.zero], true), Paint()..color = k.b);
  final stick = Paint()
    ..color = AppColors.ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4;
  c.drawPath(body, stick);
  c.drawLine(top, bottom, stick);
  c.drawPath(Path()..moveTo(left.dx, 0)..quadraticBezierTo(0, -r * 0.55, right.dx, 0), stick);
  c.drawPath(Path()..addPolygon([bottom, Offset(r * 0.3, r * 1.4), Offset(-r * 0.3, r * 1.4)], true),
      Paint()..color = k.a);
  c.restore();
}

class _KiteIcon extends CustomPainter {
  final _Kite k;
  _KiteIcon(this.k);
  @override
  void paint(Canvas c, Size s) => _drawKite(c, Offset(s.width / 2, s.height * 0.42), s.height * 0.36, k);
  @override
  bool shouldRepaint(_KiteIcon old) => old.k != k;
}

Widget _icon(_Kite k, double size) => CustomPaint(size: Size(size, size), painter: _KiteIcon(k));

Widget _page(String title, Widget body) => Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        backgroundColor: AppColors.cream,
        foregroundColor: AppColors.ink,
      ),
      body: SafeArea(child: Padding(padding: const EdgeInsets.all(20), child: body)),
    );

Widget _button(String label, VoidCallback? onTap) => FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
          backgroundColor: AppColors.pink, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(54)),
      child: Text(label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
    );

Widget _card({required Widget child, required VoidCallback? onTap, bool selected = false}) => Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: selected ? AppColors.pink : AppColors.line, width: selected ? 2.5 : 1)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: child),
    );

/// Entry shown on the Home screen.
class PenchBanner extends StatelessWidget {
  final VoidCallback onTap;
  const PenchBanner({super.key, required this.onTap});
  @override
  Widget build(BuildContext context) => _card(
        onTap: onTap,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: _icon(_kites[0], 48),
          title: const Text('Gulabi Pench', style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800)),
          subtitle: const Text('Fly a kite and cut your rivals', style: TextStyle(color: AppColors.muted)),
          trailing: const Icon(Icons.play_circle_fill_rounded, color: AppColors.pink, size: 38),
        ),
      );
}

class PenchHomeScreen extends StatelessWidget {
  const PenchHomeScreen({super.key});
  @override
  Widget build(BuildContext context) => _page(
        'Gulabi Pench',
        Column(children: [
          Expanded(
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              Transform.rotate(angle: -0.2, child: _icon(_kites[0], 150)),
              Transform.rotate(angle: 0.25, child: _icon(_kites[2], 110)),
            ]),
          ),
          _button('Play solo',
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const _LevelScreen()))),
          const SizedBox(height: 12),
          _button(
              'Multiplayer',
              () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => _KiteScreen(0,
                          onPick: (ctx, k) => Navigator.pushReplacement(
                              ctx, MaterialPageRoute(builder: (_) => _RoomScreen(k))))))),
          TextButton(onPressed: () => _howToPlay(context), child: const Text('How to play')),
        ]),
      );
}

Future<void> _howToPlay(BuildContext context) => showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cream,
        title: const Text('How to play'),
        content: const Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: Icon(Icons.swipe_rounded), title: Text('Drag to steer'), subtitle: Text('Move your finger on the sky.')),
          ListTile(leading: Icon(Icons.arrow_upward_rounded), title: Text('Hold Kheench'), subtitle: Text('Pull hard: climb and cut faster.')),
          ListTile(leading: Icon(Icons.arrow_downward_rounded), title: Text('Hold Dheel'), subtitle: Text('Let line out: drop and guard your string.')),
          ListTile(leading: Icon(Icons.close_rounded), title: Text('Pench'), subtitle: Text('Cross a rival string until it snaps.')),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ),
    );

class _LevelScreen extends StatefulWidget {
  const _LevelScreen();
  @override
  State<_LevelScreen> createState() => _LevelScreenState();
}

class _LevelScreenState extends State<_LevelScreen> {
  int _open = 0; // highest unlocked level

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    if (mounted) setState(() => _open = p.getInt('pench_level') ?? 0);
  }

  @override
  Widget build(BuildContext context) => _page(
        'Choose a level',
        ListView(children: [
          for (var i = 0; i < _levels.length; i++)
            _card(
              onTap: i > _open
                  ? null
                  : () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => _KiteScreen(i)));
                      _load();
                    },
              child: Container(
                height: 100,
                color: _levels[i].sky.withValues(alpha: i > _open ? 0.35 : 1),
                alignment: Alignment.center,
                child: ListTile(
                  title: Text(_levels[i].name, style: const TextStyle(color: AppColors.ink, fontSize: 19, fontWeight: FontWeight.w800)),
                  subtitle: Text('Cut ${_levels[i].target} kites'),
                  trailing: Icon(i > _open ? Icons.lock_rounded : Icons.chevron_right_rounded, color: AppColors.ink),
                ),
              ),
            ),
        ]),
      );
}

class _KiteScreen extends StatefulWidget {
  final int level;
  final void Function(BuildContext, _Kite)? onPick;
  const _KiteScreen(this.level, {this.onPick});
  @override
  State<_KiteScreen> createState() => _KiteScreenState();
}

class _KiteScreenState extends State<_KiteScreen> {
  int _sel = 0;
  int _tab = -1; // -1 all, 0..2 shape, 3 favourites
  Set<String> _fav = {};

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _fav = (p.getStringList('pench_fav') ?? []).toSet());
    });
  }

  Future<void> _toggleFav() async {
    final name = _kites[_sel].name;
    setState(() => _fav.contains(name) ? _fav.remove(name) : _fav.add(name));
    final p = await SharedPreferences.getInstance();
    await p.setStringList('pench_fav', _fav.toList());
  }

  Widget _stat(String label, double v) => Row(children: [
        SizedBox(width: 60, child: Text(label)),
        Expanded(child: LinearProgressIndicator(value: v / 1.6, color: AppColors.pink, backgroundColor: AppColors.line, minHeight: 8)),
      ]);

  Widget _chip(String label, bool on, VoidCallback tap, [Color? dot]) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          avatar: dot == null ? null : CircleAvatar(backgroundColor: dot),
          selected: on,
          showCheckmark: false,
          selectedColor: AppColors.pinkSoft,
          onSelected: (_) => setState(tap),
        ),
      );

  Widget _row(List<Widget> children) =>
      SizedBox(height: 48, child: ListView(scrollDirection: Axis.horizontal, children: children));

  @override
  Widget build(BuildContext context) {
    final k = _kites[_sel];
    final shown = [
      for (var i = 0; i < _kites.length; i++)
        if (_tab == -1 || _kites[i].shape == _tab || (_tab == 3 && _fav.contains(_kites[i].name))) i
    ];
    return _page(
      'Pick your kite',
      Column(children: [
        Row(children: [
          _icon(k, 100),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(k.name, style: const TextStyle(color: AppColors.ink, fontSize: 20, fontWeight: FontWeight.w800)),
              _stat('Speed', k.speed),
              const SizedBox(height: 6),
              _stat('Cut', k.sharp),
            ]),
          ),
          IconButton(
              onPressed: _toggleFav,
              icon: Icon(_fav.contains(k.name) ? Icons.star_rounded : Icons.star_border_rounded, color: AppColors.pink)),
        ]),
        _row([
          _chip('All', _tab == -1, () => _tab = -1),
          for (var i = 0; i < 3; i++) _chip(_shapes[i], _tab == i, () => _tab = i),
          _chip('Favourites', _tab == 3, () => _tab = 3),
        ]),
        Expanded(
          child: GridView.count(crossAxisCount: 4, children: [
            for (final i in shown)
              _card(selected: i == _sel, onTap: () => setState(() => _sel = i), child: Center(child: _icon(_kites[i], 52))),
          ]),
        ),
        _row([
          for (var i = 0; i < _manjha.length; i++)
            _chip('${_manjha[i].$1} manjha', _myManjha == i, () => _myManjha = i, _manjha[i].$2),
        ]),
        const SizedBox(height: 8),
        _button('Fly', () async {
          await _howToPlay(context);
          if (!context.mounted) return;
          if (widget.onPick != null) {
            widget.onPick!(context, k);
            return;
          }
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => _GameScreen(widget.level, k)));
        }),
      ]),
    );
  }
}

/// Opens Pench for a LIVE match: both teams fly in the same sky.
Future<void> openMatchPench(BuildContext context, String matchId) => Navigator.push(
    context,
    MaterialPageRoute(
        builder: (_) => _KiteScreen(0,
            onPick: (ctx, k) => Navigator.pushReplacement(
                ctx, MaterialPageRoute(builder: (_) => _RoomScreen(k, matchId: matchId))))));

/// Opens a room from an invite notification: pick a kite, then join by itself.
Future<void> openPenchInvite(BuildContext context, String code) => Navigator.push(
    context,
    MaterialPageRoute(
        builder: (_) => _KiteScreen(0,
            onPick: (ctx, k) => Navigator.pushReplacement(
                ctx, MaterialPageRoute(builder: (_) => _RoomScreen(k, joinCode: code))))));

/// Positions are fractions of the screen (0..1).
class _Flyer {
  Offset pos, target;
  final Offset anchor;
  final _Kite kite;
  double hp = 1;
  double len = 0.45; // line let out, 0 short .. 1 long
  Color line = AppColors.inkSoft;
  _Flyer(this.pos, this.anchor, this.kite) : target = pos;
}

bool _crosses(Offset a, Offset b, Offset c, Offset d) {
  double side(Offset p, Offset q, Offset r) => (q.dx - p.dx) * (r.dy - p.dy) - (q.dy - p.dy) * (r.dx - p.dx);
  return side(a, b, c) * side(a, b, d) < 0 && side(c, d, a) * side(c, d, b) < 0;
}

class _GameScreen extends StatefulWidget {
  final int level;
  final _Kite kite;
  const _GameScreen(this.level, this.kite);
  @override
  State<_GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<_GameScreen> with SingleTickerProviderStateMixin {
  final _rng = math.Random();
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  late _Flyer _me;
  final List<_Flyer> _bots = [];
  final List<_Flyer> _fallen = [];
  int _cuts = 0, _lives = 3;
  bool _pull = false, _loose = false;
  double _time = 0, _safe = 1.5; // seconds of protection after a start

  _Level get _level => _levels[widget.level];
  bool get _won => _cuts >= _level.target;
  bool get _over => _won || _lives <= 0;

  Offset _spot() => Offset(0.1 + _rng.nextDouble() * 0.8, 0.12 + _rng.nextDouble() * 0.4);
  _Flyer _newMe() => _Flyer(const Offset(0.5, 0.55), const Offset(0.5, 1.0), widget.kite)..line = _manjha[_myManjha].$2;
  _Flyer _newBot() => _Flyer(_spot(), Offset(_rng.nextDouble(), 0.9), _kites[_rng.nextInt(_kites.length)]);

  @override
  void initState() {
    super.initState();
    _reset();
    _ticker = createTicker(_tick)..start();
  }

  void _reset() {
    _me = _newMe();
    _bots
      ..clear()
      ..addAll(List.generate(_level.bots, (_) => _newBot()));
    _fallen.clear();
    _cuts = 0;
    _lives = 3;
    _safe = 1.5;
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  Offset _clamp(Offset o) => Offset(o.dx.clamp(0.06, 0.94), o.dy.clamp(0.08, 0.72));

  void _tick(Duration now) {
    final dt = math.min((now - _last).inMicroseconds / 1e6, 0.05);
    _last = now;
    if (_over) return;
    setState(() {
      _time += dt;
      _safe -= dt;
      for (final f in _fallen) {
        f.pos += Offset(math.sin(_time * 4) * 0.1 * dt, 0.25 * dt);
      }
      _fallen.removeWhere((f) => f.pos.dy > 1.1);

      final wind = Offset(math.sin(_time * 0.7) * 0.03, math.cos(_time * 1.3) * 0.015);
      // Kheench: line comes in, kite shoots up. Dheel: line goes out, kite drifts far.
      _me.len = (_me.len + (_loose ? 0.5 : (_pull ? -0.6 : 0)) * dt).clamp(0.0, 1.0);
      final lift = _pull ? const Offset(0, -0.34) : (_loose ? Offset(math.sin(_time * 1.6) * 0.16, 0.13) : Offset.zero);
      final steer = (_me.target - _me.pos) * (2.2 * widget.kite.speed);
      _me.pos = _clamp(_me.pos + (steer + wind + lift) * dt);
      if (_pull || _loose) _me.target = Offset(_me.target.dx, _me.pos.dy);

      for (var i = 0; i < _bots.length; i++) {
        final b = _bots[i];
        if (_rng.nextDouble() < dt * 0.6) b.target = _spot();
        b.pos = _clamp(b.pos + ((b.target - b.pos) * 0.8 + wind) * dt);
        if (_safe > 0 || !_crosses(_me.anchor, _me.pos, b.anchor, b.pos)) continue;
        b.hp -= dt * widget.kite.sharp * (_pull ? 0.9 : (_loose ? 0.45 : 0.3));
        _me.hp -= dt * _level.power * (_loose ? 0.35 : 1);
        if (b.hp <= 0) {
          _fallen.add(b);
          _bots[i] = _newBot();
          _cuts++;
          if (_won) _unlock();
        } else if (_me.hp <= 0) {
          _fallen.add(_me);
          _lives--;
          _me = _newMe();
          _safe = 1.5;
        }
      }
    });
  }

  Future<void> _unlock() async {
    final p = await SharedPreferences.getInstance();
    final next = widget.level + 1;
    if (next > (p.getInt('pench_level') ?? 0)) await p.setInt('pench_level', next);
  }

  Widget _hold(String label, void Function(bool) set) => Expanded(
        child: Listener(
          onPointerDown: (_) => set(true),
          onPointerUp: (_) => set(false),
          onPointerCancel: (_) => set(false),
          child: Container(
            height: 72,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(gradient: AppColors.gradient, borderRadius: BorderRadius.circular(22)),
            child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(builder: (_, box) {
        void steer(Offset p) => _me.target = _clamp(Offset(p.dx / box.maxWidth, p.dy / box.maxHeight));
        return Stack(children: [
          Positioned.fill(
            child: GestureDetector(
              onTapDown: (d) => steer(d.localPosition),
              onPanUpdate: (d) => steer(d.localPosition),
              child: CustomPaint(painter: _SkyPainter(_level.sky, _me, _bots, _fallen, _time)),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                Row(children: [
                  IconButton.filledTonal(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded)),
                  const Spacer(),
                  Chip(label: Text('Cuts $_cuts / ${_level.target}   ♥ $_lives')),
                ]),
                LinearProgressIndicator(value: _me.hp.clamp(0.0, 1.0), color: AppColors.pink, backgroundColor: Colors.white, minHeight: 7),
                Text('Line ${(20 + _me.len * 80).round()} m${_pull ? '  ▲ Kheench' : (_loose ? '  ▼ Dheel' : '')}',
                    style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800)),
                const Spacer(),
                if (_over) ...[
                  Text(_won ? 'Kai po che! You won' : 'Your kite was cut',
                      style: const TextStyle(color: AppColors.ink, fontSize: 26, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  _button('Play again', () => setState(_reset)),
                ] else
                  Row(children: [_hold('Dheel', (v) => _loose = v), _hold('Kheench', (v) => _pull = v)]),
              ]),
            ),
          ),
        ]);
      }),
    );
  }
}

class _SkyPainter extends CustomPainter {
  final Color sky;
  final _Flyer me;
  final List<_Flyer> bots, fallen;
  final double time;
  _SkyPainter(this.sky, this.me, this.bots, this.fallen, this.time);

  @override
  void paint(Canvas c, Size s) {
    final all = Offset.zero & s;
    c.drawRect(all, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [sky, AppColors.lavender]).createShader(all));
    // rooftops
    final w = s.width / 7;
    for (var i = 0; i < 7; i++) {
      final h = s.height * (0.14 + (i * 37 % 5) * 0.018);
      c.drawRect(Rect.fromLTWH(i * w, s.height - h, w - 3, h), Paint()..color = i.isEven ? AppColors.inkSoft : AppColors.pinkSoft);
    }
    Offset at(Offset f) => Offset(f.dx * s.width, f.dy * s.height);
    for (final f in [...bots, me]) {
      final mine = identical(f, me);
      _drawLine(c, at(f.anchor), at(f.pos), f.line, mine ? 2.8 : 1.5, f.len);
      _drawKite(c, at(f.pos), _size(mine ? 34 : 26, f.len), f.kite, math.sin(time * 3 + f.anchor.dx * 9) * 0.15);
    }
    for (final f in fallen) {
      _drawKite(c, at(f.pos), 24, f.kite, time * 3);
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) => true;
}
