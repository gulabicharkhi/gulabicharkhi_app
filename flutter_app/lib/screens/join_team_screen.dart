import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../utils/app_theme.dart';
import '../services/team_service.dart';
import '../widgets/team_widgets.dart';
import 'team_detail_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Join a Team Screen  —  Browse | Code | Scan
// As per the screenshot:
//   Browse : search bar, teams list (Ready badge, Join button, location, count)
//   Code   : 6-char invite code input → Find team → Join
//   Scan   : live QR scanner (mobile_scanner ^5.2.3 in pubspec.yaml) -> shows the team -> Join
// Code + Scan join the team IMMEDIATELY (the invite code / QR is shared by the captain).
// Browse > Join sends a request to the captain (server flag PUBLIC_JOIN_NEEDS_APPROVAL).
// ─────────────────────────────────────────────────────────────────────────────
class JoinTeamScreen extends StatefulWidget {
  const JoinTeamScreen({super.key});

  @override
  State<JoinTeamScreen> createState() => _JoinTeamScreenState();
}

class _JoinTeamScreenState extends State<JoinTeamScreen>
    with SingleTickerProviderStateMixin {
  static const _pink   = Color(0xFFDD7BDF);
  static const _purple = Color(0xFFB3BFFF);

  late final TabController _tabCtrl;
  bool _busy = false;

  // ── Browse ──────────────────────────────────────────────────────────────
  final _searchCtl = TextEditingController();
  Timer? _debounce;
  bool _listLoading = true;
  List<Map<String, dynamic>> _teams = [];
  bool _hasMore = false;
  int _page = 1;
  bool _loadingMore = false;
  final _scrollCtl = ScrollController();

  // ── Code ────────────────────────────────────────────────────────────────
  final _codeCtl = TextEditingController();
  final _codeFocus = FocusNode();
  bool _finding  = false;
  Map<String, dynamic>? _foundTeam;
  String? _foundCode; // the code the found team was looked up with (used for the Join button)
  String? _lastQueried; // the last code sent to the server (so the same code is not searched again and again)
  String? _codeError;

  // ── Scan ────────────────────────────────────────────────────────────────
  bool _scanActive  = false;
  bool _scanHandled = false; // scan already done, do not repeat

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _tabCtrl.addListener(() {
      if (!_tabCtrl.indexIsChanging) {
        setState(() {
          if (_tabCtrl.index == 2) {
            _scanActive  = true;
            _scanHandled = false;
          } else {
            _scanActive = false;
          }
        });
        if (_tabCtrl.index == 1) {
          // open the keyboard as soon as the Code tab is shown
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _foundTeam == null) _codeFocus.requestFocus();
          });
        } else {
          FocusScope.of(context).unfocus();
        }
      }
    });
    _codeCtl.addListener(() {
      setState(() {
        // typing a new code clears the old result
        if (_foundTeam != null && _codeCtl.text.trim().toUpperCase() != _foundCode) {
          _foundTeam = null;
          _foundCode = null;
        }
        _codeError = null;
      });
      // 6 characters typed / pasted -> look the team up automatically
      final t = _codeCtl.text.trim();
      if (t.length != 6) {
        _lastQueried = null;
      } else if (!_finding && _cleanCode(t) != _lastQueried) {
        _findByCode();
      }
    });
    _codeFocus.addListener(() { if (mounted) setState(() {}); });
    _scrollCtl.addListener(_onScroll);
    _loadTeams(reset: true);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _debounce?.cancel();
    _searchCtl.dispose();
    _codeCtl.dispose();
    _codeFocus.dispose();
    _scrollCtl.dispose();
    super.dispose();
  }

  // ── Browse helpers ───────────────────────────────────────────────────────
  Future<void> _loadTeams({bool reset = false}) async {
    if (reset) {
      setState(() { _listLoading = true; _page = 1; _teams = []; });
    }
    final res = await TeamService.browse(q: _searchCtl.text.trim(), page: _page);
    if (!mounted) return;
    final fetched = TeamService.asList(res['teams']);
    setState(() {
      if (reset) {
        _teams = fetched;
      } else {
        _teams.addAll(fetched);
      }
      _hasMore     = res['hasMore'] == true;
      _listLoading = false;
      _loadingMore = false;
    });
  }

  void _onScroll() {
    if (_loadingMore || !_hasMore) return;
    if (_scrollCtl.position.pixels >= _scrollCtl.position.maxScrollExtent - 200) {
      setState(() { _page++; _loadingMore = true; });
      _loadTeams();
    }
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 380), () => _loadTeams(reset: true));
  }

  // ── Join ─────────────────────────────────────────────────────────────────
  Future<void> _join({String? teamId, String? inviteCode}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final res = await TeamService.join(teamId: teamId, inviteCode: inviteCode);
    if (!mounted) return;
    setState(() => _busy = false);

    if (res['success'] != true) {
      _snack(res['message'] ?? 'Could not join team', error: true);
      return;
    }
    _snack(res['message'] ?? 'Done!');
    if (res['joined'] == true) {
      Navigator.pop(context, TeamService.asMap(res['team']));
    } else {
      // Request sent — show "Requested" in the list
      setState(() {
        for (final t in _teams) {
          if (t['id'].toString() == teamId) t['requested'] = true;
        }
        if (_foundTeam != null && _foundTeam!['id'].toString() == teamId) {
          _foundTeam = {..._foundTeam!, 'requested': true};
        }
      });
    }
  }

  Future<void> _cancelRequest(String teamId) async {
    final res = await TeamService.cancelRequest(teamId);
    if (!mounted) return;
    if (res['success'] == true) {
      setState(() {
        for (final t in _teams) {
          if (t['id'].toString() == teamId) t['requested'] = false;
        }
      });
    } else {
      _snack(res['message'] ?? 'Could not cancel', error: true);
    }
  }

  // ── Code tab ─────────────────────────────────────────────────────────────
  /// "ab12/cd" / full link / lowercase -> clean 6 character code, or null
  String? _cleanCode(String raw) {
    var c = raw.trim();
    final q = c.indexOf('?');
    if (q >= 0) c = c.substring(0, q);
    final parts = c.split('/').where((e) => e.isNotEmpty).toList();
    c = parts.isEmpty ? '' : parts.last;
    c = c.toUpperCase();
    return RegExp(r'^[A-Z0-9]{6}$').hasMatch(c) ? c : null;
  }

  Future<void> _findByCode([String? override]) async {
    final code = _cleanCode(override ?? _codeCtl.text);
    if (code == null) {
      setState(() { _foundTeam = null; _foundCode = null; _codeError = 'The invite code has 6 letters / numbers.'; });
      return;
    }
    if (_finding) return;
    FocusScope.of(context).unfocus();
    _lastQueried = code;
    setState(() { _finding = true; _foundTeam = null; _foundCode = null; _codeError = null; });
    final res = await TeamService.findByCode(code);
    if (!mounted) return;
    setState(() {
      _finding = false;
      if (res['success'] == true && res['team'] is Map) {
        _foundTeam = TeamService.asMap(res['team']);
        _foundCode = code;
      } else {
        _codeError = (res['message'] ?? 'Team not found').toString();
      }
    });
  }

  Future<void> _pasteCode() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final code = _cleanCode(data?.text ?? '');
    if (code == null) {
      _snack('No invite code found on the clipboard', error: true);
      return;
    }
    _codeCtl.text = code; // the listener finds the team
    if (_codeCtl.text == code && _cleanCode(code) != _lastQueried) _findByCode(code);
  }

  // ── Scan result handler ───────────────────────────────────────────────────
  Future<void> _onScannedCode(String raw) async {
    if (_scanHandled) return;
    // The QR contains either just the code or the full link (gulabicharkhi://join/CODE or https://.../join/CODE)
    final code = _cleanCode(raw);
    if (code == null) {
      _snack('This QR is not a Gulabi Charkhi team code', error: true);
      return; // keep scanning
    }
    setState(() { _scanHandled = true; _scanActive = false; });
    HapticFeedback.mediumImpact();
    _lastQueried = code;       // the lookup below is started explicitly (not by the text listener)
    _codeCtl.text = code;      // fills the 6 boxes
    _tabCtrl.animateTo(1);
    _lastQueried = null;
    await _findByCode(code);
  }

  // Join with the invite code (always immediate)
  Future<void> _joinFound() async {
    final code = _foundCode;
    if (code == null) return;
    await _join(inviteCode: code);
  }

  // ── Open team detail ──────────────────────────────────────────────────────
  Future<void> _openTeam(Map<String, dynamic> t) async {
    final joined = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => TeamDetailScreen(teamId: t['id'].toString())),
    );
    if (joined != null && mounted) {
      Navigator.pop(context, joined);
    } else if (mounted) {
      _loadTeams(reset: true);
    }
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? Colors.redAccent : null,
      ));
  }

  // ── BUILD ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPal.soft,
      body: Column(
        children: [
          _header(),
          _tabBar(),
          Expanded(
            child: TabBarView(
              controller: _tabCtrl,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _browseTab(),
                _codeTab(),
                _scanTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Header (gradient) ─────────────────────────────────────────────────────
  Widget _header() {
    final top = MediaQuery.of(context).padding.top;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(16, top + 12, 16, 18),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFDD7BDF), Color(0xFFB3BFFF)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.maybePop(context),
            child: Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
            ),
          ),
          const SizedBox(width: 12),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Join a Team',
                  style: TextStyle(color: Colors.white, fontSize: 20,
                      fontWeight: FontWeight.w900)),
              Text('Browse, scan, or enter a code',
                  style: TextStyle(color: Colors.white70, fontSize: 12.5)),
            ],
          ),
        ],
      ),
    );
  }

  // ── Tab bar (Browse | # Code | QR Scan) ──────────────────────────────────
  Widget _tabBar() {
    return Container(
      color: AppPal.card,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Container(
        decoration: BoxDecoration(
          color: AppPal.tintPurple,
          borderRadius: const BorderRadius.all(Radius.circular(16)),
        ),
        padding: const EdgeInsets.all(4),
        child: TabBar(
          controller: _tabCtrl,
          indicator: const BoxDecoration(
            gradient: LinearGradient(colors: [_pink, _purple]),
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
          indicatorSize: TabBarIndicatorSize.tab,
          labelColor: Colors.white,
          unselectedLabelColor: _purple,
          labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          dividerColor: Colors.transparent,
          tabs: const [
            Tab(icon: Icon(Icons.search_rounded, size: 15), text: 'Browse',
                iconMargin: EdgeInsets.only(bottom: 2)),
            Tab(icon: Icon(Icons.tag_rounded, size: 15), text: 'Code',
                iconMargin: EdgeInsets.only(bottom: 2)),
            Tab(icon: Icon(Icons.qr_code_scanner_rounded, size: 15), text: 'Scan',
                iconMargin: EdgeInsets.only(bottom: 2)),
          ],
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // BROWSE TAB
  // ══════════════════════════════════════════════════════════════════════════
  Widget _browseTab() {
    return Column(children: [
      // Search bar
      Container(
        color: AppPal.card,
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: TextField(
          controller: _searchCtl,
          onChanged: _onSearchChanged,
          decoration: InputDecoration(
            hintText: 'Search teams, regions, tags...',
            hintStyle: const TextStyle(fontSize: 13.5, color: Color(0xFFBBBBBB)),
            prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFFBBBBBB), size: 20),
            filled: true,
            fillColor: AppPal.soft,
            contentPadding: const EdgeInsets.symmetric(vertical: 10),
            border: const OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(14)),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ),
      // List
      Expanded(
        child: _listLoading
            ? const Center(child: CircularProgressIndicator(color: _pink))
            : RefreshIndicator(
                color: _pink,
                onRefresh: () => _loadTeams(reset: true),
                child: _teams.isEmpty
                    ? ListView(padding: const EdgeInsets.all(24), children: const [
                        EmptyState(
                          icon: Icons.groups_outlined,
                          title: 'No teams found',
                          message: 'Try a different search, use an invite code, or create your own team.',
                        ),
                      ])
                    : ListView.builder(
                        controller: _scrollCtl,
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                        itemCount: _teams.length + (_hasMore ? 1 : 0),
                        itemBuilder: (_, i) {
                          if (i == _teams.length) {
                            return const Padding(
                              padding: EdgeInsets.all(16),
                              child: Center(child: CircularProgressIndicator(color: _pink)),
                            );
                          }
                          return _browseRow(_teams[i]);
                        },
                      ),
              ),
      ),
    ]);
  }

  Widget _browseRow(Map<String, dynamic> t) {
    final id        = t['id'].toString();
    final isFull    = t['status'] == 'full';
    final requested = t['requested'] == true;

    final Widget btn;
    if (requested) {
      btn = _chip('Requested', onTap: () => _cancelRequest(id), outlined: true);
    } else if (isFull) {
      btn = _chip('Full', disabled: true);
    } else {
      btn = _chip('Join', filled: true, onTap: _busy ? null : () => _join(teamId: id));
    }

    final name   = (t['name']   ?? '').toString();
    final tag    = (t['tag']    ?? '').toString();
    final region = (t['region'] ?? t['city'] ?? '').toString();
    final about  = (t['about']  ?? '').toString();
    final count  = t['memberCount'] ?? 0;
    final max    = t['maxMembers']  ?? 10;
    final logo   = t['logo']?.toString();

    return GestureDetector(
      onTap: () => _openTeam(t),
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: AppPal.card,
          borderRadius: const BorderRadius.all(Radius.circular(16)),
        ),
        padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
        child: Row(children: [
          // Avatar
          TeamAvatar(name: name, tag: tag, logo: logo, size: 50),
          const SizedBox(width: 12),
          // Info
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Name + Ready badge
              Row(children: [
                Flexible(
                  child: Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800,
                          color: AppPal.text)),
                ),
                const SizedBox(width: 6),
                _readyBadge(isFull),
              ]),
              // About (if any)
              if (about.isNotEmpty)
                Text(about,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF999999))),
              const SizedBox(height: 2),
              // Location + members
              Row(children: [
                if (region.isNotEmpty) ...[
                  const Icon(Icons.location_on_outlined, size: 12, color: Color(0xFF999999)),
                  const SizedBox(width: 2),
                  Flexible(
                    child: Text(region,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF999999))),
                  ),
                  const Text(' · ', style: TextStyle(color: Color(0xFF999999))),
                ],
                const Icon(Icons.group_outlined, size: 12, color: Color(0xFF999999)),
                const SizedBox(width: 2),
                Text('$count/$max',
                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF999999))),
              ]),
            ],
          )),
          const SizedBox(width: 10),
          btn,
        ]),
      ),
    );
  }

  // "Ready" / "Full" badge — green "Ready" as per the screenshot
  Widget _readyBadge(bool full) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: full ? AppPal.redBg : AppPal.greenBg,
        borderRadius: const BorderRadius.all(Radius.circular(8)),
      ),
      child: Text(
        full ? 'Full' : 'Ready',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: full ? Colors.redAccent : AppPal.green,
        ),
      ),
    );
  }

  // Join / Requested / Full chip button
  Widget _chip(
    String label, {
    VoidCallback? onTap,
    bool filled = false,
    bool outlined = false,
    bool disabled = false,
  }) {
    final bg = disabled
        ? AppPal.line
        : filled
            ? _pink
            : AppPal.card;
    final fg = disabled
        ? const Color(0xFFAAAAAA)
        : filled
            ? Colors.white
            : _pink;

    return GestureDetector(
      onTap: disabled ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.all(Radius.circular(12)),
          border: outlined || (!filled && !disabled)
              ? Border.all(color: _pink, width: 1.3)
              : null,
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 12.5, fontWeight: FontWeight.w700, color: fg)),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // CODE TAB
  // The 6 boxes are only the "display"; a real (invisible) TextField sits on top of them,
  // so the keyboard opens, typing / paste works, and the 6th character searches automatically.
  // ══════════════════════════════════════════════════════════════════════════
  Widget _codeTab() {
    final ready = _cleanCode(_codeCtl.text) != null;
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      children: [
        Container(
          decoration: BoxDecoration(
            color: AppPal.card,
            borderRadius: const BorderRadius.all(Radius.circular(16)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: Column(children: [
            Container(
              width: 56, height: 56,
              decoration: BoxDecoration(
                color: AppPal.tintPurple,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.tag_rounded, color: _purple, size: 28),
            ),
            const SizedBox(height: 14),
            Text('Got an invite code?',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900,
                    color: AppPal.text)),
            const SizedBox(height: 6),
            const Text(
              'Type the 6-character code shared by the captain — the team shows up and you can join in one tap.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: Color(0xFF999999), height: 1.4),
            ),
            const SizedBox(height: 20),
            _codeBoxes(),
            const SizedBox(height: 14),
            TextButton.icon(
              onPressed: _pasteCode,
              icon: const Icon(Icons.content_paste_rounded, size: 16, color: _purple),
              label: const Text('Paste code',
                  style: TextStyle(color: _purple, fontWeight: FontWeight.w700, fontSize: 13)),
            ),
            const SizedBox(height: 4),
            AnimatedOpacity(
              opacity: ready ? 1.0 : 0.4,
              duration: const Duration(milliseconds: 200),
              child: GestureDetector(
                onTap: ready && !_finding ? () => _findByCode() : null,
                child: Container(
                  height: 50,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(colors: [_pink, _purple]),
                    borderRadius: BorderRadius.all(Radius.circular(14)),
                  ),
                  alignment: Alignment.center,
                  child: _finding
                      ? const SizedBox(
                          width: 22, height: 22,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                      : const Text('Find Team',
                          style: TextStyle(color: Colors.white,
                              fontWeight: FontWeight.w800, fontSize: 15)),
                ),
              ),
            ),
            if (_codeError != null) ...[
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 16),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(_codeError!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
                ),
              ]),
            ],
          ]),
        ),

        if (_foundTeam != null) ...[
          const SizedBox(height: 20),
          _sectionLabel('Team found! 🎉'),
          const SizedBox(height: 8),
          _foundCard(_foundTeam!),
        ],
      ],
    );
  }

  /// Result of the code / QR lookup: team info + a big "Join team" button (joins immediately)
  Widget _foundCard(Map<String, dynamic> t) {
    final name   = (t['name']   ?? '').toString();
    final tag    = (t['tag']    ?? '').toString();
    final region = (t['region'] ?? t['city'] ?? '').toString();
    final about  = (t['about']  ?? '').toString();
    final count  = t['memberCount'] ?? 0;
    final max    = t['maxMembers']  ?? 10;
    final full   = t['status'] == 'full';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppPal.card,
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        border: Border.all(color: _pink.withValues(alpha: 0.35), width: 1.4),
      ),
      child: Column(children: [
        Row(children: [
          TeamAvatar(name: name, tag: tag, logo: t['logo']?.toString(), size: 56),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppPal.text)),
              if (about.isNotEmpty)
                Text(about,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Color(0xFF999999))),
              const SizedBox(height: 4),
              Row(children: [
                if (region.isNotEmpty) ...[
                  const Icon(Icons.location_on_outlined, size: 13, color: Color(0xFF999999)),
                  const SizedBox(width: 2),
                  Flexible(
                    child: Text(region,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: Color(0xFF999999))),
                  ),
                  const Text('  ·  ', style: TextStyle(color: Color(0xFF999999))),
                ],
                const Icon(Icons.group_outlined, size: 13, color: Color(0xFF999999)),
                const SizedBox(width: 2),
                Text('$count/$max', style: const TextStyle(fontSize: 12, color: Color(0xFF999999))),
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        GestureDetector(
          onTap: (_busy || full) ? null : _joinFound,
          child: Container(
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: full ? null : const LinearGradient(colors: [_pink, _purple]),
              color: full ? AppPal.line : null,
              borderRadius: const BorderRadius.all(Radius.circular(14)),
            ),
            child: _busy
                ? const SizedBox(
                    width: 22, height: 22,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                : Text(full ? 'Team is full' : 'Join $name',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: full ? const Color(0xFFAAAAAA) : Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 15)),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => _openTeam(t),
          child: const Text('View team details',
              style: TextStyle(color: _purple, fontWeight: FontWeight.w700, fontSize: 13)),
        ),
      ]),
    );
  }

  /// 6 character boxes + the real (invisible) text field on top
  Widget _codeBoxes() {
    return LayoutBuilder(builder: (context, c) {
      final boxW = ((c.maxWidth - 6 * 6) / 6).clamp(34.0, 46.0).toDouble();
      final text = _codeCtl.text;
      return Stack(
        alignment: Alignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(6, (i) {
              final char = i < text.length ? text[i] : '';
              final active = _codeFocus.hasFocus && i == text.length.clamp(0, 5);
              return Container(
                width: boxW, height: 52,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: char.isNotEmpty ? AppPal.tint : AppPal.soft,
                  borderRadius: const BorderRadius.all(Radius.circular(14)),
                  border: Border.all(
                    color: active
                        ? _pink
                        : char.isNotEmpty
                            ? _pink.withValues(alpha: 0.4)
                            : AppPal.line,
                    width: active ? 2 : 1.2,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  char,
                  style: TextStyle(
                      fontSize: 21, fontWeight: FontWeight.w900, color: AppPal.text),
                ),
              );
            }),
          ),
          // the real input - invisible, covers all the boxes
          Positioned.fill(
            child: Opacity(
              opacity: 0.015,
              child: TextField(
                controller: _codeCtl,
                focusNode: _codeFocus,
                autofocus: false,
                maxLength: 6,
                showCursor: false,
                enableInteractiveSelection: false,
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.characters,
                keyboardType: TextInputType.visiblePassword, // letters + numbers, no suggestions bar
                textInputAction: TextInputAction.search,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
                  UpperCaseTextFormatter(),
                ],
                onSubmitted: (_) => _findByCode(),
                onTap: () => setState(() {}),
                decoration: const InputDecoration(
                  counterText: '',
                  border: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                ),
                style: const TextStyle(color: Colors.transparent),
              ),
            ),
          ),
        ],
      );
    });
  }

  // ══════════════════════════════════════════════════════════════════════════
  // SCAN TAB
  // ══════════════════════════════════════════════════════════════════════════
  Widget _scanTab() {
    return _ScanTabView(
      active: _scanActive,
      onScanned: _onScannedCode,
      finding: _finding,
      onUseCode: () => _tabCtrl.animateTo(1),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(text,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
              color: Color(0xFF8B7F8E))),
    );
  }
}

/// Upper-cases everything typed into the code field
class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: newValue.text.toUpperCase());
}

// ════════════════════════════════════════════════════════════════════════════
// SCAN TAB VIEW  —  live camera QR scanner (mobile_scanner ^5.2.3)
//   pubspec.yaml      : mobile_scanner: ^5.2.3
//   iOS Info.plist    : NSCameraUsageDescription
//   Android           : minSdkVersion 21+ (the CAMERA permission is added by the plugin)
// The camera runs ONLY while this tab is open.
// ════════════════════════════════════════════════════════════════════════════
class _ScanTabView extends StatelessWidget {
  final bool active;
  final Future<void> Function(String code) onScanned;
  final bool finding;
  final VoidCallback onUseCode;

  const _ScanTabView({
    required this.active,
    required this.onScanned,
    required this.finding,
    required this.onUseCode,
  });

  @override
  Widget build(BuildContext context) {
    if (finding) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFFDD7BDF)));
    }
    if (!active) return Container(color: AppPal.text);
    return _ScannerBox(onScanned: onScanned, onUseCode: onUseCode);
  }
}

class _ScannerBox extends StatefulWidget {
  final Future<void> Function(String code) onScanned;
  final VoidCallback onUseCode;
  const _ScannerBox({required this.onScanned, required this.onUseCode});

  @override
  State<_ScannerBox> createState() => _ScannerBoxState();
}

class _ScannerBoxState extends State<_ScannerBox> {
  static const _pink   = Color(0xFFDD7BDF);
  static const _purple = Color(0xFFB3BFFF);

  final _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );
  bool _torch = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    for (final b in capture.barcodes) {
      final raw = b.rawValue;
      if (raw != null && raw.isNotEmpty) {
        widget.onScanned(raw);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          controller: _controller,
          onDetect: _onDetect,
        ),
        Center(
          child: SizedBox(
            width: 230,
            height: 230,
            child: CustomPaint(painter: _QRFramePainter()),
          ),
        ),
        Positioned(
          top: 16,
          right: 16,
          child: GestureDetector(
            onTap: () async {
              await _controller.toggleTorch();
              if (mounted) setState(() => _torch = !_torch);
            },
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), shape: BoxShape.circle),
              child: Icon(_torch ? Icons.flash_on_rounded : Icons.flash_off_rounded, color: Colors.white),
            ),
          ),
        ),
        Positioned(
          bottom: 48,
          left: 0,
          right: 0,
          child: Column(children: [
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 32),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.5),
                borderRadius: const BorderRadius.all(Radius.circular(16)),
              ),
              child: const Text(
                'Point the camera at the team QR code — it scans automatically',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 13.5, height: 1.4),
              ),
            ),
            const SizedBox(height: 14),
            GestureDetector(
              onTap: widget.onUseCode,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(colors: [_pink, _purple]),
                  borderRadius: BorderRadius.all(Radius.circular(14)),
                ),
                child: const Text(
                  '# Enter code instead',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
            ),
          ]),
        ),
      ],
    );
  }
}

/// Paints the corners of the QR scanning frame
class _QRFramePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const color = Color(0xFFDD7BDF);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    const r = 16.0; // corner radius
    const len = 32.0; // corner line length

    // Top-left
    canvas.drawLine(const Offset(r, 0), const Offset(r + len, 0), paint);
    canvas.drawLine(const Offset(0, r), const Offset(0, r + len), paint);
    canvas.drawArc(const Rect.fromLTWH(0, 0, r * 2, r * 2), 3.14159, 1.5708, false, paint);

    // Top-right
    canvas.drawLine(Offset(size.width - r - len, 0), Offset(size.width - r, 0), paint);
    canvas.drawLine(Offset(size.width, r), Offset(size.width, r + len), paint);
    canvas.drawArc(Rect.fromLTWH(size.width - r * 2, 0, r * 2, r * 2), -1.5708, 1.5708, false, paint);

    // Bottom-left
    canvas.drawLine(Offset(0, size.height - r - len), Offset(0, size.height - r), paint);
    canvas.drawLine(Offset(r, size.height), Offset(r + len, size.height), paint);
    canvas.drawArc(Rect.fromLTWH(0, size.height - r * 2, r * 2, r * 2), 1.5708, 1.5708, false, paint);

    // Bottom-right
    canvas.drawLine(Offset(size.width, size.height - r - len), Offset(size.width, size.height - r), paint);
    canvas.drawLine(Offset(size.width - r - len, size.height), Offset(size.width - r, size.height), paint);
    canvas.drawArc(Rect.fromLTWH(size.width - r * 2, size.height - r * 2, r * 2, r * 2), 0, 1.5708, false, paint);
  }

  @override
  bool shouldRepaint(_) => false;
}
