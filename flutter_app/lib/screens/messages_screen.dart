import 'dart:async';
import 'package:flutter/material.dart';
import '../services/hub_service.dart';
import '../widgets/hub_widgets.dart';

/// Menu > Direct Messages: conversation list + start a new chat
class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});
  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await HubService.conversations();
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res['success'] == true) {
        _error = null;
        _items = HubService.asList(res['conversations']);
      } else {
        _error = (res['message'] ?? 'Could not load messages').toString();
      }
    });
  }

  Future<void> _open(String id, String name) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(userId: id, name: name)));
    if (mounted) _load();
  }

  Future<void> _newChat() async {
    final p = await Navigator.push<Map<String, String>>(context, MaterialPageRoute(builder: (_) => const _PeopleScreen()));
    if (p != null && mounted) _open(p['id']!, p['name']!);
  }

  @override
  Widget build(BuildContext context) {
    return HubScaffold(
      title: 'Direct Messages',
      subtitle: 'Chat with players and captains',
      fab: FloatingActionButton.extended(
        backgroundColor: Hub.pink,
        onPressed: _newChat,
        icon: const Icon(Icons.edit_rounded, color: Colors.white),
        label: const Text('New chat', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
      ),
      body: HubState(
        loading: _loading,
        error: _error,
        empty: _items.isEmpty,
        emptyText: 'No chats yet. Tap "New chat" to message a player.',
        emptyIcon: Icons.chat_bubble_outline_rounded,
        onRetry: _load,
        child: RefreshIndicator(
          color: Hub.pink,
          onRefresh: _load,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            itemCount: _items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final c = _items[i];
              final name = (c['name'] ?? 'Player').toString();
              final unread = (c['unread'] as num?)?.toInt() ?? 0;
              return GestureDetector(
                onTap: () => _open((c['userId'] ?? '').toString(), name),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: Hub.card(),
                  child: Row(children: [
                    _avatar(name),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        const SizedBox(height: 2),
                        Text('${c['lastFromMe'] == true ? 'You: ' : ''}${c['lastText'] ?? ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: unread > 0 ? Hub.dark : Hub.grey, fontSize: 13, fontWeight: unread > 0 ? FontWeight.w700 : FontWeight.w500)),
                      ]),
                    ),
                    const SizedBox(width: 8),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(Hub.dateTime(c['lastAt']), style: const TextStyle(color: Hub.grey, fontSize: 10.5)),
                      const SizedBox(height: 4),
                      if (unread > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(color: Hub.pink, borderRadius: BorderRadius.circular(10)),
                          child: Text('$unread', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
                        ),
                    ]),
                  ]),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

Widget _avatar(String name, {double size = 46}) {
  final l = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
  return Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: [Hub.pink, Hub.purple]),
      borderRadius: BorderRadius.circular(size * 0.32),
    ),
    child: Text(l, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: size * 0.4)),
  );
}

/// Search players (min 2 letters) - teammates are shown first when the box is empty
class _PeopleScreen extends StatefulWidget {
  const _PeopleScreen();
  @override
  State<_PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends State<_PeopleScreen> {
  final _ctl = TextEditingController();
  Timer? _deb;
  bool _loading = true;
  List<Map<String, dynamic>> _people = [];

  @override
  void initState() {
    super.initState();
    _search('');
  }

  @override
  void dispose() {
    _deb?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  Future<void> _search(String q) async {
    setState(() => _loading = true);
    final res = await HubService.people(q.trim());
    if (!mounted) return;
    setState(() {
      _loading = false;
      _people = HubService.asList(res['people']);
    });
  }

  @override
  Widget build(BuildContext context) {
    return HubScaffold(
      title: 'New chat',
      subtitle: 'Search a player by name',
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            controller: _ctl,
            onChanged: (v) {
              _deb?.cancel();
              _deb = Timer(const Duration(milliseconds: 400), () => _search(v));
            },
            decoration: Hub.field('Player name', hint: 'type at least 2 letters', icon: Icons.search_rounded),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: Hub.pink))
              : _people.isEmpty
                  ? const Center(child: Text('No players found', style: TextStyle(color: Hub.grey)))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: _people.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final p = _people[i];
                        final name = (p['name'] ?? 'Player').toString();
                        return GestureDetector(
                          onTap: () => Navigator.pop(context, {'id': (p['id'] ?? '').toString(), 'name': name}),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: Hub.card(r: 14),
                            child: Row(children: [
                              _avatar(name, size: 40),
                              const SizedBox(width: 12),
                              Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w700))),
                              const Icon(Icons.chevron_right_rounded, color: Hub.grey),
                            ]),
                          ),
                        );
                      },
                    ),
        ),
      ]),
    );
  }
}

/// One-to-one chat (refreshes every few seconds while open)
class ChatScreen extends StatefulWidget {
  final String userId;
  final String name;
  const ChatScreen({super.key, required this.userId, required this.name});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _ctl = TextEditingController();
  Timer? _timer;
  bool _loading = true;
  bool _sending = false;
  String? _error;
  List<Map<String, dynamic>> _msgs = [];

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 6), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    final res = await HubService.thread(widget.userId);
    if (!mounted) return;
    if (res['success'] == true) {
      setState(() {
        _loading = false;
        _error = null;
        _msgs = HubService.asList(res['messages']);
      });
    } else if (!silent) {
      setState(() {
        _loading = false;
        _error = (res['message'] ?? 'Could not load chat').toString();
      });
    }
  }

  Future<void> _send() async {
    final text = _ctl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final res = await HubService.send(widget.userId, text);
    if (!mounted) return;
    setState(() => _sending = false);
    if (res['success'] == true) {
      _ctl.clear();
      _load(silent: true);
    } else {
      Hub.toast(context, (res['message'] ?? 'Could not send').toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _msgs.reversed.toList();
    return HubScaffold(
      title: widget.name,
      subtitle: 'Direct message',
      body: Column(children: [
        Expanded(
          child: HubState(
            loading: _loading,
            error: _error,
            empty: list.isEmpty,
            emptyText: 'Say hi 👋',
            emptyIcon: Icons.waving_hand_rounded,
            onRetry: _load,
            child: ListView.builder(
              reverse: true,
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final m = list[i];
                final mine = m['mine'] == true;
                return Align(
                  alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.74),
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                    decoration: BoxDecoration(
                      gradient: mine ? const LinearGradient(colors: [Hub.pink, Hub.purple]) : null,
                      color: mine ? null : Colors.white,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(16),
                        topRight: const Radius.circular(16),
                        bottomLeft: Radius.circular(mine ? 16 : 4),
                        bottomRight: Radius.circular(mine ? 4 : 16),
                      ),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text((m['text'] ?? '').toString(), style: TextStyle(color: mine ? Colors.white : Hub.dark, fontSize: 14.5)),
                      const SizedBox(height: 3),
                      Text(Hub.dateTime(m['createdAt']), style: TextStyle(color: mine ? Colors.white70 : Hub.grey, fontSize: 9.5)),
                    ]),
                  ),
                );
              },
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _ctl,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 1000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: Hub.field('Message').copyWith(counterText: ''),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _send,
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Hub.pink, Hub.purple])),
                  child: _sending
                      ? const Padding(padding: EdgeInsets.all(13), child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                      : const Icon(Icons.send_rounded, color: Colors.white, size: 21),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
