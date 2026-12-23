part of 'pench_screen.dart';

class _RoomScreen extends StatefulWidget {
  final _Kite kite;
  final String? matchId, joinCode;
  const _RoomScreen(this.kite, {this.matchId, this.joinCode});
  @override
  State<_RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<_RoomScreen> with SingleTickerProviderStateMixin {
  final _code = TextEditingController();
  final Map<String, _Flyer> _flyers = {};
  late final Ticker _ticker;
  Map<String, dynamic>? _room;
  String? _error;
  Offset _aim = const Offset(0.5, 0.4);
  bool _pull = false, _loose = false, _busy = false;
  double _time = 0;
  Timer? _poll;
  // tells the server apart two phones that use the same login
  final String _device = '${DateTime.now().microsecondsSinceEpoch}';

  @override
  void initState() {
    super.initState();
    // glide towards the server positions between two updates
    _ticker = createTicker((d) {
      if (_room == null || _room!['status'] == 'waiting') return;
      setState(() {
        _time = d.inMilliseconds / 1000;
        for (final f in _flyers.values) {
          f.pos = Offset.lerp(f.pos, f.target, 0.25)!;
        }
      });
    })..start();
    if (widget.matchId != null) _enter('');
    if (widget.joinCode != null) _enter('/${widget.joinCode}/join');
  }

  @override
  void dispose() {
    _poll?.cancel();
    if (_room != null) _post('/${_room!['code']}/leave');
    _ticker.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>?> _post(String path, [Map<String, dynamic> body = const {}]) async {
    try {
      final token = await AuthService.getToken();
      final res = await http
          .post(Uri.parse('${AuthService.baseUrl}/pench/rooms$path'),
              headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
              body: jsonEncode(body))
          .timeout(const Duration(seconds: 6));
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (data['success'] == true) return data;
      if (data['message'] == 'Route not found') {
        data['message'] = 'The server is not updated yet. Deploy pench.js and server.js, then try again.';
      }
      if (mounted && (path.endsWith('/bout') || path.endsWith('/join'))) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${data['message']}')));
      } else if (mounted) {
        setState(() {
          _error = data['message']?.toString();
          if (path.endsWith('/sync') && res.statusCode == 404) {
            _room = null;
            _poll?.cancel();
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not reach the server.');
    }
    return null;
  }

  void _apply(Map<String, dynamic> data) {
    if (!mounted) return;
    final kiteOf = <String, _Flyer>{};
    for (final p in data['players'] as List) {
      final id = p['id'] as String;
      final pos = Offset((p['x'] as num).toDouble(), (p['y'] as num).toDouble());
      final anchor = Offset((p['ax'] as num).toDouble(), 0.9);
      final old = _flyers[id];
      final f = old != null && old.anchor == anchor ? old : _Flyer(pos, anchor, _kites[p['kite'] as int]);
      f.target = pos;
      f.hp = (p['hp'] as num).toDouble();
      f.len = (p['len'] as num).toDouble();
      f.line = _manjha[p['manjha'] as int].$2;
      kiteOf[id] = f;
    }
    setState(() {
      _flyers
        ..clear()
        ..addAll(kiteOf);
      _room = data;
      _error = null;
    });
  }

  Future<void> _enter(String path) async {
    if (_busy) return;
    setState(() => _busy = true);
    final user = await AuthService.getCurrentUser();
    final data = await _post(path, {
      'name': (user?['playerName'] ?? user?['name'] ?? 'Player').toString(),
      'kite': _kites.indexOf(widget.kite),
      'manjha': _myManjha,
      'matchId': widget.matchId,
      'device': _device,
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (data == null) return;
    _apply(data);
    _poll?.cancel();
    _sync();
  }

  // one request at a time, so a slow network never piles them up
  Future<void> _sync() async {
    if (!mounted || _room == null) return;
    final data = await _post('/${_room!['code']}/sync',
        {'x': _aim.dx, 'y': _aim.dy, 'pull': _pull, 'loose': _loose});
    if (!mounted || _room == null) return;
    if (data != null) {
      _apply(data);
      // while pulling or releasing, keep the height the server reports
      final me = _flyers[data['me']];
      if (me != null && (_pull || _loose)) _aim = Offset(_aim.dx, me.target.dy);
    }
    _poll = Timer(const Duration(milliseconds: 100), _sync);
  }

  // the room screen stays open underneath, so the room stays alive while inviting
  void _share() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        builder: (_) => _InviteSheet((path, body) => _post('/${_room!['code']}$path', body)),
      );

  Future<void> _start() async {
    final data = await _post('/${_room!['code']}/start');
    if (data != null) _apply(data);
  }

  String? _a, _b; // captain's picks: one per team

  Widget _teams(Map<String, dynamic> room) {
    final players = (room['players'] as List).cast<Map<String, dynamic>>();
    final captain = players.any((p) => p['id'] == room['me'] && p['captain'] == true);
    final ids = players.map((p) => p['id']).toSet();
    if (!ids.contains(_a)) _a = null;
    if (!ids.contains(_b)) _b = null;

    Widget team(String side, String? picked, void Function(String) pick) {
      final list = players.where((p) => p['side'] == side).toList();
      return Expanded(
        child: Column(children: [
          Text(list.isEmpty ? 'Other team' : '${list.first['team']}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800)),
          Expanded(
            child: ListView(children: [
              if (list.isEmpty) const Text('No player has joined yet.', textAlign: TextAlign.center),
              for (final p in list)
                _card(
                  selected: picked == p['id'],
                  onTap: captain ? () => setState(() => pick(p['id'] as String)) : null,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(children: [
                      _icon(_kites[p['kite'] as int], 46),
                      Text('${p['name']}${p['captain'] == true ? ' (C)' : ''}', textAlign: TextAlign.center),
                      Text('Won ${p['score']}  •  Lost ${p['lost'] ?? 0}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                    ]),
                  ),
                ),
            ]),
          ),
        ]),
      );
    }

    return _page(
      'Choose the bout',
      Column(children: [
        _scoreLine(room),
        if (room['status'] == 'over')
          Text('${room['winner']} won the last bout',
              style: const TextStyle(color: AppColors.pink, fontSize: 18, fontWeight: FontWeight.w800)),
        Text(captain ? 'Tap one player from each team.' : 'Your captain will choose who flies.'),
        const Text('Only players who have opened this screen are listed.',
            style: TextStyle(color: AppColors.muted, fontSize: 12)),
        const SizedBox(height: 10),
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            team('challenger', _a, (id) => _a = id),
            const Padding(padding: EdgeInsets.all(8), child: Text('VS')),
            team('opponent', _b, (id) => _b = id),
          ]),
        ),
        _errorText(),
        if (captain)
          _button(
              'Start bout',
              _a == null || _b == null
                  ? null
                  : () async {
                      final data = await _post('/${room['code']}/bout', {'a': _a, 'b': _b});
                      if (data != null) _apply(data);
                    }),
      ]),
    );
  }

  // "Team A 3 - 1 Team B", from the saved match
  Widget _scoreLine(Map<String, dynamic> room) {
    final s = room['score'] as Map<String, dynamic>?;
    if (s == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text('${s['challengerTeam']}  ${s['challenger']} - ${s['opponent']}  ${s['opponentTeam']}',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.ink, fontSize: 18, fontWeight: FontWeight.w800)),
    );
  }

  Widget _errorText() => Text(_error ?? '', style: const TextStyle(color: AppColors.error));

  @override
  Widget build(BuildContext context) {
    final room = _room;
    if (room == null && widget.matchId != null) {
      return _page(
          'Match sky',
          Column(children: [
            _errorText(),
            _button('Try again', _busy ? null : () => _enter('')),
          ]));
    }
    if (room == null) {
      return _page(
        'Multiplayer',
        ListView(children: [
          const Text('1. One player taps Create room and gets a 4 digit code.\n'
              '2. Friends type that code below and tap Join room.\n'
              '3. When 2 to 8 players are in, the host taps Start match.\n'
              'First to 5 cuts wins.'),
          const Text('Every player needs their own account.'),
          const SizedBox(height: 20),
          _button('Create room', _busy ? null : () => _enter('')),
          const SizedBox(height: 28),
          TextField(
            controller: _code,
            keyboardType: TextInputType.number,
            maxLength: 4,
            decoration: const InputDecoration(labelText: 'Room code'),
          ),
          _button('Join room', _busy ? null : () {
            final c = _code.text.trim();
            if (RegExp(r'^\d{4}$').hasMatch(c)) {
              _enter('/$c/join');
            } else {
              setState(() => _error = 'Enter the 4 digit room code.');
            }
          }),
          _errorText(),
        ]),
      );
    }
    if (widget.matchId != null && room['status'] != 'playing') return _teams(room);
    final players = room['players'] as List;
    final scores = players.map((p) => '${p['name']}: won ${p['score']}, lost ${p['lost'] ?? 0}').join('\n');
    if (room['status'] == 'waiting') {
      return _page(
        'Room ${room['code']}',
        Column(children: [
          SelectableText('${room['code']}',
              style: const TextStyle(color: AppColors.pink, fontSize: 48, fontWeight: FontWeight.w800)),
          const Text('Share this code with your friends (2 to 8 players).'),
          TextButton.icon(
            onPressed: _share,
            icon: const Icon(Icons.share_rounded),
            label: const Text('Share with players'),
          ),
          Expanded(
            child: ListView(children: [
              for (final p in players)
                ListTile(leading: _icon(_kites[p['kite'] as int], 40), title: Text('${p['name']}')),
            ]),
          ),
          _errorText(),
          if (room['host'] == true)
            _button('Start match', players.length < 2 ? null : _start)
          else
            const Text('Waiting for the host to start...'),
        ]),
      );
    }

    // in a match only the two chosen players are in the sky, everyone else watches
    final match = widget.matchId != null;
    final bout = (room['bout'] as List).cast<String>();
    final inSky = _flyers.entries.where((e) => !match || bout.contains(e.key)).map((e) => e.value).toList();
    final flying = !match || bout.contains(room['me']);
    final me = flying ? _flyers[room['me']]! : inSky.first;
    final over = room['status'] == 'over';
    final names = players.where((p) => bout.contains(p['id'])).map((p) => '${p['name']}').join('  vs  ');
    Widget hold(String label, void Function(bool) set) => Expanded(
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
    return Scaffold(
      body: LayoutBuilder(builder: (_, box) {
        void steer(Offset p) => _aim = Offset((p.dx / box.maxWidth).clamp(0.06, 0.94), (p.dy / box.maxHeight).clamp(0.08, 0.72));
        return Stack(children: [
          Positioned.fill(
            child: GestureDetector(
              onTapDown: (d) => steer(d.localPosition),
              onPanUpdate: (d) => steer(d.localPosition),
              child: CustomPaint(
                  painter: _SkyPainter(const Color(0xFFFFD6E8), me,
                      inSky.where((f) => f != me).toList(), const [], _time)),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                Row(children: [
                  IconButton.filledTonal(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(match ? names : scores, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700))),
                ]),
                LinearProgressIndicator(value: me.hp.clamp(0.0, 1.0), color: AppColors.pink, backgroundColor: Colors.white, minHeight: 7),
                if (match) _scoreLine(room),
                _errorText(),
                const Spacer(),
                if (over) ...[
                  Text('${room['winner']} wins!',
                      style: const TextStyle(color: AppColors.ink, fontSize: 26, fontWeight: FontWeight.w800)),
                  if (!match) Text(scores, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  if (room['host'] == true) _button('Play again', _start),
                ] else if (!flying)
                  const Text('You are watching this bout', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800))
                else
                  Row(children: [hold('Dheel', (v) => _loose = v), hold('Kheench', (v) => _pull = v)]),
              ]),
            ),
          ),
        ]);
      }),
    );
  }
}

class _InviteSheet extends StatefulWidget {
  final Future<Map<String, dynamic>?> Function(String path, Map<String, dynamic> body) post;
  const _InviteSheet(this.post);
  @override
  State<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<_InviteSheet> {
  List<Map<String, dynamic>> _users = [];
  final Set<String> _sent = {};
  bool _loading = true;
  String _note = '';
  Timer? _wait;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load('');
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  Future<void> _load(String q) async {
    _query = q;
    final data = await widget.post('/players', {'q': q});
    if (!mounted || q != _query) return; // an older search answered late
    setState(() {
      _loading = false;
      _note = data == null ? 'Could not load players. Close and try again.' : '';
      _users = data == null ? [] : (data['users'] as List).cast<Map<String, dynamic>>();
    });
  }

  Future<void> _invite(String id) async {
    setState(() => _sent.add(id));
    final data = await widget.post('/invite', {'userId': id});
    if (!mounted || data != null) return;
    setState(() {
      _sent.remove(id);
      _note = 'Invite not sent. Please try again.';
    });
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.6,
          child: Column(children: [
            TextField(
              decoration: const InputDecoration(labelText: 'Search player by name', prefixIcon: Icon(Icons.search)),
              onChanged: (v) {
                _wait?.cancel();
                _wait = Timer(const Duration(milliseconds: 400), () => _load(v.trim()));
              },
            ),
            if (_note.isNotEmpty) Text(_note, style: const TextStyle(color: AppColors.error)),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _users.isEmpty
                      ? const Center(child: Text('No player found.'))
                      : ListView(children: [
                          for (final u in _users)
                            ListTile(
                              title: Text('${u['name']}'),
                              subtitle: Text('${u['city']}'),
                              trailing: FilledButton(
                                onPressed: _sent.contains(u['id']) ? null : () => _invite(u['id'] as String),
                                child: Text(_sent.contains(u['id']) ? 'Sent' : 'Share'),
                              ),
                            ),
                        ]),
            ),
          ]),
        ),
      );
}
