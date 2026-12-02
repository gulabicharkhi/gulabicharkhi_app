import 'dart:async';
import 'package:flutter/material.dart';
import '../services/battle_service.dart';

/// Live match chat: open to everyone (captains, players of both teams, other teams, viewers) in one room.
/// New messages are fetched every ~2 seconds while the sheet is open.
Future<void> showMatchChat(BuildContext context, String matchId, {VoidCallback? onClosed}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => MatchChatSheet(matchId: matchId),
  );
  onClosed?.call();
}

class MatchChatSheet extends StatefulWidget {
  final String matchId;
  const MatchChatSheet({super.key, required this.matchId});

  @override
  State<MatchChatSheet> createState() => _MatchChatSheetState();
}

class _MatchChatSheetState extends State<MatchChatSheet> {
  static const _pink = Color(0xFFE93D95);
  static const _purple = Color(0xFFA64CF5);

  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<Map<String, dynamic>> _msgs = [];
  Timer? _timer;
  bool _loading = true;
  bool _polling = false;
  bool _sending = false;
  bool _canSend = true;
  String? _error;
  int _tmp = 0;

  @override
  void initState() {
    super.initState();
    _poll();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _poll());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String get _lastId {
    for (int i = _msgs.length - 1; i >= 0; i--) {
      if (_msgs[i]['pending'] != true) return (_msgs[i]['id'] ?? '').toString();
    }
    return '';
  }

  bool get _nearBottom => !_scroll.hasClients || _scroll.position.maxScrollExtent - _scroll.offset < 140;

  void _toBottom({bool force = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      if (force || _nearBottom) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _poll() async {
    if (_polling || !mounted) return;
    _polling = true;
    final firstLoad = _lastId.isEmpty && _loading;
    final res = await BattleService.chat(widget.matchId, after: _lastId);
    _polling = false;
    if (!mounted) return;
    if (res['success'] != true) {
      if (firstLoad || _msgs.isEmpty) {
        setState(() {
          _loading = false;
          _error = (res['message'] ?? 'Could not load the chat').toString();
        });
      }
      return;
    }
    final incoming = BattleService.asList(res['messages']);
    final stick = _nearBottom;
    setState(() {
      _loading = false;
      _error = null;
      _canSend = res['canSend'] != false;
      for (final m in incoming) {
        final id = (m['id'] ?? '').toString();
        if (_msgs.any((x) => (x['id'] ?? '').toString() == id)) continue;
        // my own message that is still shown as "sending" -> replaced by the real one
        if (m['mine'] == true) {
          final i = _msgs.indexWhere((x) => x['pending'] == true && x['text'] == m['text']);
          if (i >= 0) {
            _msgs[i] = m;
            continue;
          }
        }
        _msgs.add(m);
      }
    });
    if (incoming.isNotEmpty) _toBottom(force: stick || firstLoad);
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending || !_canSend) return;
    _input.clear();
    final tmpId = 'tmp${_tmp++}';
    setState(() {
      _sending = true;
      _msgs.add({'id': tmpId, 'text': text, 'mine': true, 'pending': true, 'name': 'You', 'createdAt': DateTime.now().toIso8601String()});
    });
    _toBottom(force: true);
    final res = await BattleService.sendChat(widget.matchId, text);
    if (!mounted) return;
    setState(() {
      _sending = false;
      final i = _msgs.indexWhere((x) => x['id'] == tmpId);
      if (res['success'] == true) {
        final real = BattleService.asMap(res['message']);
        if (i >= 0 && real != null) {
          final realId = (real['id'] ?? '').toString();
          // the poll may already have added the real message
          if (_msgs.any((x) => (x['id'] ?? '').toString() == realId)) {
            _msgs.removeAt(i);
          } else {
            _msgs[i] = real;
          }
        }
      } else if (i >= 0) {
        _msgs.removeAt(i);
        _input.text = text;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text((res['message'] ?? 'Message not sent').toString()),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ));
      }
    });
  }

  String _time(dynamic iso) {
    final d = DateTime.tryParse((iso ?? '').toString())?.toLocal();
    if (d == null) return '';
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour >= 12 ? 'PM' : 'AM'}';
  }

  @override
  Widget build(BuildContext context) {
    final kb = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: kb),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.78,
        decoration: const BoxDecoration(
          color: Color(0xFFFDEBF4),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(children: [
          // header
          Container(
            padding: const EdgeInsets.fromLTRB(18, 10, 10, 12),
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [_pink, _purple]),
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(color: Colors.white54, borderRadius: BorderRadius.circular(2)),
              ),
              Row(children: [
                const Icon(Icons.forum_rounded, color: Colors.white, size: 22),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Match chat',
                        style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
                    Text('Everyone can chat · live',
                        style: TextStyle(color: Colors.white70, fontSize: 11.5)),
                  ]),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ]),
            ]),
          ),
          Expanded(child: _body()),
          _composer(),
        ]),
      ),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator(color: _pink));
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.lock_outline_rounded, size: 46, color: Color(0xFFCCB5C8)),
            const SizedBox(height: 10),
            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF7A6A78))),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () {
                setState(() {
                  _loading = true;
                  _error = null;
                });
                _poll();
              },
              style: OutlinedButton.styleFrom(foregroundColor: _pink, side: const BorderSide(color: _pink)),
              child: const Text('Retry'),
            ),
          ]),
        ),
      );
    }
    if (_msgs.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.chat_bubble_outline_rounded, size: 52, color: Color(0xFFDDB8D0)),
            SizedBox(height: 10),
            Text('No messages yet', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF7A6A78))),
            SizedBox(height: 4),
            Text('Say hi to the other team or plan with your own - everyone in this match sees it.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: Color(0xFF9E8C9B))),
          ]),
        ),
      );
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      itemCount: _msgs.length,
      itemBuilder: (_, i) => _bubble(i),
    );
  }

  Widget _bubble(int i) {
    final m = _msgs[i];
    final mine = m['mine'] == true;
    final pending = m['pending'] == true;
    final prev = i > 0 ? _msgs[i - 1] : null;
    final sameSender = prev != null && prev['userId'] == m['userId'] && prev['mine'] == m['mine'];
    final name = (m['name'] ?? '').toString();
    final tag = (m['teamTag'] ?? '').toString();
    final cap = m['isCaptain'] == true;
    final sideColor = m['side'] == 'opponent' ? _purple : (m['side'] == 'viewer' ? const Color(0xFF6B7280) : _pink);

    return Padding(
      padding: EdgeInsets.only(top: sameSender ? 3 : 10),
      child: Column(
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (!mine && !sameSender)
            Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 3),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(name, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: sideColor)),
                if (tag.isNotEmpty) ...[
                  const SizedBox(width: 5),
                  Text('[${tag.toUpperCase()}]',
                      style: const TextStyle(fontSize: 10.5, color: Color(0xFF9E8C9B), fontWeight: FontWeight.w700)),
                ],
                if (cap) ...[
                  const SizedBox(width: 5),
                  const Icon(Icons.shield_rounded, size: 12, color: Color(0xFFB45309)),
                  const Text(' Captain',
                      style: TextStyle(fontSize: 10.5, color: Color(0xFFB45309), fontWeight: FontWeight.w800)),
                ],
              ]),
            ),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.76),
            child: Container(
              padding: const EdgeInsets.fromLTRB(13, 9, 13, 6),
              decoration: BoxDecoration(
                gradient: mine ? const LinearGradient(colors: [_pink, _purple]) : null,
                color: mine ? null : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(mine ? 18 : 5),
                  bottomRight: Radius.circular(mine ? 5 : 18),
                ),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 6, offset: const Offset(0, 2))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text((m['text'] ?? '').toString(),
                        style: TextStyle(
                            fontSize: 14.5,
                            height: 1.3,
                            color: mine ? Colors.white : const Color(0xFF1A1A1A))),
                  ),
                  const SizedBox(height: 3),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(pending ? 'sending…' : _time(m['createdAt']),
                        style: TextStyle(fontSize: 10, color: mine ? Colors.white70 : const Color(0xFF9E8C9B))),
                  ]),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _composer() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, -2))],
        ),
        child: _canSend
            ? Row(children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 500,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: InputDecoration(
                      hintText: 'Message the match…',
                      counterText: '',
                      filled: true,
                      fillColor: const Color(0xFFF8F3F8),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _send,
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: [_pink, _purple]),
                    ),
                    child: const Icon(Icons.send_rounded, color: Colors.white, size: 21),
                  ),
                ),
              ])
            : const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Center(
                  child: Text('This match has ended - chat is closed',
                      style: TextStyle(color: Color(0xFF9E8C9B), fontWeight: FontWeight.w700, fontSize: 13)),
                ),
              ),
      ),
    );
  }
}
