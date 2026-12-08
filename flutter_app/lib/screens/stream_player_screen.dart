import 'dart:async';
import 'package:flutter/material.dart' hide Image;
import '../utils/dark_mode.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import '../services/hub_service.dart';
import '../widgets/hub_widgets.dart';
import '../utils/app_theme.dart';

// ═══════════════════════════════════════════════════════════════════════════
// Live stream viewer (Menu > Streaming > Watch)
//   • In-app player for direct links (.m3u8 HLS / .mp4 / .webm / .mov) with play, mute, fullscreen
//   • YouTube / Facebook / other page links -> preview card + open / copy link
//   • Live chat + live viewer count (polling every 3 sec)
//   • Admin: Go Live / End Live, delete chat messages
// ═══════════════════════════════════════════════════════════════════════════

final _directVideo = RegExp(r'\.(m3u8|mp4|m4v|mov|webm)$', caseSensitive: false);

bool isDirectVideoUrl(String url) {
  final u = Uri.tryParse(url);
  return u != null && (u.scheme == 'http' || u.scheme == 'https') && _directVideo.hasMatch(u.path);
}

String? youtubeThumb(String url) {
  final m = RegExp(r'(?:youtu\.be/|youtube\.com/(?:watch\?v=|live/|embed/|shorts/))([A-Za-z0-9_-]{11})').firstMatch(url);
  return m == null ? null : 'https://img.youtube.com/vi/${m.group(1)}/hqdefault.jpg';
}

class StreamPlayerScreen extends StatefulWidget {
  final Map<String, dynamic> item;
  final bool isAdmin;
  const StreamPlayerScreen({super.key, required this.item, required this.isAdmin});
  @override
  State<StreamPlayerScreen> createState() => _StreamPlayerScreenState();
}

class _StreamPlayerScreenState extends State<StreamPlayerScreen> with WidgetsBindingObserver {
  late Map<String, dynamic> _item;
  VideoPlayerController? _vc;
  bool _videoReady = false;
  bool _videoError = false;
  bool _muted = false;

  final List<Map<String, dynamic>> _msgs = [];
  final _chatCtrl = TextEditingController();
  final _scroll = ScrollController();
  Timer? _poll;
  String? _since;
  bool _polling = false;
  bool _sending = false;
  bool _togglingLive = false;
  bool _live = false;
  bool _chatEnabled = true;
  int _viewers = 0;
  String? _endedAt;

  String get _id => (_item['id'] ?? '').toString();
  String get _url => (_item['url'] ?? '').toString();
  bool get _direct => isDirectVideoUrl(_url);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _item = Map<String, dynamic>.from(widget.item);
    _live = _item['live'] == true;
    _chatEnabled = _item['chatEnabled'] != false;
    _viewers = (_item['viewers'] as num?)?.toInt() ?? 0;
    _endedAt = _item['endedAt']?.toString();
    if (_direct) _initVideo();
    _pollOnce();
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => _pollOnce());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _vc?.dispose();
    _chatCtrl.dispose();
    _scroll.dispose();
    HubService.leaveStream(_id); // best effort
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _vc?.pause();
      _poll?.cancel();
    } else if (state == AppLifecycleState.resumed) {
      _poll?.cancel();
      _pollOnce();
      _poll = Timer.periodic(const Duration(seconds: 3), (_) => _pollOnce());
    }
  }

  // ── video ──
  Future<void> _initVideo() async {
    _vc?.dispose();
    final c = VideoPlayerController.networkUrl(Uri.parse(_url));
    _vc = c;
    setState(() {
      _videoReady = false;
      _videoError = false;
    });
    try {
      await c.initialize();
      if (!mounted || _vc != c) return;
      await c.setVolume(_muted ? 0 : 1);
      await c.play();
      c.addListener(() {
        if (mounted && c.value.hasError && !_videoError) setState(() => _videoError = true);
      });
      setState(() => _videoReady = true);
    } catch (_) {
      if (mounted) setState(() => _videoError = true);
    }
  }

  void _togglePlay() {
    final c = _vc;
    if (c == null || !_videoReady) return;
    setState(() => c.value.isPlaying ? c.pause() : c.play());
  }

  void _toggleMute() {
    setState(() => _muted = !_muted);
    _vc?.setVolume(_muted ? 0 : 1);
  }

  /// Jump back to the live edge (HLS) / restart
  void _goLiveEdge() {
    final c = _vc;
    if (c == null || !_videoReady) return;
    c.seekTo(c.value.duration);
    c.play();
  }

  Future<void> _fullscreen() async {
    final c = _vc;
    if (c == null || !_videoReady) return;
    await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => _FullscreenVideo(controller: c, muted: _muted)));
    await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    if (mounted) setState(() {});
  }

  // ── polling (chat + viewers + live status) ──
  Future<void> _pollOnce() async {
    if (_polling || !mounted) return;
    _polling = true;
    final res = await HubService.streamChat(_id, since: _since);
    _polling = false;
    if (!mounted || res['success'] != true) return;
    final fresh = HubService.asList(res['messages']);
    final wasLive = _live;
    setState(() {
      _live = res['live'] == true;
      _viewers = (res['viewers'] as num?)?.toInt() ?? 0;
      _chatEnabled = res['chatEnabled'] != false;
      _endedAt = res['endedAt']?.toString();
      for (final m in fresh) {
        if (!_msgs.any((e) => e['id'] == m['id'])) _msgs.add(m);
      }
      if (_msgs.length > 200) _msgs.removeRange(0, _msgs.length - 200);
      if (_msgs.isNotEmpty) _since = _msgs.last['createdAt']?.toString();
    });
    if (fresh.isNotEmpty) _scrollDown();
    // the admin ended the stream while the user was watching
    if (wasLive && !_live) {
      _vc?.pause();
      if (mounted) Hub.toast(context, 'This stream has ended');
    }
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final max = _scroll.position.maxScrollExtent;
      if (max - _scroll.offset < 140) {
        _scroll.animateTo(max, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send() async {
    final text = _chatCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final res = await HubService.sendStreamChat(_id, text);
    if (!mounted) return;
    setState(() => _sending = false);
    if (res['success'] == true) {
      _chatCtrl.clear();
      final m = HubService.asMap(res['message']);
      if (m.isNotEmpty && !_msgs.any((e) => e['id'] == m['id'])) {
        setState(() {
          _msgs.add(m);
          _since = m['createdAt']?.toString();
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
        });
      }
    } else {
      Hub.toast(context, (res['message'] ?? 'Could not send').toString(), error: true);
    }
  }

  Future<void> _deleteMsg(Map<String, dynamic> m) async {
    if (!widget.isAdmin) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove message?'),
        content: Text((m['text'] ?? '').toString()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove', style: TextStyle(color: Colors.black))),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final res = await HubService.deleteStreamChat(_id, (m['id'] ?? '').toString());
    if (!mounted) return;
    if (res['success'] == true) {
      setState(() => _msgs.remove(m));
    } else {
      Hub.toast(context, (res['message'] ?? 'Could not remove').toString(), error: true);
    }
  }

  Future<void> _toggleLive() async {
    if (_togglingLive) return;
    setState(() => _togglingLive = true);
    final res = await HubService.setStreamLive(_id, !_live);
    if (!mounted) return;
    setState(() => _togglingLive = false);
    if (res['success'] == true) {
      setState(() {
        _item = {..._item, ...HubService.asMap(res['item'])};
        _live = _item['live'] == true;
        _endedAt = _item['endedAt']?.toString();
      });
      Hub.toast(context, _live ? 'You are LIVE. Everyone was notified.' : 'Stream ended');
      if (_live && _direct) _initVideo();
    } else {
      Hub.toast(context, (res['message'] ?? 'Could not change status').toString(), error: true);
    }
  }

  // ── UI ──
  Widget _videoArea() {
    final thumb = youtubeThumb(_url);
    Widget inner;
    if (_direct) {
      final c = _vc;
      if (_videoError) {
        inner = _overlayMsg(Icons.error_outline_rounded, 'Stream could not be played', action: 'Retry', onAction: _initVideo);
      } else if (!_videoReady || c == null) {
        inner = const Center(child: CircularProgressIndicator(color: Colors.white));
      } else {
        inner = Stack(fit: StackFit.expand, children: [
          GestureDetector(
            onTap: _togglePlay,
            child: Center(child: AspectRatio(aspectRatio: c.value.aspectRatio == 0 ? 16 / 9 : c.value.aspectRatio, child: VideoPlayer(c))),
          ),
          if (c.value.isBuffering) const Center(child: CircularProgressIndicator(color: Colors.white)),
          if (!c.value.isPlaying && !c.value.isBuffering)
            Center(
              child: GestureDetector(
                onTap: _togglePlay,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 40),
                ),
              ),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Colors.black54, Colors.transparent])),
              child: Row(children: [
                IconButton(visualDensity: VisualDensity.compact, icon: Icon(c.value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white), onPressed: _togglePlay),
                IconButton(visualDensity: VisualDensity.compact, icon: Icon(_muted ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: Colors.white), onPressed: _toggleMute),
                if (_live)
                  TextButton(
                    onPressed: _goLiveEdge,
                    child: const Text('GO LIVE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                  ),
                const Spacer(),
                IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.fullscreen_rounded, color: Colors.white), onPressed: _fullscreen),
              ]),
            ),
          ),
        ]);
      }
    } else {
      // YouTube / Facebook / any web page link: the app cannot embed it, show a preview + link
      inner = Stack(fit: StackFit.expand, children: [
        if (thumb != null) Image.network(thumb, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        Container(color: Colors.black54),
        Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.live_tv_rounded, color: Colors.white, size: 38),
            const SizedBox(height: 8),
            const Text('Watch this stream in your browser / app', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: Color(0xFFDD7BDF), foregroundColor: Colors.black),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: _url));
                Hub.toast(context, 'Link copied. Paste it in your browser.');
              },
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Copy stream link'),
            ),
          ]),
        ),
      ]);
    }
    return AspectRatio(aspectRatio: 16 / 9, child: Container(color: Colors.black, child: inner));
  }

  Widget _overlayMsg(IconData icon, String text, {String? action, VoidCallback? onAction}) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: Colors.white70, size: 36),
          const SizedBox(height: 6),
          Text(text, style: const TextStyle(color: Colors.white70)),
          if (action != null) TextButton(onPressed: onAction, child: Text(action, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w800))),
        ]),
      );

  Widget _infoRow() {
    final title = (_item['title'] ?? '').toString();
    final body = (_item['body'] ?? '').toString();
    final scheduled = _item['scheduledAt'];
    return Container(
      color: AppPal.card,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
          const SizedBox(width: 8),
          if (_live) const HubChip('● LIVE', Colors.black) else if (_endedAt != null && _endedAt != 'null') const HubChip('ENDED', Hub.grey),
        ]),
        const SizedBox(height: 4),
        Row(children: [
          const Icon(Icons.visibility_rounded, size: 15, color: Hub.grey),
          const SizedBox(width: 4),
          Text(_live ? '$_viewers watching' : (scheduled != null && !_live ? 'Starts ${Hub.dateTime(scheduled)}' : 'Replay / not live'),
              style: const TextStyle(color: Hub.grey, fontSize: 12, fontWeight: FontWeight.w600)),
        ]),
        if (body.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(body, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: Colors.black)),
        ],
        if (widget.isAdmin) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _live ? Color(0xFFDD7BDF) : Color(0xFFDD7BDF),
                foregroundColor: Colors.black,
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
              ),
              onPressed: _togglingLive ? null : _toggleLive,
              icon: Icon(_live ? Icons.stop_circle_rounded : Icons.sensors_rounded, size: 20),
              label: Text(_togglingLive ? 'Please wait...' : (_live ? 'End live' : 'Go live'), style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ]),
    );
  }

  Widget _chat() {
    return Column(children: [
      Expanded(
        child: _msgs.isEmpty
            ? Center(child: Text(_chatEnabled ? 'No messages yet. Say hi!' : 'Chat is turned off', style: const TextStyle(color: Hub.grey)))
            : ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                itemCount: _msgs.length,
                itemBuilder: (_, i) {
                  final m = _msgs[i];
                  final admin = m['isAdmin'] == true;
                  return GestureDetector(
                    onLongPress: widget.isAdmin ? () => _deleteMsg(m) : null,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text.rich(TextSpan(children: [
                        TextSpan(
                          text: '${(m['userName'] ?? 'Player').toString()}${admin ? ' ★' : ''}  ',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: admin ? Colors.black : (m['mine'] == true ? Colors.black : Hub.dark)),
                        ),
                        TextSpan(text: (m['text'] ?? '').toString(), style: const TextStyle(fontSize: 13.5, color: Colors.black)),
                      ])),
                    ),
                  );
                },
              ),
      ),
      if (_chatEnabled)
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 6, 8, 8),
            color: AppPal.card,
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _chatCtrl,
                  maxLength: 300,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'Say something...',
                    isDense: true,
                    filled: true,
                    fillColor: Hub.bg,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14)), borderSide: BorderSide.none),
                  ),
                ),
              ),
              IconButton(
                onPressed: _sending ? null : _send,
                icon: Icon(Icons.send_rounded, color: _sending ? Hub.grey : Colors.black),
              ),
            ]),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Hub.bg,
      body: Column(children: [
        Container(color: Colors.black, height: MediaQuery.of(context).padding.top),
        Stack(children: [
          _videoArea(),
          Positioned(
            left: 4,
            top: 4,
            child: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              style: IconButton.styleFrom(backgroundColor: Colors.black38),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ]),
        _infoRow(),
        Expanded(child: _chat()),
      ]),
    );
  }
}

class _FullscreenVideo extends StatefulWidget {
  final VideoPlayerController controller;
  final bool muted;
  const _FullscreenVideo({required this.controller, required this.muted});
  @override
  State<_FullscreenVideo> createState() => _FullscreenVideoState();
}

class _FullscreenVideoState extends State<_FullscreenVideo> {
  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(fit: StackFit.expand, children: [
        GestureDetector(
          onTap: () => setState(() => c.value.isPlaying ? c.pause() : c.play()),
          child: Center(child: AspectRatio(aspectRatio: c.value.aspectRatio == 0 ? 16 / 9 : c.value.aspectRatio, child: VideoPlayer(c))),
        ),
        Positioned(
          right: 12,
          top: 12,
          child: IconButton(
            icon: const Icon(Icons.fullscreen_exit_rounded, color: Colors.white, size: 30),
            style: IconButton.styleFrom(backgroundColor: Colors.black38),
            onPressed: () => Navigator.pop(context),
          ),
        ),
      ]),
    );
  }
}
