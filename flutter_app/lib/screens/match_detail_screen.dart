import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import '../services/battle_service.dart';
import '../widgets/leaderboard_sheet.dart';
import '../widgets/match_chat_sheet.dart';
import 'score_center_screen.dart';

/// Full detail screen of a match
///
/// Status flow:
///   pending  → accept / cancel buttons
///   accepted → both captains "Start Battle"
///   live     → score + "Claim Cut" + live feed (auto refresh 10s)
///              + floating PLAYERS panel (side drawer) with quick-claim
///              Captain: claims for any player of their team, ends the match
///              Player : claims their OWN cut, approves/rejects when they are the defeated player
///   final    → result + winner banner + stats
class MatchDetailScreen extends StatefulWidget {
  final String matchId;
  const MatchDetailScreen({super.key, required this.matchId});

  @override
  State<MatchDetailScreen> createState() => _MatchDetailScreenState();
}

class _MatchDetailScreenState extends State<MatchDetailScreen>
    with SingleTickerProviderStateMixin {
  static const _pink   = Color(0xFFE93D95);
  static const _purple = Color(0xFFA64CF5);

  Map<String, dynamic>? _m;
  String?  _error;
  bool _loading = true;
  bool _busy    = false;
  bool _sharing = false;
  Timer? _timer;

  // Keys for the full-screen screenshot (header + whole scrollable body)
  final GlobalKey _headerKey = GlobalKey();
  final GlobalKey _bodyKey   = GlobalKey();
  bool _capturing = false; // hides the buttons while the screenshot is taken

  // Players side panel state
  bool _panelOpen = false;

  // My role in this match: captain | player | viewer
  String get _mySide => (_m?['mySide'] ?? '').toString();      // challenger | opponent | ''
  String get _myId   => (_m?['myUserId'] ?? '').toString();
  bool get _iAmCaptain => _m?['myCaptainRole'] != null;
  bool get _iAmPlayer  => _mySide.isNotEmpty && !_iAmCaptain;

  // Animation for LIVE pulsing dot
  late final AnimationController _pulse;
  late final Animation<double>    _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
    _pulseAnim = Tween(begin: 0.5, end: 1.0).animate(_pulse);
    _load();
    // LIVE match: refresh every 3s so claims / approvals / player scores show up almost instantly.
    // Other states refresh every ~9s.
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      final st = _m?['status'];
      _tick++;
      if (_tick % 2 == 0) _checkChat();
      if (st == 'live') {
        _load(silent: true);
      } else if ((st == 'accepted' || st == 'pending') && _tick % 3 == 0) {
        _load(silent: true);
      }
    });
  }

  int  _tick = 0;
  bool _fetching = false;

  // ── match chat: unread badge on the chat button (checked every ~6s while the chat is closed) ──
  bool   _chatOpen = false;
  String _chatSeenId = '';
  int    _chatUnread = 0;
  bool   _chatChecking = false;

  bool get _canChat => _m != null; // everyone can chat: other teams, players, viewers

  Future<void> _checkChat() async {
    if (_chatChecking || _chatOpen || !_canChat) return;
    _chatChecking = true;
    final res = await BattleService.chat(widget.matchId, after: _chatSeenId);
    _chatChecking = false;
    if (!mounted || res['success'] != true) return;
    final list = BattleService.asList(res['messages']);
    if (list.isEmpty) return;
    if (_chatSeenId.isEmpty) {
      // first check: everything older than this moment counts as seen only if I wrote it / nothing new
      setState(() => _chatUnread = list.where((x) => x['mine'] != true).length);
      return;
    }
    setState(() => _chatUnread += list.where((x) => x['mine'] != true).length);
  }

  Future<void> _openChat() async {
    setState(() {
      _chatOpen = true;
      _chatUnread = 0;
    });
    await showMatchChat(context, widget.matchId, onClosed: () async {
      if (!mounted) return;
      // everything up to now has been read: remember the last message id
      final res = await BattleService.chat(widget.matchId);
      if (!mounted) return;
      final list = BattleService.asList(res['messages']);
      setState(() {
        _chatOpen = false;
        _chatUnread = 0;
        if (list.isNotEmpty) _chatSeenId = (list.last['id'] ?? '').toString();
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (silent && _fetching) return; // a slow request must not pile up
    _fetching = true;
    if (!silent) setState(() => _loading = true);
    final lite = silent && _m != null;
    final res = await BattleService.detail(widget.matchId, lite: lite);
    _fetching = false;
    if (!mounted) return;
    if (res['success'] != true) {
      if (silent && _m != null) return;
      setState(() {
        _error   = (res['message'] ?? 'Could not load the match').toString();
        _loading = false;
      });
      return;
    }
    final fresh = BattleService.asMap(res['battle']);
    // The lite refresh has no team photos: keep the ones we already loaded
    if (lite && fresh != null && _m != null) {
      for (final k in const ['challengerTeam', 'opponentTeam']) {
        final oldT = BattleService.asMap(_m![k]);
        final newT = BattleService.asMap(fresh[k]);
        if (oldT != null && newT != null && (newT['photo'] ?? '').toString().isEmpty) {
          newT['photo'] = oldT['photo'];
          fresh[k] = newT;
        }
      }
    }
    setState(() {
      _m       = fresh;
      _error   = null;
      _loading = false;
    });
  }

  // ── snackbar ─────────────────────────────────────────────────────────────
  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            error ? Colors.redAccent : const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(14),
      ));
  }

  // ── action helper ─────────────────────────────────────────────────────────
  Future<void> _act(Future<Map<String, dynamic>> Function() fn) async {
    if (_busy) return;
    setState(() => _busy = true);
    final res = await fn();
    if (!mounted) return;
    setState(() => _busy = false);
    _toast(
      (res['message'] ?? (res['success'] == true ? 'Done!' : 'Failed')).toString(),
      error: res['success'] != true,
    );
    if (res['success'] == true) {
      HapticFeedback.mediumImpact();
      await _load(silent: true);
    }
  }

  Future<bool> _confirm(String title, String body, String okLabel) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(title,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            content: Text(body,
                style: const TextStyle(fontSize: 13.5, color: Color(0xFF555555))),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Wait',
                      style: TextStyle(color: Color(0xFF9E9E9E)))),
              TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(okLabel,
                      style: const TextStyle(
                          color: _pink, fontWeight: FontWeight.w800))),
            ],
          ),
        ) ??
        false;
  }

  // ── reject cut dialog ─────────────────────────────────────────────────────
  // The controller lives inside _RejectCutDialog (disposed with the dialog, after the close animation).
  Future<void> _rejectCut(String cutId) async {
    // null = Back pressed, otherwise the reason (can be empty)
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => const _RejectCutDialog(),
    );
    if (reason == null || !mounted) return;
    await _act(() => BattleService.respondCut(
        widget.matchId, cutId,
        approve: false, reason: reason));
  }

  // ── bout sheet: who won (own team), who lost (opposing team) ──────
  Future<Map<String, List<String>>?> _openBoutSheet(Map<String, dynamic> m) {
    final rosters = BattleService.asMap(m['rosters']) ?? {};
    final ch = BattleService.asMap(m['challengerTeam']) ?? {};
    final op = BattleService.asMap(m['opponentTeam']) ?? {};
    final iAmChallenger = _mySide == 'challenger';
    final myPlayers  = BattleService.asList(rosters[iAmChallenger ? 'challenger' : 'opponent']);
    // A normal player can only claim their own cut -> winner is locked to them
    String? lockedId, lockedName;
    if (_iAmPlayer) {
      lockedId = _myId;
      for (final p in myPlayers) {
        if ((p['id'] ?? '').toString() == _myId) lockedName = (p['name'] ?? '').toString();
      }
    }
    final oppPlayers = BattleService.asList(rosters[iAmChallenger ? 'opponent' : 'challenger']);
    final myName  = ((iAmChallenger ? ch['name'] : op['name']) ?? '').toString();
    final oppName = ((iAmChallenger ? op['name'] : ch['name']) ?? '').toString();

    return showModalBottomSheet<Map<String, List<String>>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _BoutSheet(
        myTeamName: myName,
        oppTeamName: oppName,
        myPlayers: myPlayers,
        oppPlayers: oppPlayers,
        lockedWinnerId: lockedId,
        lockedWinnerName: lockedName,
      ),
    );
  }

  // ── quick cut from player panel (opponent NOT needed) ───────────────────────
  Future<void> _quickClaimCut(String winnerId, String winnerName) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Claim Cut ✂️',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
        content: Text(
          winnerId == _myId
              ? 'You cut an opponent kite? The other team will approve or reject it.'
              : '$winnerName cut an opponent kite? The other team will approve or reject it.',
          style: const TextStyle(fontSize: 13.5, color: Color(0xFF555555)),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel',
                  style: TextStyle(color: Color(0xFF9E9E9E)))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Send Claim',
                  style: TextStyle(
                      color: _pink, fontWeight: FontWeight.w800))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _act(() => BattleService.claimCut(
      widget.matchId,
      winnerIds: [winnerId],
      loserIds: const [],
    ));
  }

  /// Saves the picture in the app's temp/cache folder.
  /// dart:io temp dir first (no plugin needed); path_provider only as a fallback,
  /// because path_provider_android can throw "ClassNotFoundException: Landroid/content/Context;".
  Future<File> _writeTempFile(String name, Uint8List bytes) async {
    Object? lastError;
    try {
      final f = File('${Directory.systemTemp.path}/$name');
      await f.writeAsBytes(bytes, flush: true);
      return f;
    } catch (e) {
      lastError = e;
    }
    try {
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/$name');
      await f.writeAsBytes(bytes, flush: true);
      return f;
    } catch (e) {
      lastError = e;
    }
    throw Exception('Could not save the picture ($lastError)');
  }

  // ── Share screenshot (FULL screen: header + the whole scrollable match page) ──
  Future<void> _shareScreenshot() async {
    if (_sharing) return;
    setState(() {
      _sharing = true;
      _capturing = true; // hide back / share / chart buttons for the picture
    });
    try {
      await WidgetsBinding.instance.endOfFrame;
      await Future.delayed(const Duration(milliseconds: 80));

      final hb = _headerKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      final bb = _bodyKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (hb == null || bb == null) {
        _toast('Could not capture screen', error: true);
        return;
      }

      // keep the picture below ~8000px so it never runs out of memory
      final totalH = hb.size.height + bb.size.height + 40;
      final pr = (8000 / totalH).clamp(1.0, 2.5).toDouble();
      final hImg = await hb.toImage(pixelRatio: pr);
      final bImg = await bb.toImage(pixelRatio: pr);

      // Paste header + body one below the other on the pink page background
      final gap = 10 * pr;
      final bottomPad = 24 * pr;
      final w = hImg.width.toDouble();
      final h = hImg.height + gap + bImg.height + bottomPad;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFFFDEBF4));
      canvas.drawImage(hImg, Offset.zero, Paint());
      canvas.drawImage(bImg, Offset((w - bImg.width) / 2, hImg.height + gap), Paint());
      final full = await recorder.endRecording().toImage(w.round(), h.round());
      final byteData = await full.toByteData(format: ui.ImageByteFormat.png);
      hImg.dispose();
      bImg.dispose();
      full.dispose();
      if (byteData == null) {
        _toast('Could not create the picture', error: true);
        return;
      }
      final Uint8List pngBytes = byteData.buffer.asUint8List();

      final m = _m;
      final chName = (BattleService.asMap(m?['challengerTeam'])?['name'] ?? 'Team A').toString();
      final opName = (BattleService.asMap(m?['opponentTeam'])?['name'] ?? 'Team B').toString();
      final slug = '${chName}_vs_$opName'.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_');
      final file = await _writeTempFile(
          'match_${slug}_${DateTime.now().millisecondsSinceEpoch}.png', pngBytes);

      final chCuts = m?['challengerCuts'] ?? 0;
      final opCuts = m?['opponentCuts'] ?? 0;
      final status = (m?['status'] ?? '').toString();
      final shareText = status == 'live'
          ? '🪁 LIVE Match: $chName ($chCuts) vs $opName ($opCuts) — Watch now on Gulabi!\n'
          : status == 'final'
              ? '🏆 $chName ($chCuts) vs $opName ($opCuts) — Final result on Gulabi!\n'
              : '🪁 Upcoming: $chName vs $opName — Follow on Gulabi!\n';

      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png')],
        text: shareText,
        subject: '$chName vs $opName — Gulabi Kite Battle',
      );
    } on MissingPluginException {
      _toast('Share plugin is not installed in this build. Stop the app and run it again (full rebuild).',
          error: true);
    } catch (e) {
      _toast('Share failed: $e', error: true);
    } finally {
      if (mounted) setState(() { _sharing = false; _capturing = false; });
    }
  }

  // ════════════════════════════════════════════════════════════════════════
  // BUILD
  // ════════════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final isLive = _m?['status'] == 'live';
    final showPanel = isLive; // panel visible during live match for all, claim only for captains

    return Scaffold(
      backgroundColor: const Color(0xFFFDEBF4),
      body: RepaintBoundary(
        child: Stack(
        children: [
          // Main content
          Column(children: [
            RepaintBoundary(key: _headerKey, child: _buildLiveHeroHeader()),
            Expanded(child: _body()),
          ]),

          // Chat button (open to everyone)
          if (_canChat)
            Positioned(
              right: 12,
              bottom: showPanel ? 182 : 100,
              child: GestureDetector(
                onTap: _openChat,
                child: Stack(clipBehavior: Clip.none, children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFE93D95), width: 1.6),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFE93D95).withValues(alpha: 0.35),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.forum_rounded, color: Color(0xFFE93D95), size: 23),
                  ),
                  if (_chatUnread > 0)
                    Positioned(
                      right: -3,
                      top: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: Text(_chatUnread > 9 ? '9+' : '$_chatUnread',
                            style: const TextStyle(
                                color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
                      ),
                    ),
                ]),
              ),
            ),

          // Players side panel overlay (slide in from right)
          if (showPanel) ...[
            // Backdrop tap to close
            if (_panelOpen)
              GestureDetector(
                onTap: () => setState(() => _panelOpen = false),
                child: Container(
                  color: Colors.black.withValues(alpha: 0.35),
                ),
              ),

            // The panel itself
            AnimatedPositioned(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeInOut,
              right: _panelOpen ? 0 : -300,
              top: 0,
              bottom: 0,
              width: 290,
              child: _playersPanel(),
            ),

            // FAB toggle button
            Positioned(
              right: _panelOpen ? 298 : 12,
              bottom: 100,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeInOut,
                child: GestureDetector(
                  onTap: () => setState(() => _panelOpen = !_panelOpen),
                  child: Container(
                    width: 48,
                    height: 72,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFE93D95), Color(0xFFA64CF5)],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFE93D95).withValues(alpha: 0.4),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _panelOpen ? Icons.chevron_right_rounded : Icons.people_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Players',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
        ),
      ), // RepaintBoundary
    );
  }

  // ── players side panel ────────────────────────────────────────────────────
  Widget _playersPanel() {
    final m = _m;
    if (m == null) return const SizedBox.shrink();

    final isCaptain = _iAmCaptain;
    final isPlayer  = _iAmPlayer;
    // A viewer (not in either team) sees the challenger on the "my" side
    final iAmChallenger = _mySide != 'opponent';
    final isViewer = _mySide.isEmpty;

    final rosters = BattleService.asMap(m['rosters']) ?? {};
    final ch = BattleService.asMap(m['challengerTeam']) ?? {};
    final op = BattleService.asMap(m['opponentTeam']) ?? {};

    // Player board (live W/L stats)
    final board = BattleService.asList(m['playerBoard']);
    final statsMap = <String, Map<String, dynamic>>{};
    for (final p in board) {
      statsMap[(p['id'] ?? '').toString()] = p;
    }

    final challPlayers = BattleService.asList(rosters['challenger']);
    final oppPlayers   = BattleService.asList(rosters['opponent']);

    final myPlayers  = iAmChallenger ? challPlayers : oppPlayers;
    final oppTeamPlayers = iAmChallenger ? oppPlayers : challPlayers;
    final myTeamName  = ((iAmChallenger ? ch['name'] : op['name']) ?? '').toString();
    final oppTeamName = ((iAmChallenger ? op['name'] : ch['name']) ?? '').toString();

    // If captain, pre-select logic for quick claim
    // We hold selection in state only if needed; use the quick dialog instead

    return SafeArea(
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(24),
            bottomLeft: Radius.circular(24),
          ),
          boxShadow: [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 24,
              offset: Offset(-4, 0),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Panel header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 18, 12, 14),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFFE93D95), Color(0xFFA64CF5)],
                ),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(24),
                ),
              ),
              child: Row(children: [
                const Icon(Icons.people_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Players',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w900),
                  ),
                ),
                GestureDetector(
                  onTap: () => setState(() => _panelOpen = false),
                  child: const Icon(Icons.close_rounded,
                      color: Colors.white70, size: 22),
                ),
              ]),
            ),

            if (isCaptain || isPlayer)
              Container(
                margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3CD),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFBBF24), width: 1),
                ),
                child: Row(children: [
                  const Icon(Icons.info_outline_rounded,
                      size: 14, color: Color(0xFFB45309)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isCaptain
                          ? 'Tap the player of your team who cut a kite. The other team will approve or reject.'
                          : 'Tap your own name when you cut a kite. The other team will approve or reject.',
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFFB45309)),
                    ),
                  ),
                ]),
              ),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 20),
                children: [
                  // ── My Team ──────────────────────────────────────────────
                  _panelTeamSection(
                    teamName: myTeamName,
                    label: isViewer ? 'Team' : 'Your Team',
                    labelColor: const Color(0xFF15803D),
                    players: myPlayers,
                    statsMap: statsMap,
                    isMyTeam: true,
                    isCaptain: isCaptain,
                    oppTeamPlayers: oppTeamPlayers,
                    oppTeamName: oppTeamName,
                  ),

                  const Divider(height: 20, indent: 16, endIndent: 16),

                  // ── Opponent Team ─────────────────────────────────────────
                  _panelTeamSection(
                    teamName: oppTeamName,
                    label: isViewer ? 'Team' : 'Opponent',
                    labelColor: const Color(0xFFB91C1C),
                    players: oppTeamPlayers,
                    statsMap: statsMap,
                    isMyTeam: false,
                    isCaptain: isCaptain,
                    oppTeamPlayers: myPlayers,
                    oppTeamName: myTeamName,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _panelTeamSection({
    required String teamName,
    required String label,
    required Color labelColor,
    required List<Map<String, dynamic>> players,
    required Map<String, Map<String, dynamic>> statsMap,
    required bool isMyTeam,
    required bool isCaptain,
    required List<Map<String, dynamic>> oppTeamPlayers,
    required String oppTeamName,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: labelColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(label,
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: labelColor)),
            ),
            const SizedBox(width: 8),
            Text(teamName,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1A1A1A))),
          ]),
          const SizedBox(height: 8),
          if (players.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text('No players listed',
                  style: TextStyle(
                      fontSize: 12, color: Colors.grey[500])),
            )
          else
            ...players.map((p) {
              final pid = (p['id'] ?? '').toString();
              final pname = (p['name'] ?? '').toString();
              final stat = statsMap[pid];
              final wins    = (stat?['wins']    as num?)?.toInt() ?? 0;
              final losses  = (stat?['losses']  as num?)?.toInt() ?? 0;
              final pending = (stat?['pending'] as num?)?.toInt() ?? 0;

              return _playerRow(
                pid: pid,
                name: pname,
                isTeamCaptain: p['isCaptain'] == true,
                wins: wins,
                losses: losses,
                pending: pending,
                isMyTeam: isMyTeam,
                isCaptain: isCaptain,
                oppTeamPlayers: oppTeamPlayers,
                oppTeamName: oppTeamName,
              );
            }),
        ],
      ),
    );
  }

  Widget _playerRow({
    required String pid,
    required String name,
    bool isTeamCaptain = false,
    required int wins,
    required int losses,
    int pending = 0,
    required bool isMyTeam,
    required bool isCaptain,
    required List<Map<String, dynamic>> oppTeamPlayers,
    required String oppTeamName,
  }) {
    final isMe = pid == _myId;
    // Captain can claim for anyone on their team; a player only for themselves
    final canClaimFor = isMyTeam && (isCaptain || isMe);

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: GestureDetector(
        onTap: canClaimFor
            ? () => _quickClaimCut(pid, name)
            : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: canClaimFor
                ? const Color(0xFFF0FDF4)
                : const Color(0xFFFAFAFA),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: canClaimFor
                  ? const Color(0xFF86EFAC)
                  : const Color(0xFFEEEEEE),
              width: 1,
            ),
          ),
          child: Row(children: [
            // Avatar circle
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isMyTeam
                      ? [const Color(0xFF15803D), const Color(0xFF16A34A)]
                      : [const Color(0xFFB91C1C), const Color(0xFFDC2626)],
                ),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 13),
              ),
            ),
            const SizedBox(width: 10),
            // Name
            Expanded(
              child: Row(children: [
                Flexible(
                  child: Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1A1A1A))),
                ),
                if (isTeamCaptain) _roleChip('C', const Color(0xFFB45309)),
                if (isMe) _roleChip('YOU', _pink),
              ]),
            ),
            // Cuts stats (always visible, 0W · 0L too)
            if (pending > 0) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3CD),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text('⏳$pending',
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFB45309))),
                ),
                const SizedBox(width: 4),
            ],
            Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text('${wins}W',
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF15803D))),
              ),
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text('${losses}L',
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFFB91C1C))),
              ),
            if (canClaimFor) ...[
              const SizedBox(width: 6),
              const Icon(Icons.arrow_forward_ios_rounded,
                  size: 13, color: Color(0xFFBBBBBB)),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _roleChip(String label, Color color) => Container(
        margin: const EdgeInsets.only(left: 6),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(label,
            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: color)),
      );

  // ── "Your role" card: captain / player + my own full score in this match ───
  int _iv(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

  Widget _roleBanner(Map<String, dynamic> m, String status) {
    if (_mySide.isEmpty || status == 'cancelled') return const SizedBox.shrink();
    final team = BattleService.asMap(m[_mySide == 'challenger' ? 'challengerTeam' : 'opponentTeam']) ?? {};
    final board = BattleService.asList(m['playerBoard']);
    Map<String, dynamic>? me;
    for (final p in board) {
      if ((p['id'] ?? '').toString() == _myId) me = p;
    }
    final w        = _iv(me?['wins']);            // kites I cut (approved)
    final l        = _iv(me?['losses']);          // my kites that got cut
    final claims   = _iv(me?['claims']);          // claims I sent
    final approved = _iv(me?['claimsApproved']);
    final rejected = _iv(me?['claimsRejected']);
    final pending  = _iv(me?['claimsPending']);
    final role = _iAmCaptain ? 'Captain' : 'Player';
    final hint = status == 'live'
        ? (_iAmCaptain
            ? 'Claim a cut for any player of your team. The other team approves or rejects. You can end the match.'
            : 'Cut an opponent kite? Tap “I cut a kite” — the other team will approve or reject.')
        : status == 'final'
            ? 'Match finished. Your score is saved on your profile.'
            : 'You will play once the captains start the match.';

    Widget tile(String value, String label, Color color) => Expanded(
          child: Column(children: [
            Text(value,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color)),
            const SizedBox(height: 2),
            Text(label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 9, color: Color(0xFF9E9E9E), fontWeight: FontWeight.w800)),
          ]),
        );

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFCE4F1)),
      ),
      child: Column(children: [
        Row(children: [
          Container(
            width: 40, height: 40,
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [_pink, _purple]),
              shape: BoxShape.circle,
            ),
            child: Icon(_iAmCaptain ? Icons.shield_rounded : Icons.sports_rounded,
                color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('You are $role of ${_tname(team)}',
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: Color(0xFF1A1A1A))),
              const SizedBox(height: 2),
              Text(hint, style: const TextStyle(fontSize: 11.5, color: Color(0xFF9E9E9E))),
            ]),
          ),
        ]),
        if (status == 'live' || status == 'final') ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF5FA),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(children: [
              const Text('MY SCORE',
                  style: TextStyle(
                      fontSize: 10,
                      letterSpacing: 1,
                      fontWeight: FontWeight.w900,
                      color: _pink)),
              const SizedBox(height: 8),
              Row(children: [
                tile('$w', 'KITES CUT', const Color(0xFF15803D)),
                tile('$l', 'KITES LOST', const Color(0xFFB91C1C)),
                tile('$claims', 'CLAIMS SENT', _purple),
                tile('$pending', 'WAITING', const Color(0xFFB45309)),
              ]),
              if (approved > 0 || rejected > 0) ...[
                const SizedBox(height: 8),
                Text('$approved approved · $rejected rejected',
                    style: const TextStyle(
                        fontSize: 11, color: Color(0xFF9E9E9E), fontWeight: FontWeight.w700)),
              ],
            ]),
          ),
        ],
      ]),
    );
  }

  // ── Opponent picker for quick cut claim ──────────────────────────────────
  Future<void> _showOpponentPicker({
    required String winnerId,
    required String winnerName,
    required List<Map<String, dynamic>> oppPlayers,
    required String oppTeamName,
  }) async {
    final m = _m;
    if (m == null) return;

    final board = BattleService.asList(m['playerBoard']);
    final statsMap = <String, Map<String, dynamic>>{};
    for (final p in board) {
      statsMap[(p['id'] ?? '').toString()] = p;
    }

    final chosen = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _OpponentPickerSheet(
        winnerName: winnerName,
        oppTeamName: oppTeamName,
        oppPlayers: oppPlayers,
        statsMap: statsMap,
      ),
    );

    if (chosen == null || !mounted) return;
    await _quickClaimCut(winnerId, winnerName);
  }

  // ── CREX-style hero: both captains' profile photos fill their half, VS in the middle ──
  Widget _buildLiveHeroHeader() {
    final m      = _m;
    final topPad = MediaQuery.of(context).padding.top;

    // not loaded yet -> minimal gradient header
    if (m == null) {
      return Container(
        height: topPad + 70,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFE93D95), Color(0xFFA64CF5)],
          ),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
        ),
        padding: EdgeInsets.fromLTRB(14, topPad + 10, 14, 14),
        child: Row(children: [
          _headerBackBtn(),
          const Spacer(),
          const Text('Match Detail',
              style: TextStyle(color: Colors.white, fontSize: 18,
                  fontWeight: FontWeight.w900)),
          const Spacer(),
          const SizedBox(width: 38),
        ]),
      );
    }

    // MY team is always on the left
    final flip    = _mySide == 'opponent';
    final ch      = BattleService.asMap(m[flip ? 'opponentTeam' : 'challengerTeam']) ?? {};
    final op      = BattleService.asMap(m[flip ? 'challengerTeam' : 'opponentTeam']) ?? {};
    final chName  = (ch['name'] ?? '').toString().trim();
    final opName  = (op['name'] ?? '').toString().trim();
    final chTag   = ((ch['tag'] ?? '').toString().trim().isNotEmpty ? ch['tag'] : chName).toString().trim();
    final opTag   = ((op['tag'] ?? '').toString().trim().isNotEmpty ? op['tag'] : opName).toString().trim();
    final venue   = (m['venue'] ?? '').toString().trim();
    final area    = (m['area']  ?? '').toString().trim();
    final status  = (m['status'] ?? '').toString();
    final isLive  = status == 'live';
    final isFinal = status == 'final';
    final target  = (m['targetScore'] as num?)?.toInt() ?? 0;

    const leftCols  = [Color(0xFF2563EB), Color(0xFF0B1437)];
    const rightCols = [Color(0xFFEF4444), Color(0xFF3F0D0D)];

    final subtitle = [if (venue.isNotEmpty) venue, if (area.isNotEmpty) area].join(' · ');
    final subLine  = subtitle.isNotEmpty
        ? subtitle
        : (m['scheduledAt'] ?? '').toString().isNotEmpty
            ? _fmt(m['scheduledAt'])
            : 'Gulabi Charkhi · Kite Battle';

    final statusPill = isLive
        ? AnimatedBuilder(
            animation: _pulseAnim,
            builder: (_, __) => Opacity(
              opacity: _pulseAnim.value,
              child: _heroPill('LIVE', const Color(0xFFEF4444), dot: true),
            ),
          )
        : isFinal
            ? _heroPill('FINAL', const Color(0xFF6366F1))
            : _heroPill('UPCOMING', const Color(0xFFF59E0B));

    return SizedBox(
      width: double.infinity,
      height: 340 + topPad,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // ── Two captain photos, one per half ─────────────────────────
          Positioned.fill(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
              child: Stack(fit: StackFit.expand, children: [
                Row(children: [
                  Expanded(child: _heroHalf(ch, leftCols)),
                  Expanded(child: _heroHalf(op, rightCols)),
                ]),
                // thin glowing divider between the two players
                Align(
                  alignment: Alignment.center,
                  child: Container(
                    width: 2,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x00FFFFFF), Color(0x99FFFFFF), Color(0x00FFFFFF)],
                      ),
                    ),
                  ),
                ),
                // dark top (status bar) + dark bottom (text) fades
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x99000000), Color(0x00000000), Color(0x00000000), Color(0xE6000000)],
                      stops: [0.0, 0.25, 0.55, 1.0],
                    ),
                  ),
                ),
              ]),
            ),
          ),

          // ── Top bar: back + status + share + leaderboard ─────────────
          Positioned(
            top: topPad + 8,
            left: 14,
            right: 14,
            child: Row(children: [
              _hideWhenCapturing(_headerBackBtn()),
              const Spacer(),
              statusPill,
              const SizedBox(width: 8),
              _hideWhenCapturing(GestureDetector(
                onTap: _sharing ? null : _shareScreenshot,
                child: Container(
                  width: 36, height: 36,
                  decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      shape: BoxShape.circle),
                  child: _sharing
                      ? const Padding(
                          padding: EdgeInsets.all(9),
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.share_rounded,
                          color: Colors.white, size: 18),
                ),
              )),
              const SizedBox(width: 8),
              _hideWhenCapturing(GestureDetector(
                onTap: () => showLeaderboardSheet(context),
                child: Container(
                  width: 36, height: 36,
                  decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      shape: BoxShape.circle),
                  child: const Icon(Icons.bar_chart_rounded,
                      color: Colors.white, size: 20),
                ),
              )),
            ]),
          ),

          // ── Centre: team crests with VS in the middle + match format ──
          Positioned(
            top: topPad + 138,
            left: 0,
            right: 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _crest(ch, size: 54),
                    const SizedBox(width: 6),
                    ShaderMask(
                      shaderCallback: (r) => const LinearGradient(
                        colors: [Color(0xFFFFF3B0), Color(0xFFF59E0B)],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ).createShader(r),
                      child: const Text('VS',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            fontStyle: FontStyle.italic,
                            shadows: [Shadow(color: Color(0xAAF59E0B), blurRadius: 14)],
                          )),
                    ),
                    const SizedBox(width: 6),
                    _crest(op, size: 54),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xAA0B1030),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Text(
                    target > 0 ? 'FIRST TO $target CUTS' : 'OPEN MATCH',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.4),
                  ),
                ),
              ],
            ),
          ),

          // ── Bottom strip: "GT vs SRH · LIVE" + Live Score button ──────
          Positioned(
            left: 16,
            right: 16,
            bottom: 14,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(children: [
                        Flexible(
                          child: Text(
                            '${chTag.isEmpty ? 'Team A' : chTag} vs ${opTag.isEmpty ? 'Team B' : opTag}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                shadows: [Shadow(color: Colors.black54, blurRadius: 6)]),
                          ),
                        ),
                        if (isLive) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: const Row(mainAxisSize: MainAxisSize.min, children: [
                              CircleAvatar(radius: 3, backgroundColor: Color(0xFFEF4444)),
                              SizedBox(width: 4),
                              Text('LIVE',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800)),
                            ]),
                          ),
                        ],
                      ]),
                      const SizedBox(height: 2),
                      Text(subLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                    ],
                  ),
                ),
                if (isLive || isFinal) ...[
                  const SizedBox(width: 10),
                  _hideWhenCapturing(GestureDetector(
                    onTap: _openScores,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Text(isLive ? 'Live Score ›' : 'Scorecard ›',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700)),
                    ),
                  )),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openScores() {
    final id = (_m?['id'] ?? widget.matchId).toString();
    Navigator.push(context, MaterialPageRoute(builder: (_) => ScoreMatchScreen(id: id)));
  }

  Widget _heroPill(String label, Color color, {bool dot = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (dot) ...[
            const CircleAvatar(radius: 3.5, backgroundColor: Colors.white),
            const SizedBox(width: 5),
          ],
          Text(label,
              style: const TextStyle(
                  color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
        ]),
      );

  /// One half of the hero: the team captain's profile photo fills the whole half
  Widget _heroHalf(Map<String, dynamic> t, List<Color> cols) {
    final photo = (t['photo'] ?? '').toString().trim();
    final raw   = photo.isNotEmpty ? photo : (t['logo'] ?? '').toString().trim();
    return Stack(fit: StackFit.expand, children: [
      Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: cols,
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
      ),
      _rawImage(
        raw,
        fit: BoxFit.cover,
        alignment: const Alignment(0, -0.55),
        fallback: () => Align(
          alignment: const Alignment(0, -0.35),
          child: Icon(Icons.person_rounded,
              size: 150, color: Colors.white.withValues(alpha: 0.16)),
        ),
      ),
      // team colour wash so both photos feel like one poster
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              cols[0].withValues(alpha: 0.18),
              Colors.transparent,
              cols[1].withValues(alpha: 0.80),
            ],
            stops: const [0.0, 0.45, 1.0],
          ),
        ),
      ),
    ]);
  }

  /// Image from a data:image base64 string or an http(s) url (decoded once, then cached)
  final Map<int, Uint8List> _bytesCache = {};
  Widget _rawImage(String raw,
      {BoxFit fit = BoxFit.cover,
      Alignment alignment = Alignment.center,
      required Widget Function() fallback}) {
    if (raw.isEmpty) return fallback();
    if (raw.startsWith('data:image')) {
      try {
        final bytes = _bytesCache.putIfAbsent(
            raw.hashCode, () => base64Decode(raw.split(',').last));
        return Image.memory(bytes,
            fit: fit,
            alignment: alignment,
            width: double.infinity,
            height: double.infinity,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => fallback());
      } catch (_) {
        return fallback();
      }
    }
    if (raw.startsWith('http')) {
      return Image.network(raw,
          fit: fit,
          alignment: alignment,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, __, ___) => fallback(),
          loadingBuilder: (c, child, p) => p == null ? child : fallback());
    }
    return fallback();
  }

  /// Small team badge (team logo if there is one, otherwise the team tag letters)
  Widget _crest(Map<String, dynamic> t, {double size = 54}) {
    final logo = (t['logo'] ?? '').toString().trim();
    final name = (t['name'] ?? '').toString().trim();
    final tag  = ((t['tag'] ?? '').toString().trim().isNotEmpty ? t['tag'] : name).toString().trim();
    final letters = tag.isEmpty ? '?' : (tag.length > 3 ? tag.substring(0, 3) : tag).toUpperCase();
    Widget text() => Text(letters,
        style: TextStyle(
            color: Colors.white,
            fontSize: size * 0.30,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.5));
    return Container(
      width: size,
      height: size * 1.12,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xCC0B1030),
        borderRadius: BorderRadius.circular(size * 0.26),
        border: Border.all(color: Colors.white38, width: 1.4),
        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 10)],
      ),
      child: logo.isNotEmpty ? _rawImage(logo, fallback: text) : text(),
    );
  }

  Widget _hideWhenCapturing(Widget w) =>
      Opacity(opacity: _capturing ? 0.0 : 1.0, child: w);

  /// Team picture in the hero header (white ring so it is readable on any gradient)
  Widget _headerLogo(Map<String, dynamic> t) => Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white70, width: 1.4),
        ),
        child: _avatar(t, 46),
      );

  Widget _headerBackBtn() => GestureDetector(
        onTap: () => Navigator.maybePop(context),
        child: Container(
          width: 36, height: 36,
          decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.22),
              shape: BoxShape.circle),
          child: const Icon(Icons.arrow_back_rounded,
              color: Colors.white, size: 20),
        ),
      );

  // ── body ──────────────────────────────────────────────────────────────────
  Widget _body() {
    if (_loading) {
      return const Center(
          child: CircularProgressIndicator(color: _pink));
    }
    if (_m == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.error_outline_rounded,
                size: 60, color: Color(0xFFCCCCCC)),
            const SizedBox(height: 10),
            Text(_error ?? 'Match not found',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF9E9E9E))),
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: _load,
              style: ElevatedButton.styleFrom(
                  backgroundColor: _pink, foregroundColor: Colors.white),
              child: const Text('Retry'),
            ),
          ]),
        ),
      );
    }

    final m      = _m!;
    final status = (m['status'] ?? '').toString();
    final ch     = BattleService.asMap(m['challengerTeam']) ?? {};
    final op     = BattleService.asMap(m['opponentTeam'])   ?? {};
    final cuts   = BattleService.asList(m['cutEvents']).reversed.toList();

    return RefreshIndicator(
      color: _pink,
      onRefresh: () => _load(silent: true),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
        child: RepaintBoundary(
          key: _bodyKey,
          child: Container(
            color: const Color(0xFFFDEBF4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
          // ── SCOREBOARD ──────────────────────────────────────────────────
          _scoreCard(m, status, ch, op),
          const SizedBox(height: 10),

          // ── MATCH FORMAT (first to 5 / 7 / 9 cuts) ──────────────────────
          if (((m['targetScore'] as num?)?.toInt() ?? 0) > 0) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: m['targetReached'] == true
                    ? const Color(0xFF16A34A).withValues(alpha: 0.12)
                    : _pink.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(children: [
                Icon(m['targetReached'] == true ? Icons.emoji_events_rounded : Icons.flag_rounded,
                    size: 19,
                    color: m['targetReached'] == true ? const Color(0xFF16A34A) : _pink),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    m['targetReached'] == true && status == 'live'
                        ? 'Target of ${m['targetScore']} cuts reached - captain can end the match now'
                        : 'First to ${m['targetScore']} cuts wins',
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: m['targetReached'] == true ? const Color(0xFF16A34A) : _pink),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 10),
          ],

          // ── WINNER BANNER ───────────────────────────────────────────────
          if (status == 'final') ...[_winnerBanner(m, ch, op), const SizedBox(height: 10)],

          // ── MY ROLE (captain / player) ──────────────────────────────────
          _roleBanner(m, status),

          // ── CLAIMS WAITING FOR MY APPROVAL (shown on top so it is never missed) ──
          if (status == 'live' &&
              cuts.any((c) => c['status'] == 'pending' && c['canRespond'] == true)) ...[
            _sectionHead(
                'Waiting for your approval (${cuts.where((c) => c['status'] == 'pending' && c['canRespond'] == true).length})'),
            _card(Column(children: [
              for (final c in cuts.where((c) => c['status'] == 'pending' && c['canRespond'] == true))
                _cutRow(c, ch, op, m),
            ])),
          ],

          // ── ACTIONS ─────────────────────────────────────────────────────
          _actions(m, status),

          // ── MATCH INFO ──────────────────────────────────────────────────
          const SizedBox(height: 10),
          _sectionHead('Match Info'),
          _infoCard(m),
          const SizedBox(height: 10),

          // ── PLAYER BOARD (who won / lost) ───────────────────────────
          ..._playerBoard(m, status, ch, op),

          // ── CUT FEED ────────────────────────────────────────────────────
          _sectionHead('Cut feed (${cuts.length})'),
          if (cuts.isEmpty)
            _card(const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Column(children: [
                Icon(Icons.content_cut_rounded,
                    size: 40, color: Color(0xFFDDCCDD)),
                SizedBox(height: 8),
                Text('No cuts yet',
                    style: TextStyle(
                        color: Color(0xFF9E9E9E),
                        fontWeight: FontWeight.w700)),
                SizedBox(height: 4),
                Text('It will appear here when a player or captain claims a kite cut.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 12.5, color: Color(0xFF9E9E9E))),
              ]),
            ))
          else
            _card(Column(children: [
              for (int i = 0; i < cuts.length; i++) ...[
                if (i > 0)
                  const Divider(height: 1, color: Color(0xFFF5EEF5)),
                _cutRow(cuts[i], ch, op, m),
              ],
            ])),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── scoreboard ────────────────────────────────────────────────────────────
  Widget _scoreCard(Map<String, dynamic> m, String status,
      Map<String, dynamic> ch, Map<String, dynamic> op) {
    final showScore = status == 'live' || status == 'final';
    final flip      = _mySide == 'opponent'; // my team is always on the left
    final leftT     = flip ? op : ch;
    final rightT    = flip ? ch : op;
    final lCuts     = (m[flip ? 'opponentCuts' : 'challengerCuts'] as num?)?.toInt() ?? 0;
    final rCuts     = (m[flip ? 'challengerCuts' : 'opponentCuts'] as num?)?.toInt() ?? 0;
    final target    = (m['targetScore'] as num?)?.toInt() ?? 0;
    final venue     = (m['venue'] ?? '').toString().trim();
    final area      = (m['area']  ?? '').toString().trim();
    final centre    = status == 'live'
        ? 'Live'
        : status == 'final'
            ? 'Final'
            : status == 'accepted'
                ? 'Ready'
                : 'Upcoming';
    final centreCol = status == 'live'
        ? const Color(0xFFEF4444)
        : status == 'final'
            ? const Color(0xFF6366F1)
            : const Color(0xFFD97706);

    Widget bar(int cuts, Color c) => ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: (cuts / target).clamp(0.0, 1.0),
            minHeight: 7,
            color: c,
            backgroundColor: c.withValues(alpha: 0.14),
          ),
        );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 14,
              offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Row(
              children: [
                _statusPill(status),
                const Spacer(),
                if ((m['scheduledAt'] ?? '').toString().isNotEmpty) ...[
                  const Icon(Icons.calendar_today_rounded,
                      size: 12, color: Color(0xFF9E9E9E)),
                  const SizedBox(width: 4),
                  Text(_fmt(m['scheduledAt']),
                      style: const TextStyle(
                          fontSize: 11.5, color: Color(0xFF9E9E9E))),
                ],
              ],
            ),
          ),
          // ── scoreboard: TEAM  score | status | score  TEAM ────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F3F8),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: _scoreTeam(leftT, showScore ? lCuts : null, left: true)),
                  SizedBox(
                    width: 74,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (status == 'live')
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            CircleAvatar(radius: 3.5, backgroundColor: centreCol),
                            const SizedBox(width: 4),
                            Text(centre,
                                style: TextStyle(
                                    color: centreCol,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 14)),
                          ])
                        else
                          Text(centre,
                              style: TextStyle(
                                  color: centreCol,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14)),
                        const SizedBox(height: 4),
                        Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                              color: Colors.white, shape: BoxShape.circle),
                          child: const Text('VS',
                              style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFFA64CF5))),
                        ),
                        const SizedBox(height: 3),
                        const Text('CUTS',
                            style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF9E9E9E),
                                letterSpacing: 1)),
                      ],
                    ),
                  ),
                  Expanded(child: _scoreTeam(rightT, showScore ? rCuts : null, left: false)),
                ],
              ),
            ),
          ),
          // ── progress towards the target (5 / 7 / 9) ───────────────────
          if (showScore && target > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(children: [
                Text('$lCuts/$target',
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFE93D95))),
                const SizedBox(width: 8),
                Expanded(child: bar(lCuts, const Color(0xFFE93D95))),
                const SizedBox(width: 10),
                Expanded(child: bar(rCuts, const Color(0xFFA64CF5))),
                const SizedBox(width: 8),
                Text('$rCuts/$target',
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFA64CF5))),
              ]),
            ),
          // ── quick links: player-wise scores + leaderboard ─────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Row(children: [
              if (showScore) ...[
                Expanded(
                  child: _linkBtn(Icons.scoreboard_rounded, 'Player scores', _openScores),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: _linkBtn(Icons.emoji_events_rounded, 'Leaderboard',
                    () => showLeaderboardSheet(context)),
              ),
            ]),
          ),
          if (venue.isNotEmpty || area.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              decoration: const BoxDecoration(
                color: Color(0xFFFAF5FF),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
              ),
              child: Row(children: [
                const Icon(Icons.location_on_rounded,
                    size: 14, color: Color(0xFFE93D95)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    [venue, area].where((s) => s.isNotEmpty).join(' · '),
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF6B21A8)),
                  ),
                ),
              ]),
            ),
        ],
      ),
    );
  }

  Widget _linkBtn(IconData icon, String label, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFE93D95).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 16, color: const Color(0xFFE93D95)),
            const SizedBox(width: 6),
            Text(label,
                style: const TextStyle(
                    color: Color(0xFFE93D95),
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5)),
          ]),
        ),
      );

  Widget _scoreTeam(Map<String, dynamic> t, int? cuts, {required bool left}) {
    final name    = (t['name'] ?? '').toString();
    final tag     = (t['tag']  ?? '').toString();
    final members = t['memberCount'] != null ? '${t['memberCount']} players' : '';
    return Column(
      crossAxisAlignment: left ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: [
        _avatar(t, 44),
        const SizedBox(height: 6),
        Text(name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: left ? TextAlign.left : TextAlign.right,
            style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: Color(0xFF1A1A1A))),
        if (tag.isNotEmpty)
          Text('[${tag.toUpperCase()}]',
              style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF9E9E9E))),
        if (members.isNotEmpty)
          Text(members,
              style: const TextStyle(fontSize: 10.5, color: Color(0xFF9E9E9E))),
        if (cuts != null)
          Text('$cuts',
              style: const TextStyle(
                  fontSize: 36,
                  height: 1.1,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF1A1A1A))),
      ],
    );
  }

  // ── winner banner ─────────────────────────────────────────────────────────
  Widget _winnerBanner(Map<String, dynamic> m, Map<String, dynamic> ch,
      Map<String, dynamic> op) {
    final winner = m['winner']?.toString();
    final name   = winner == 'challenger'
        ? (ch['name'] ?? 'Challenger')
        : winner == 'opponent'
            ? (op['name'] ?? 'Opponent')
            : null;
    final text = name == null ? "It's a Tie! 🤝" : '$name won! 🏆';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [Color(0xFFE93D95), Color(0xFFA64CF5)]),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(text,
          textAlign: TextAlign.center,
          style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 16)),
    );
  }

  // ── captain action buttons ─────────────────────────────────────────────────
  Widget _actions(Map<String, dynamic> m, String status) {
    final role = m['myCaptainRole']?.toString();
    final id   = widget.matchId;

    if (role == null && _iAmPlayer) return _playerActions(m, status);

    if (role == null) {
      // Viewer
      final msg = status == 'live'
          ? 'The match is LIVE. Players and captains update the score — it refreshes automatically here.'
          : status == 'final'
              ? ''
              : 'Waiting for the captains to start.';
      if (msg.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _card(Text(msg,
            style: const TextStyle(
                fontSize: 12.5, color: Color(0xFF9E9E9E)))),
      );
    }

    final btns = <Widget>[];

    // PENDING ────────────────────────────────────────────────────────────────
    if (status == 'pending') {
      if (m['canAccept'] == true) {
        btns.add(_bigBtn(
          'Accept Challenge ✓',
          Icons.check_circle_rounded,
          () => _act(() => BattleService.accept(id)),
        ));
        btns.add(const SizedBox(height: 8));
        btns.add(_bigBtn(
          'Decline',
          Icons.close_rounded,
          () async {
            final ok = await _confirm(
                'Decline?',
                'This challenge will be declined and the challenger captain will be notified.',
                'Decline');
            if (ok) await _act(() => BattleService.reject(id));
          },
          outline: true,
          danger: true,
        ));
      } else {
        btns.add(_card(const Text(
            'Waiting for the opponent captain to accept…',
            style: TextStyle(fontSize: 12.5, color: Color(0xFF9E9E9E)))));
        btns.add(const SizedBox(height: 8));
        btns.add(_bigBtn(
          'Cancel challenge',
          Icons.close_rounded,
          () async {
            final ok = await _confirm(
                'Cancel?',
                'The challenge will be withdrawn.',
                'Cancel');
            if (ok) await _act(() => BattleService.cancel(id));
          },
          outline: true,
        ));
      }
    }

    // ACCEPTED ───────────────────────────────────────────────────────────────
    else if (status == 'accepted') {
      final chReady = m['challengerReady'] == true;
      final opReady = m['opponentReady']   == true;
      final iAmReady = m['iAmReady']       == true;

      btns.add(_card(Row(children: [
        _readyDot(chReady),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            '${_tname(m['challengerTeam'])}: ${chReady ? "Ready ✓" : "Waiting…"}',
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF1A1A1A)),
          ),
        ),
        _readyDot(opReady),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            '${_tname(m['opponentTeam'])}: ${opReady ? "Ready ✓" : "Waiting…"}',
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF1A1A1A)),
          ),
        ),
      ])));
      btns.add(const SizedBox(height: 8));
      btns.add(_bigBtn(
        iAmReady ? 'Waiting for the other captain…' : 'Start Battle ▶',
        Icons.play_arrow_rounded,
        iAmReady ? null : () => _act(() => BattleService.ready(id)),
      ));
      btns.add(const SizedBox(height: 8));
      btns.add(_bigBtn(
        'Cancel battle',
        Icons.close_rounded,
        () async {
          final ok =
              await _confirm('Cancel?', 'The match will be cancelled.', 'Cancel');
          if (ok) await _act(() => BattleService.cancel(id));
        },
        outline: true,
      ));
    }

    // LIVE ───────────────────────────────────────────────────────────────────
    else if (status == 'live') {
      btns.add(_bigBtn(
        'Claim Kite Cut ✂️',
        Icons.content_cut_rounded,
        () async {
          final r = await _openBoutSheet(m);
          if (r == null || !mounted) return;
          await _act(() => BattleService.claimCut(id,
              winnerIds: r['winners']!, loserIds: r['losers']!));
        },
      ));
      btns.add(const SizedBox(height: 8));
      btns.add(_bigBtn(
        'End Match 🏁',
        Icons.flag_rounded,
        () async {
          final ok = await _confirm(
              'End the match?',
              'The side with more cuts will win. This cannot be undone.',
              'End');
          if (ok) await _act(() => BattleService.end(id));
        },
        outline: true,
      ));
    }

    if (btns.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: btns),
    );
  }

  // ── actions for a normal PLAYER (not captain) ────────────────────────────
  Widget _playerActions(Map<String, dynamic> m, String status) {
    if (status == 'live') {
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: _bigBtn(
          'I cut a kite ✂️',
          Icons.content_cut_rounded,
          () async {
            final r = await _openBoutSheet(m);
            if (r == null || !mounted) return;
            await _act(() => BattleService.claimCut(widget.matchId,
                winnerIds: r['winners']!, loserIds: r['losers']!));
          },
        ),
      );
    }
    return const SizedBox.shrink();
  }

  // ── info card ─────────────────────────────────────────────────────────────
  Widget _infoCard(Map<String, dynamic> m) {
    // Timeline rows
    final timeRows = <_InfoRow>[
      _InfoRow('Challenged', _fmt(m['challengedAt'])),
      _InfoRow('Accepted',   _fmt(m['acceptedAt'])),
      _InfoRow('Started',    _fmt(m['startedAt'])),
      _InfoRow('Ended',      _fmt(m['endedAt'])),
    ].where((r) => r.value.isNotEmpty).toList();

    // Team detail rows
    final ch = BattleService.asMap(m['challengerTeam']) ?? {};
    final op = BattleService.asMap(m['opponentTeam'])   ?? {};

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // ── Teams info ──────────────────────────────────────────────────
      _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: Text('Teams',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF9E9E9E),
                  letterSpacing: 0.5)),
        ),
        _teamInfoRow(ch, label: 'Challenger', color: const Color(0xFFE93D95)),
        const SizedBox(height: 10),
        _teamInfoRow(op, label: 'Opponent',   color: const Color(0xFF6366F1)),
      ])),

      // ── Timeline ────────────────────────────────────────────────────
      if (timeRows.isNotEmpty)
        _card(Column(children: [
          for (int i = 0; i < timeRows.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: Color(0xFFF5EEF5)),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(children: [
                Icon(
                  i == 0 ? Icons.flag_outlined
                  : i == 1 ? Icons.check_circle_outline_rounded
                  : i == 2 ? Icons.play_circle_outline_rounded
                  : Icons.stop_circle_outlined,
                  size: 16,
                  color: const Color(0xFF9E9E9E),
                ),
                const SizedBox(width: 10),
                Text(timeRows[i].key,
                    style: const TextStyle(
                        color: Color(0xFF9E9E9E), fontSize: 13)),
                const Spacer(),
                Flexible(
                  child: Text(timeRows[i].value,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: Color(0xFF1A1A1A))),
                ),
              ]),
            ),
          ],
        ])),
    ]);
  }

  Widget _teamInfoRow(Map<String, dynamic> t, {required String label, required Color color}) {
    final name        = (t['name']        ?? '').toString();
    final tag         = (t['tag']         ?? '').toString();
    final region      = (t['region']      ?? t['city'] ?? '').toString().trim();
    final captainName = (t['captainName'] ?? '').toString().trim();
    final memberCount = t['memberCount'];

    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _avatar(t, 42),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(label.toUpperCase(),
                  style: TextStyle(
                      fontSize: 8.5, fontWeight: FontWeight.w900, color: color)),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFF1A1A1A))),
            ),
            if (tag.isNotEmpty) ...[
              const SizedBox(width: 4),
              Text('[$tag]',
                  style: const TextStyle(
                      fontSize: 11, color: Color(0xFF9E9E9E))),
            ],
          ]),
          const SizedBox(height: 4),
          Wrap(spacing: 10, children: [
            if (captainName.isNotEmpty)
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.shield_rounded, size: 12, color: Color(0xFFB45309)),
                const SizedBox(width: 3),
                Text('Captain: $captainName',
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFB45309))),
              ]),
            if (region.isNotEmpty)
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.location_on_outlined, size: 12, color: Color(0xFF9E9E9E)),
                const SizedBox(width: 3),
                Text(region,
                    style: const TextStyle(
                        fontSize: 11.5, color: Color(0xFF9E9E9E))),
              ]),
            if (memberCount != null)
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.group_outlined, size: 12, color: Color(0xFF9E9E9E)),
                const SizedBox(width: 3),
                Text('$memberCount players',
                    style: const TextStyle(
                        fontSize: 11.5, color: Color(0xFF9E9E9E))),
              ]),
          ]),
        ]),
      ),
    ]);
  }

  // ── player board ──────────────────────────────────────────────────────────
  List<Widget> _playerBoard(Map<String, dynamic> m, String status,
      Map<String, dynamic> ch, Map<String, dynamic> op) {
    if (status != 'live' && status != 'final') return const [];
    final board = BattleService.asList(m['playerBoard']);
    if (board.isEmpty) return const [];

    // Opponent roster (for the "who did you cut?" picker)
    final rosters   = BattleService.asMap(m['rosters']) ?? {};
    final oppKey    = _mySide == 'challenger' ? 'opponent' : 'challenger';
    final oppRoster = BattleService.asList(rosters[oppKey]);
    final oppName   = _tname(_mySide == 'challenger' ? op : ch);

    Widget teamBlock(String teamKey, String teamName) {
      final rows = board.where((p) => p['team'] == teamKey).toList();
      if (rows.isEmpty) return const SizedBox.shrink();
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 4),
          child: Text(teamName,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF9E9E9E))),
        ),
        for (final p in rows)
          Builder(builder: (_) {
            final pid  = (p['id'] ?? '').toString();
            final pnm  = (p['name'] ?? '').toString();
            final pend = (p['pending'] as num?)?.toInt() ?? 0;
            // Captain: any player of own team. Player: only himself. Then pick the opponent.
            final canTap = status == 'live' &&
                teamKey == _mySide &&
                (_iAmCaptain || pid == _myId);
            return InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: (!canTap || _busy)
                  ? null
                  : () => _quickClaimCut(pid, pnm),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                child: Row(children: [
                  Expanded(
                    child: Row(children: [
                      Flexible(
                        child: Text(pnm,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1A1A1A))),
                      ),
                      if (p['isCaptain'] == true) _roleChip('C', const Color(0xFFB45309)),
                      if (pid == _myId) _roleChip('YOU', _pink),
                      if (canTap) ...[
                        const SizedBox(width: 6),
                        const Icon(Icons.content_cut_rounded,
                            size: 14, color: Color(0xFFE93D95)),
                      ],
                    ]),
                  ),
                  if (pend > 0) ...[
                    Text('⏳$pend',
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFB45309))),
                    const SizedBox(width: 10),
                  ],
                  Text('${p['wins'] ?? 0}W',
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF15803D))),
                  const SizedBox(width: 10),
                  Text('${p['losses'] ?? 0}L',
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFB91C1C))),
                ]),
              ),
            );
          }),
      ]);
    }

    final canPlay = status == 'live' && _mySide.isNotEmpty;
    return [
      _sectionHead('Players'),
      if (canPlay)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            _iAmCaptain
                ? 'Tap the player of your team (✂️) who cut a kite. The other team approves or rejects, then the score updates.'
                : 'Tap your own name (✂️) when you cut a kite. The other team approves or rejects, then the score updates.',
            style: const TextStyle(fontSize: 11.5, color: Color(0xFF9E9E9E)),
          ),
        ),
      _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (_mySide == 'opponent') ...[
          teamBlock('opponent', _tname(op)),
          teamBlock('challenger', _tname(ch)),
        ] else ...[
          teamBlock('challenger', _tname(ch)),
          teamBlock('opponent', _tname(op)),
        ],
      ])),
      const SizedBox(height: 4),
    ];
  }

  // ── cut row ───────────────────────────────────────────────────────────────
  Widget _cutRow(Map<String, dynamic> c, Map<String, dynamic> ch,
      Map<String, dynamic> op, Map<String, dynamic> m) {
    final byCh  = c['claimedByTeam'].toString() == (ch['id'] ?? '').toString();
    final team  = byCh ? _tname(ch) : _tname(op);
    final st    = (c['status'] ?? '').toString();
    final reason = (c['rejectionReason'] ?? '').toString();
    final claimer = c['claimedBy'] is Map
        ? (c['claimedBy']['name'] ?? '').toString()
        : '';
    String namesOf(dynamic v) => BattleService.asList(v)
        .map((e) => (e['name'] ?? '').toString())
        .where((e) => e.isNotEmpty)
        .join(' + ');
    final winnersText = namesOf(c['winners']);
    final losersText  = namesOf(c['losers']);

    final col = st == 'approved'
        ? const Color(0xFF15803D)
        : st == 'rejected'
            ? const Color(0xFFB91C1C)
            : const Color(0xFFB45309);
    final bg = st == 'approved'
        ? const Color(0xFFDCFCE7)
        : st == 'rejected'
            ? const Color(0xFFFEE2E2)
            : const Color(0xFFFFF3CD);

    // Can I respond to this cut? -> opposing captain OR the defeated player (server decides)
    final canRespond = m['status'] == 'live' && st == 'pending' && c['canRespond'] == true;
    final claimerRole = (c['claimedByRole'] ?? 'captain').toString();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.content_cut_rounded, size: 18, color: col),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  winnersText.isNotEmpty && losersText.isNotEmpty
                      ? '$winnersText cut $losersText\'s kite'
                      : winnersText.isNotEmpty
                          ? '$winnersText cut a kite'
                          : '$team claimed a cut',
                  style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1A1A1A))),
              Text(
                [
                  team,
                  if (claimer.isNotEmpty) 'by $claimer ($claimerRole)',
                  _ago(c['createdAt']),
                  if (st == 'rejected' && reason.isNotEmpty) 'Reason: $reason',
                ].where((e) => e.isNotEmpty).join(' • '),
                style: const TextStyle(
                    fontSize: 11.5, color: Color(0xFF9E9E9E)),
              ),
            ]),
          ),
          // Status pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
                color: bg, borderRadius: BorderRadius.circular(10)),
            child: Text(
              st.isEmpty
                  ? ''
                  : st[0].toUpperCase() + st.substring(1),
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: col),
            ),
          ),
        ]),
        // Approve / Reject buttons
        if (canRespond) ...[
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            _smallBtn('Reject', Colors.redAccent, false,
                _busy
                    ? null
                    : () => _rejectCut((c['id'] ?? '').toString())),
            const SizedBox(width: 8),
            _smallBtn('Approve ✓', const Color(0xFF15803D), true,
                _busy
                    ? null
                    : () => _act(() => BattleService.respondCut(
                          widget.matchId,
                          (c['id'] ?? '').toString(),
                          approve: true,
                        ))),
          ]),
        ],
      ]),
    );
  }

  // ── small helpers ─────────────────────────────────────────────────────────
  Widget _sectionHead(String label) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(label,
            style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: Color(0xFF1A1A1A))),
      );

  Widget _card(Widget child) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3))
          ],
        ),
        child: child,
      );

  Widget _statusPill(String status) {
    final label = status == 'live'
        ? 'LIVE'
        : status == 'final'
            ? 'FINAL'
            : status == 'accepted'
                ? 'ACCEPTED'
                : status == 'cancelled'
                    ? 'CANCELLED'
                    : 'PENDING';
    final color = status == 'live'
        ? const Color(0xFFEF4444)
        : status == 'final'
            ? const Color(0xFF6366F1)
            : status == 'accepted'
                ? const Color(0xFF15803D)
                : const Color(0xFFB45309);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        CircleAvatar(radius: 3, backgroundColor: color),
        const SizedBox(width: 5),
        Text(label,
            style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w900,
                color: color)),
      ]),
    );
  }

  /// Team picture. Uses the team's uploaded logo (URL or base64);
  /// if there is none (or it fails to load) a team icon on a gradient is shown.
  Widget _avatar(Map<String, dynamic> t, double size) {
    final name = (t['name'] ?? '').toString();
    // team logo first, otherwise the captain's profile photo, otherwise the team icon
    final logoRaw  = (t['logo']  ?? '').toString().trim();
    final photoRaw = (t['photo'] ?? '').toString().trim();
    final logo = logoRaw.isNotEmpty ? logoRaw : photoRaw;
    final radius = BorderRadius.circular(size * 0.28);
    final cols = [
      [const Color(0xFFE93D95), const Color(0xFFA64CF5)],
      [const Color(0xFF6366F1), const Color(0xFF4338CA)],
      [const Color(0xFF10B981), const Color(0xFF047857)],
      [const Color(0xFFF59E0B), const Color(0xFFD97706)],
    ][name.isNotEmpty ? name.codeUnitAt(0) % 4 : 0];

    Widget fallback() => Container(
          width: size, height: size,
          decoration: BoxDecoration(
            gradient: LinearGradient(
                colors: cols, begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: radius,
          ),
          alignment: Alignment.center,
          child: Icon(Icons.groups_rounded, color: Colors.white, size: size * 0.58),
        );

    if (logo.isEmpty) return fallback();
    Widget? img;
    if (logo.startsWith('data:image')) {
      try {
        img = Image.memory(base64Decode(logo.split(',').last),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => fallback());
      } catch (_) {}
    } else if (logo.startsWith('http')) {
      img = Image.network(logo,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback(),
          loadingBuilder: (c, child, p) => p == null ? child : fallback());
    }
    if (img == null) return fallback();
    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(width: size, height: size, child: img),
    );
  }

  Widget _readyDot(bool ready) => CircleAvatar(
        radius: 5,
        backgroundColor:
            ready ? const Color(0xFF15803D) : const Color(0xFFB45309),
      );

  Widget _bigBtn(String label, IconData icon, VoidCallback? onTap,
      {bool outline = false, bool danger = false}) {
    final color =
        danger ? Colors.redAccent : _pink;
    if (outline) {
      return OutlinedButton.icon(
        onPressed: _busy ? null : onTap,
        icon: Icon(icon, size: 18),
        label: Text(label,
            style: const TextStyle(fontWeight: FontWeight.w800)),
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: color, width: 1.5),
          minimumSize: const Size(double.infinity, 50),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        gradient: onTap != null
            ? const LinearGradient(
                colors: [Color(0xFFE93D95), Color(0xFFA64CF5)])
            : null,
        color: onTap == null ? const Color(0xFFEEEEEE) : null,
        borderRadius: BorderRadius.circular(14),
      ),
      child: ElevatedButton.icon(
        onPressed: _busy ? null : onTap,
        icon: Icon(icon, size: 18),
        label: Text(label,
            style: const TextStyle(fontWeight: FontWeight.w800)),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor:
              onTap != null ? Colors.white : const Color(0xFF9E9E9E),
          disabledBackgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          minimumSize: const Size(double.infinity, 50),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
    );
  }

  Widget _smallBtn(String label, Color color, bool filled,
      VoidCallback? onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: filled ? color : Colors.transparent,
          border: Border.all(color: color, width: 1.5),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(label,
            style: TextStyle(
                color: filled ? Colors.white : color,
                fontWeight: FontWeight.w800,
                fontSize: 12.5)),
      ),
    );
  }

  String _tname(dynamic t) =>
      t is Map ? (t['name'] ?? '').toString() : '';

  String _fmt(dynamic iso) {
    final d = DateTime.tryParse((iso ?? '').toString())?.toLocal();
    if (d == null) return '';
    const days   = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
    const months = ['Jan','Feb','Mar','Apr','May','Jun',
                    'Jul','Aug','Sep','Oct','Nov','Dec'];
    final h    = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final min  = d.minute.toString().padLeft(2, '0');
    final ampm = d.hour < 12 ? 'AM' : 'PM';
    return '${days[d.weekday - 1]}, ${d.day} ${months[d.month - 1]} • $h:$min $ampm';
  }

  String _ago(dynamic iso) {
    final d = DateTime.tryParse((iso ?? '').toString())?.toLocal();
    if (d == null) return '';
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}

class _InfoRow {
  final String key;
  final String value;
  const _InfoRow(this.key, this.value);
}


// ════════════════════════════════════════════════════════════════════════════
// Bout sheet — the captain picks who won (own team) and who lost (opposing team)
// ════════════════════════════════════════════════════════════════════════════
class _BoutSheet extends StatefulWidget {
  final String myTeamName;
  final String oppTeamName;
  final List<Map<String, dynamic>> myPlayers;
  final List<Map<String, dynamic>> oppPlayers;
  // Set for a normal player: the winner is always themselves
  final String? lockedWinnerId;
  final String? lockedWinnerName;

  const _BoutSheet({
    required this.myTeamName,
    required this.oppTeamName,
    required this.myPlayers,
    required this.oppPlayers,
    this.lockedWinnerId,
    this.lockedWinnerName,
  });

  @override
  State<_BoutSheet> createState() => _BoutSheetState();
}

class _BoutSheetState extends State<_BoutSheet> {
  static const _pink   = Color(0xFFE93D95);
  static const _purple = Color(0xFFA64CF5);

  final Set<String> _winners = {};
  final Set<String> _losers  = {};

  bool get _locked => widget.lockedWinnerId != null && widget.lockedWinnerId!.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (_locked) _winners.add(widget.lockedWinnerId!);
  }

  bool get _canSubmit => _winners.isNotEmpty;

  Widget _group(String title, String sub, List<Map<String, dynamic>> players,
      Set<String> selected, Color accent) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title,
          style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: Color(0xFF1A1A1A))),
      const SizedBox(height: 2),
      Text(sub,
          style: const TextStyle(fontSize: 12, color: Color(0xFF9E9E9E))),
      const SizedBox(height: 8),
      if (players.isEmpty)
        const Text('No players found in this team.',
            style: TextStyle(fontSize: 12.5, color: Color(0xFF9E9E9E)))
      else
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in players)
            FilterChip(
              label: Text((p['name'] ?? '').toString()),
              selected: selected.contains(p['id'].toString()),
              selectedColor: accent.withValues(alpha: 0.18),
              checkmarkColor: accent,
              labelStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: selected.contains(p['id'].toString())
                      ? accent
                      : const Color(0xFF444444)),
              onSelected: (v) => setState(() {
                final id = p['id'].toString();
                v ? selected.add(id) : selected.remove(id);
              }),
            ),
        ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(
          20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(
                      color: const Color(0xFFDDDDDD),
                      borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 14),
              const Text('Kite Cut Claim ✂️',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF1A1A1A))),
              const SizedBox(height: 4),
              Text(
                  _locked
                      ? 'You cut a kite. Optionally pick whose kite it was; the other team will approve or reject.'
                      : 'Pick the player of your team who cut a kite. The other team will approve or reject.',
                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF9E9E9E))),
              const SizedBox(height: 16),
              if (_locked)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                      '${widget.myTeamName} — cut by: ${(widget.lockedWinnerName ?? '').isEmpty ? 'You' : '${widget.lockedWinnerName} (you)'}',
                      style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF15803D))),
                )
              else
                _group('${widget.myTeamName} — who cut the kite',
                    'Player(s) of our team who made the cut',
                    widget.myPlayers, _winners, const Color(0xFF15803D)),
              const SizedBox(height: 16),
              _group('${widget.oppTeamName} — whose kite? (optional)',
                  'Optional: the opposing player whose kite was cut',
                  widget.oppPlayers, _losers, const Color(0xFFB91C1C)),
              const SizedBox(height: 20),
              GestureDetector(
                onTap: _canSubmit
                    ? () => Navigator.pop(context, {
                          'winners': _winners.toList(),
                          'losers': _losers.toList(),
                        })
                    : null,
                child: Container(
                  width: double.infinity, height: 52,
                  decoration: BoxDecoration(
                    gradient: _canSubmit
                        ? const LinearGradient(colors: [_pink, _purple])
                        : null,
                    color: _canSubmit ? null : const Color(0xFFEEEEEE),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: Text('Send claim',
                      style: TextStyle(
                          color: _canSubmit
                              ? Colors.white
                              : const Color(0xFF9E9E9E),
                          fontWeight: FontWeight.w900,
                          fontSize: 15)),
                ),
              ),
              const SizedBox(height: 4),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel',
                      style: TextStyle(color: Color(0xFF9E9E9E))),
                ),
              ),
            ]),
      ),
    );
  }
}


// ════════════════════════════════════════════════════════════════════════════
// Opponent picker sheet — shown when captain taps one of their own players
// to quickly pick which opponent player was defeated
// ════════════════════════════════════════════════════════════════════════════
class _OpponentPickerSheet extends StatelessWidget {
  final String winnerName;
  final String oppTeamName;
  final List<Map<String, dynamic>> oppPlayers;
  final Map<String, Map<String, dynamic>> statsMap;

  const _OpponentPickerSheet({
    required this.winnerName,
    required this.oppTeamName,
    required this.oppPlayers,
    required this.statsMap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.75),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle
          Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                    color: const Color(0xFFDDDDDD),
                    borderRadius: BorderRadius.circular(2)),
              ),
            ),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Who was defeated? ✂️',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF1A1A1A))),
              const SizedBox(height: 4),
              RichText(
                text: TextSpan(
                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF9E9E9E)),
                  children: [
                    const TextSpan(text: 'Select the '),
                    TextSpan(
                        text: oppTeamName,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFB91C1C))),
                    const TextSpan(text: ' player whose kite was cut by '),
                    TextSpan(
                        text: winnerName,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF15803D))),
                    const TextSpan(text: '.'),
                  ],
                ),
              ),
            ]),
          ),
          const Divider(height: 20, indent: 16, endIndent: 16),
          // Player list
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              itemCount: oppPlayers.length,
              itemBuilder: (ctx, i) {
                final p = oppPlayers[i];
                final pid = (p['id'] ?? '').toString();
                final pname = (p['name'] ?? '').toString();
                final stat = statsMap[pid];
                final wins   = stat?['wins']   as int? ?? 0;
                final losses = stat?['losses'] as int? ?? 0;
                final hasStats = wins > 0 || losses > 0;

                return GestureDetector(
                  onTap: () => Navigator.pop(ctx, {'id': pid, 'name': pname}),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF5F5),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: const Color(0xFFFECACA), width: 1),
                    ),
                    child: Row(children: [
                      // Avatar
                      Container(
                        width: 36,
                        height: 36,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFFB91C1C), Color(0xFFDC2626)],
                          ),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          pname.isNotEmpty ? pname[0].toUpperCase() : '?',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 14),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(pname,
                            style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1A1A1A))),
                      ),
                      if (hasStats) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text('${wins}W',
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF15803D))),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEE2E2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text('${losses}L',
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFFB91C1C))),
                        ),
                        const SizedBox(width: 6),
                      ],
                      const Icon(Icons.chevron_right_rounded,
                          color: Color(0xFFB91C1C), size: 20),
                    ]),
                  ),
                );
              },
            ),
          ),
          // Cancel
          Padding(
            padding: EdgeInsets.fromLTRB(
                16, 0, 16, MediaQuery.of(context).viewInsets.bottom + 12),
            child: Center(
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel',
                    style: TextStyle(color: Color(0xFF9E9E9E))),
              ),
            ),
          ),
        ],
      ),
    );
  }
}


// ════════════════════════════════════════════════════════════════════════════
// Reject-cut dialog (its own controller, so it is not disposed too early)
// ════════════════════════════════════════════════════════════════════════════
class _RejectCutDialog extends StatefulWidget {
  const _RejectCutDialog();

  @override
  State<_RejectCutDialog> createState() => _RejectCutDialogState();
}

class _RejectCutDialogState extends State<_RejectCutDialog> {
  final TextEditingController _ctl = TextEditingController();

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Reject the cut?',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
      content: TextField(
        controller: _ctl,
        maxLines: 2,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
            labelText: 'Reason (optional)', border: OutlineInputBorder()),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Back',
                style: TextStyle(color: Color(0xFF9E9E9E)))),
        TextButton(
            onPressed: () => Navigator.pop(context, _ctl.text.trim()),
            child: const Text('Reject',
                style: TextStyle(
                    color: Colors.redAccent, fontWeight: FontWeight.w800))),
      ],
    );
  }
}
