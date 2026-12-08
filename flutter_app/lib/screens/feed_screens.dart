import 'dart:async';
import 'package:flutter/material.dart';
import '../services/hub_service.dart';
import '../widgets/hub_widgets.dart';
import 'stream_player_screen.dart';
import '../utils/app_theme.dart';

// ═══════════════════════════════════════════════════════════════════════════
// Feed pages of the Menu. One generic list/add widget (_Feed) drives all of them:
//   Community + Events   |   Senior Players + Vlogs   |   Streaming   |   Screenshots
// community + screenshot: any player can post.   event / senior / vlog / stream: admin only.
// ═══════════════════════════════════════════════════════════════════════════

class _FeedCfg {
  final String type;
  final String addLabel;
  final String emptyText;
  final IconData icon;
  final bool anyoneCanAdd;
  final bool needsLink; // link is required (vlog / stream / screenshot)
  final String linkLabel;
  const _FeedCfg(this.type, this.addLabel, this.emptyText, this.icon,
      {this.anyoneCanAdd = false, this.needsLink = false, this.linkLabel = 'Link (optional)'});
}

const _community = _FeedCfg('community', 'New post', 'No posts yet. Be the first to post!', Icons.forum_rounded, anyoneCanAdd: true);
const _events = _FeedCfg('event', 'Add event', 'No upcoming events.', Icons.event_rounded);
const _seniors = _FeedCfg('senior', 'Add senior player', 'No senior players added yet.', Icons.military_tech_rounded);
const _vlogs = _FeedCfg('vlog', 'Add vlog', 'No vlogs yet.', Icons.smart_display_rounded, needsLink: true, linkLabel: 'Video link *');
const _streams = _FeedCfg('stream', 'Add stream', 'No streams right now.', Icons.live_tv_rounded, needsLink: true, linkLabel: 'Stream link *');
const _shots = _FeedCfg('screenshot', 'Add screenshot', 'No screenshots yet. Add your match screenshot with a link.', Icons.screenshot_rounded,
    anyoneCanAdd: true, needsLink: true, linkLabel: 'Screenshot / image link *');

class _Feed extends StatefulWidget {
  final _FeedCfg cfg;
  final bool isAdmin;
  final bool canStream; // streams: team captains can add + go live too
  const _Feed({required this.cfg, required this.isAdmin, this.canStream = false});
  @override
  State<_Feed> createState() => _FeedState();
}

class _FeedState extends State<_Feed> with AutomaticKeepAliveClientMixin {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = [];

  @override
  bool get wantKeepAlive => true;

  bool get _canAdd => widget.cfg.anyoneCanAdd || widget.isAdmin || (widget.cfg.type == 'stream' && widget.canStream);

  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    // Streaming list: refresh by itself so LIVE badge + viewer count stay up to date
    if (widget.cfg.type == 'stream') {
      _timer = Timer.periodic(const Duration(seconds: 15), (_) {
        if (mounted) _load();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _openStream(Map<String, dynamic> it) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => StreamPlayerScreen(item: it, isAdmin: widget.isAdmin || it['mine'] == true)));
    if (mounted) _load();
  }

  Future<void> _toggleLive(Map<String, dynamic> it) async {
    final res = await HubService.setStreamLive((it['id'] ?? '').toString(), it['live'] != true);
    if (!mounted) return;
    if (res['success'] == true) {
      Hub.toast(context, it['live'] == true ? 'Stream ended' : 'You are LIVE. Everyone was notified.');
      _load();
    } else {
      Hub.toast(context, (res['message'] ?? 'Could not change status').toString(), error: true);
    }
  }

  Future<void> _load() async {
    final res = await HubService.content(widget.cfg.type);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res['success'] == true) {
        _error = null;
        _items = HubService.asList(res['items']);
      } else {
        _error = (res['message'] ?? 'Could not load').toString();
      }
    });
  }

  Future<void> _add() async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddSheet(cfg: widget.cfg),
    );
    if (ok == true) _load();
  }

  Future<void> _like(Map<String, dynamic> it) async {
    final res = await HubService.like((it['id'] ?? '').toString());
    if (!mounted) return;
    if (res['success'] == true) {
      setState(() {
        it['liked'] = res['liked'];
        it['likes'] = res['likes'];
      });
    }
  }

  Future<void> _delete(Map<String, dynamic> it) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete', style: TextStyle(color: Colors.black))),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final res = await HubService.deleteContent((it['id'] ?? '').toString());
    if (!mounted) return;
    if (res['success'] == true) {
      setState(() => _items.remove(it));
    } else {
      Hub.toast(context, (res['message'] ?? 'Could not delete').toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Stack(children: [
      HubState(
        loading: _loading,
        error: _error,
        empty: _items.isEmpty,
        emptyText: widget.cfg.emptyText,
        emptyIcon: widget.cfg.icon,
        onRetry: _load,
        child: RefreshIndicator(
          color: Colors.black,
          onRefresh: _load,
          child: ListView.builder(
            padding: EdgeInsets.fromLTRB(16, 16, 16, _canAdd ? 90 : 24),
            itemCount: _items.length,
            itemBuilder: (_, i) => _FeedCard(
              cfg: widget.cfg,
              item: _items[i],
              canDelete: widget.isAdmin || _items[i]['mine'] == true,
              onLike: () => _like(_items[i]),
              onDelete: () => _delete(_items[i]),
              isAdmin: widget.isAdmin || _items[i]['mine'] == true, // admin, or the captain who made this stream
              onOpen: () => _openStream(_items[i]),
              onToggleLive: () => _toggleLive(_items[i]),
            ),
          ),
        ),
      ),
      if (_canAdd)
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.extended(
            heroTag: 'add_${widget.cfg.type}',
            backgroundColor: Color(0xFFF2F2F2),
            onPressed: _add,
            icon: const Icon(Icons.add_rounded, color: Colors.black),
            label: Text(widget.cfg.addLabel, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w800)),
          ),
        ),
    ]);
  }
}

class _FeedCard extends StatelessWidget {
  final _FeedCfg cfg;
  final Map<String, dynamic> item;
  final bool canDelete;
  final VoidCallback onLike;
  final VoidCallback onDelete;
  final bool isAdmin;
  final VoidCallback? onOpen;
  final VoidCallback? onToggleLive;
  const _FeedCard({
    required this.cfg,
    required this.item,
    required this.canDelete,
    required this.onLike,
    required this.onDelete,
    this.isAdmin = false,
    this.onOpen,
    this.onToggleLive,
  });

  @override
  Widget build(BuildContext context) {
    final type = cfg.type;
    final title = (item['title'] ?? '').toString();
    final body = (item['body'] ?? '').toString();
    final url = (item['url'] ?? '').toString();
    final img = (item['imageUrl'] ?? '').toString();
    final liked = item['liked'] == true;
    final live = item['live'] == true;
    final eventDate = item['eventDate'];

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: Hub.card(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (type == 'event' && eventDate != null)
            Container(
              width: 48,
              padding: const EdgeInsets.symmetric(vertical: 6),
              margin: const EdgeInsets.only(right: 12),
              decoration: const BoxDecoration(gradient: LinearGradient(colors: [Colors.white, Colors.white]), borderRadius: BorderRadius.all(Radius.circular(10))),
              child: Column(children: [
                Text((DateTime.tryParse(eventDate.toString())?.toLocal().day ?? '').toString(),
                    style: const TextStyle(color: Colors.black, fontSize: 18, fontWeight: FontWeight.w900)),
                Text(Hub.date(eventDate).split(' ').skip(1).take(1).join(),
                    style: const TextStyle(color: Colors.black, fontSize: 10.5, fontWeight: FontWeight.w700)),
              ]),
            )
          else
            Container(
              width: 40,
              height: 40,
              margin: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.1), borderRadius: const BorderRadius.all(Radius.circular(11))),
              child: Icon(cfg.icon, color: Colors.black, size: 21),
            ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
              const SizedBox(height: 2),
              Text(
                type == 'event'
                    ? [Hub.dateTime(eventDate), (item['place'] ?? '').toString()].where((e) => e.isNotEmpty).join(' • ')
                    : '${(item['authorName'] ?? '').toString()}${(item['authorName'] ?? '').toString().isEmpty ? '' : ' • '}${Hub.date(item['createdAt'])}',
                style: const TextStyle(color: Hub.grey, fontSize: 11.5),
              ),
            ]),
          ),
          if (live) const HubChip('● LIVE', Colors.black),
          if (canDelete)
            IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.delete_outline_rounded, size: 20, color: Hub.grey), onPressed: onDelete),
        ]),
        if (body.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(body, style: TextStyle(fontSize: 13.5, height: 1.45, color: AppPal.textSub)),
        ],
        HubImage(img),
        if (type == 'stream') ...[
          const SizedBox(height: 10),
          Row(children: [
            Icon(live ? Icons.visibility_rounded : Icons.schedule_rounded, size: 16, color: Hub.grey),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                live
                    ? '${item['viewers'] ?? 0} watching'
                    : (item['scheduledAt'] != null
                        ? 'Starts ${Hub.dateTime(item['scheduledAt'])}'
                        : (item['endedAt'] != null ? 'Ended ${Hub.dateTime(item['endedAt'])}' : 'Replay')),
                style: const TextStyle(color: Hub.grey, fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: SizedBox(
                height: 42,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: live ? Color(0xFFDD7BDF) : Color(0xFFDD7BDF),
                    foregroundColor: Colors.black,
                    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
                  ),
                  onPressed: onOpen,
                  icon: Icon(live ? Icons.play_circle_fill_rounded : Icons.play_arrow_rounded, size: 21),
                  label: Text(live ? 'Watch live' : 'Watch', style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ),
            if (isAdmin) ...[
              const SizedBox(width: 8),
              SizedBox(
                height: 42,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: live ? Color(0xFFDD7BDF) : Color(0xFFDD7BDF),
                    side: BorderSide(color: live ? Color(0xFFE0E0E0) : Color(0xFFE0E0E0)),
                    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
                  ),
                  onPressed: onToggleLive,
                  icon: Icon(live ? Icons.stop_rounded : Icons.sensors_rounded, size: 18),
                  label: Text(live ? 'End' : 'Go live', style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ]),
        ] else
          HubLink(url),
        if (type == 'community' || type == 'screenshot') ...[
          const SizedBox(height: 8),
          Row(children: [
            GestureDetector(
              onTap: onLike,
              child: Row(children: [
                Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 20, color: liked ? Colors.black : Hub.grey),
                const SizedBox(width: 5),
                Text('${item['likes'] ?? 0}', style: const TextStyle(fontWeight: FontWeight.w700, color: Hub.grey)),
              ]),
            ),
          ]),
        ],
      ]),
    );
  }
}

class _AddSheet extends StatefulWidget {
  final _FeedCfg cfg;
  const _AddSheet({required this.cfg});
  @override
  State<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<_AddSheet> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _url = TextEditingController();
  final _img = TextEditingController();
  final _place = TextEditingController();
  DateTime? _date;
  TimeOfDay? _time;
  bool _live = false;
  bool _chatOn = true;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_title, _body, _url, _img, _place]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: now.add(const Duration(days: 1)), firstDate: now, lastDate: now.add(const Duration(days: 730)));
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 17, minute: 0));
    setState(() {
      _date = d;
      _time = t ?? const TimeOfDay(hour: 17, minute: 0);
    });
  }

  Future<void> _save() async {
    final cfg = widget.cfg;
    if (_title.text.trim().isEmpty) return Hub.toast(context, 'Title is required', error: true);
    if (cfg.needsLink && _url.text.trim().isEmpty) return Hub.toast(context, 'Link is required', error: true);
    if (cfg.type == 'event' && _date == null) return Hub.toast(context, 'Pick the event date', error: true);
    setState(() => _busy = true);
    final picked = _date == null
        ? null
        : DateTime(_date!.year, _date!.month, _date!.day, _time?.hour ?? 17, _time?.minute ?? 0).toIso8601String();
    final res = await HubService.addContent({
      'type': cfg.type,
      'title': _title.text.trim(),
      'body': _body.text.trim(),
      'url': _url.text.trim(),
      'imageUrl': _img.text.trim(),
      'place': _place.text.trim(),
      if (picked != null && cfg.type == 'event') 'eventDate': picked,
      if (picked != null && cfg.type == 'stream' && !_live) 'scheduledAt': picked,
      'live': _live,
      if (cfg.type == 'stream') 'chatEnabled': _chatOn,
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (res['success'] == true) {
      Navigator.pop(context, true);
    } else {
      Hub.toast(context, (res['message'] ?? 'Could not save').toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.cfg;
    final isEvent = cfg.type == 'event';
    final isStream = cfg.type == 'stream';
    final showImage = cfg.type != 'screenshot' && cfg.type != 'stream';
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(color: Hub.bg, borderRadius: const BorderRadius.all(Radius.circular(16))),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(3)))),
            const SizedBox(height: 14),
            Text(cfg.addLabel, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
            const SizedBox(height: 14),
            TextField(controller: _title, maxLength: 140, textCapitalization: TextCapitalization.sentences, decoration: Hub.field('Title *').copyWith(counterText: '')),
            const SizedBox(height: 10),
            TextField(
              controller: _body,
              minLines: 2,
              maxLines: 5,
              maxLength: 2000,
              textCapitalization: TextCapitalization.sentences,
              decoration: Hub.field(cfg.type == 'senior' ? 'Introduction (experience, team, style)' : 'Details').copyWith(counterText: ''),
            ),
            const SizedBox(height: 10),
            if (isEvent) ...[
              TextField(controller: _place, decoration: Hub.field('Place', icon: Icons.location_on_outlined)),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: _pickDate,
                child: Container(
                  height: 54,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.all(Radius.circular(14))),
                  child: Row(children: [
                    const Icon(Icons.calendar_month_rounded, color: Colors.black, size: 20),
                    const SizedBox(width: 10),
                    Text(_date == null ? 'Pick date & time *' : Hub.dateTime(DateTime(_date!.year, _date!.month, _date!.day, _time?.hour ?? 17, _time?.minute ?? 0).toIso8601String()),
                        style: TextStyle(color: _date == null ? Hub.grey : Hub.dark, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
              const SizedBox(height: 10),
            ],
            TextField(controller: _url, keyboardType: TextInputType.url, decoration: Hub.field(cfg.linkLabel, hint: 'https://...', icon: Icons.link_rounded)),
            if (showImage) ...[
              const SizedBox(height: 10),
              TextField(controller: _img, keyboardType: TextInputType.url, decoration: Hub.field('Photo link (optional)', hint: 'https://...', icon: Icons.image_outlined)),
            ],
            if (isStream) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: Color(0xFFDD7BDF),
                title: const Text('Live right now', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Everyone gets a notification', style: TextStyle(fontSize: 11.5)),
                value: _live,
                onChanged: (v) => setState(() => _live = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: Color(0xFFDD7BDF),
                title: const Text('Live chat', style: TextStyle(fontWeight: FontWeight.w700)),
                value: _chatOn,
                onChanged: (v) => setState(() => _chatOn = v),
              ),
              if (!_live)
                GestureDetector(
                  onTap: _pickDate,
                  child: Container(
                    height: 54,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.all(Radius.circular(14))),
                    child: Row(children: [
                      const Icon(Icons.schedule_rounded, color: Colors.black, size: 20),
                      const SizedBox(width: 10),
                      Text(
                        _date == null
                            ? 'Schedule start (optional)'
                            : Hub.dateTime(DateTime(_date!.year, _date!.month, _date!.day, _time?.hour ?? 17, _time?.minute ?? 0).toIso8601String()),
                        style: TextStyle(color: _date == null ? Hub.grey : Hub.dark, fontWeight: FontWeight.w600),
                      ),
                    ]),
                  ),
                ),
            ],
            const SizedBox(height: 14),
            HubButton('Save', _save, busy: _busy),
          ]),
        ),
      ),
    );
  }
}

// ── Pages ──────────────────────────────────────────────────────────────────

/// Shared: loads isAdmin once, then shows the child pages
class _AdminGate extends StatefulWidget {
  final Widget Function(bool isAdmin, bool canStream) builder;
  const _AdminGate({required this.builder});
  @override
  State<_AdminGate> createState() => _AdminGateState();
}

class _AdminGateState extends State<_AdminGate> {
  bool _admin = false;
  bool _canStream = false; // admin OR team captain
  bool _ready = false;
  @override
  void initState() {
    super.initState();
    HubService.me().then((r) {
      if (mounted) setState(() { _admin = r['isAdmin'] == true; _canStream = r['canStream'] == true || _admin; _ready = true; });
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return Scaffold(backgroundColor: Hub.bg, body: const Center(child: CircularProgressIndicator(color: Colors.black)));
    }
    return widget.builder(_admin, _canStream);
  }
}

class _TabbedPage extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<String> labels;
  final List<Widget> pages;
  const _TabbedPage({required this.title, required this.subtitle, required this.labels, required this.pages});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: labels.length,
      child: HubScaffold(
        title: title,
        subtitle: subtitle,
        bottom: TabBar(
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          labelColor: Colors.black,
          unselectedLabelColor: Colors.black,
          labelStyle: const TextStyle(fontWeight: FontWeight.w800),
          dividerColor: Colors.transparent,
          tabs: [for (final l in labels) Tab(text: l)],
        ),
        body: TabBarView(children: pages),
      ),
    );
  }
}

/// Menu > Kite Flyers Community & Events
class CommunityScreen extends StatelessWidget {
  const CommunityScreen({super.key});
  @override
  Widget build(BuildContext context) => _AdminGate(
        builder: (admin, canStream) => _TabbedPage(
          title: 'Community & Events',
          subtitle: 'Kite flyers of Jaipur',
          labels: const ['Community', 'Events'],
          pages: [_Feed(cfg: _community, isAdmin: admin), _Feed(cfg: _events, isAdmin: admin)],
        ),
      );
}

/// Menu > Senior Players & Vlogs
class SeniorsVlogsScreen extends StatelessWidget {
  const SeniorsVlogsScreen({super.key});
  @override
  Widget build(BuildContext context) => _AdminGate(
        builder: (admin, canStream) => _TabbedPage(
          title: 'Seniors & Vlogs',
          subtitle: 'Learn from the legends',
          labels: const ['Senior Players', 'Vlogs'],
          pages: [_Feed(cfg: _seniors, isAdmin: admin), _Feed(cfg: _vlogs, isAdmin: admin)],
        ),
      );
}

/// Menu > Streaming
class StreamingScreen extends StatelessWidget {
  const StreamingScreen({super.key});
  @override
  Widget build(BuildContext context) => _AdminGate(
        builder: (admin, canStream) => HubScaffold(
          title: 'Streaming',
          subtitle: 'Live matches and replays',
          body: _Feed(cfg: _streams, isAdmin: admin, canStream: canStream),
        ),
      );
}

/// Menu > Screenshots (with link)
class ScreenshotsScreen extends StatelessWidget {
  const ScreenshotsScreen({super.key});
  @override
  Widget build(BuildContext context) => _AdminGate(
        builder: (admin, canStream) => HubScaffold(
          title: 'Screenshots',
          subtitle: 'Match and tournament proofs with link',
          body: _Feed(cfg: _shots, isAdmin: admin),
        ),
      );
}
