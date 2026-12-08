import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../services/team_service.dart';
import '../services/subscription_service.dart';
import '../widgets/team_widgets.dart';
import 'create_team_screen.dart';
import 'join_team_screen.dart';
import 'subscription_screen.dart';
import 'notifications_screen.dart';
import 'team_detail_screen.dart';

/// "Teams" screen: Join / Create cards + MY TEAMS list.
/// Embedded in the Dashboard Teams tab (showBack: false).
class TeamsHubScreen extends StatefulWidget {
  final bool showBack;
  final double bottomPadding; // space for the dashboard bottom nav
  final VoidCallback? onChanged; // when a team is joined / created / left

  const TeamsHubScreen({
    super.key,
    this.showBack = false,
    this.bottomPadding = 24,
    this.onChanged,
  });

  @override
  State<TeamsHubScreen> createState() => _TeamsHubScreenState();
}

class _TeamsHubScreenState extends State<TeamsHubScreen> {
  bool _loading = true;
  List<Map<String, dynamic>> _teams = [];
  List<Map<String, dynamic>> _pending = [];


  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    final res = await TeamService.mine();
    if (!mounted) return;
    setState(() {
      if (res['success'] == true) {
        _teams = TeamService.asList(res['teams']);
        _pending = TeamService.asList(res['pendingRequests']);
      }
      _loading = false;
    });
  }

  Future<void> _go(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (!mounted) return;
    await _load(silent: true);
    widget.onChanged?.call();
  }

  /// Free plan = 1 created team. More teams need a subscription (Starter / Pro / Max).
  Future<void> _createTeam() async {
    final created = _teams.where((t) => t['isCaptain'] == true).length;
    final allowed = await SubscriptionService.allowedTeams();
    if (!mounted) return;
    if (created >= allowed) {
      final paid = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => SubscriptionScreen(createdTeams: created)),
      );
      if (paid != true || !mounted) return;
    }
    await _go(const CreateTeamScreen());
  }

  @override
  Widget build(BuildContext context) {
    final content = Column(
      children: [
        if (widget.showBack)
          const GradientHeader(
            title: 'Teams',
            subtitle: 'Form your kite battle squad',
            showBack: true,
          )
        else
          _topRow(),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.pink,
            onRefresh: () => _load(silent: true),
            child: ListView(
              padding: EdgeInsets.fromLTRB(20, 0, 20, widget.bottomPadding),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (!widget.showBack) _titleBlock(),
                _actionCard(
                  tile: const Color(0xFFEDE7FF),
                  icon: Icons.person_add_alt_1_rounded,
                  iconColor: const Color(0xFF4B1FA8),
                  title: 'Join a Team',
                  subtitle: 'Browse, scan a QR, or enter an invite code',
                  onTap: () => _go(const JoinTeamScreen()),
                ),
                const SizedBox(height: 12),
                _actionCard(
                  tile: const Color(0xFFFFE3F1),
                  icon: Icons.workspace_premium_rounded,
                  iconColor: const Color(0xFF8A1FA8),
                  title: 'Create your Team',
                  subtitle: 'Start your own squad (more teams with a plan)',
                  onTap: _createTeam,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 30, 4, 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Expanded(
                        child: Text('My Teams',
                            style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                                color: AppColors.ink)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: const BoxDecoration(
                            color: Color(0xFFEFE9FF), borderRadius: BorderRadius.all(Radius.circular(20))),
                        child: Text('${_teams.length} ${_teams.length == 1 ? 'team' : 'teams'}',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.inkSoft)),
                      ),
                    ],
                  ),
                ),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(28),
                    child: Center(child: CircularProgressIndicator(color: AppColors.pink)),
                  )
                else if (_teams.isEmpty)
                  _emptyCard()
                else
                  ..._teams.map((t) => _teamCard(t)),
                if (_pending.isNotEmpty) ...[
                  const SectionLabel('Pending requests'),
                  ..._pending.map((t) => TeamRow(
                        team: t,
                        onTap: () => _go(TeamDetailScreen(teamId: t['id'].toString())),
                        trailing: SmallPinkButton(
                          text: 'Cancel',
                          onTap: () async {
                            await TeamService.cancelRequest(t['id'].toString());
                            _load(silent: true);
                          },
                        ),
                      )),
                ],
              ],
            ),
          ),
        ),
      ],
    );

    if (widget.showBack) {
      return Scaffold(
        backgroundColor: AppColors.cream,
        body: PastelBackground(kite: false, topBubbles: false, child: content),
      );
    }
    // inside the dashboard the pastel background is already drawn behind this tab
    return Scaffold(backgroundColor: Colors.transparent, body: content);
  }

  /// logo tile + app name + bell  (same top row as Home)
  Widget _topRow() {
    final top = MediaQuery.of(context).padding.top;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, top + 12, 20, 0),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: const BorderRadius.all(Radius.circular(18)),
                boxShadow: AppPal.shadow,
              ),
              child: const GulabiLogo(size: 24),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Gulabi Charkhi',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: AppColors.ink, fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
                  Text('Kite Battle Arena',
                      style: TextStyle(color: AppColors.ink, fontSize: 12, fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            GestureDetector(
              onTap: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const NotificationsScreen())),
              child: Container(
                width: 46,
                height: 46,
                decoration: const BoxDecoration(color: Color(0xFFE9E1FF), shape: BoxShape.circle),
                child: const Icon(Icons.notifications_none_rounded, color: AppColors.ink, size: 23),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// "Teams / Form your kite battle squad" - clean title, no decorations
  Widget _titleBlock() {
    return const Padding(
      padding: EdgeInsets.fromLTRB(4, 30, 4, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Teams',
              style: TextStyle(
                  fontSize: 30,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  color: AppColors.ink)),
          SizedBox(height: 6),
          Text('Form your kite battle squad',
              style: TextStyle(fontSize: 14, color: AppColors.muted, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  Widget _actionCard({
    required Color tile,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.all(Radius.circular(22)),
          boxShadow: AppPal.shadow,
        ),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [tile, Colors.white],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.all(Radius.circular(16)),
              ),
              child: Icon(icon, color: iconColor, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2)),
                  const SizedBox(height: 3),
                  Text(subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.3)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(color: Color(0xFFF5F0FF), shape: BoxShape.circle),
              child: const Icon(Icons.arrow_forward_rounded, color: AppColors.inkSoft, size: 18),
            ),
          ],
        ),
      ),
    );
  }

  /// One team in "My Teams"
  Widget _teamCard(Map<String, dynamic> t) {
    final name = (t['name'] ?? '').toString();
    final region = (t['region'] ?? t['city'] ?? '').toString();
    final count = t['memberCount'] ?? 0;
    final max = t['maxMembers'] ?? 10;
    final captain = t['isCaptain'] == true;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _go(TeamDetailScreen(teamId: t['id'].toString())),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.all(Radius.circular(22)),
          boxShadow: AppPal.shadow,
        ),
        child: Row(
          children: [
            TeamAvatar(
              name: name,
              tag: (t['tag'] ?? '').toString(),
              logo: t['logo']?.toString(),
              size: 52,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: AppColors.ink)),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      if (region.isNotEmpty) ...[
                        const Icon(Icons.location_on_rounded, size: 13, color: AppColors.muted),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(region,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                        ),
                        const SizedBox(width: 10),
                      ],
                      const Icon(Icons.groups_rounded, size: 14, color: AppColors.muted),
                      const SizedBox(width: 3),
                      Text('$count/$max',
                          style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 4, children: [
                    StatusPill(full: t['status'] == 'full'),
                    if (captain) MiniPill('Captain', fg: AppColors.pink, bg: AppPal.tint),
                  ]),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right_rounded, color: AppColors.muted, size: 24),
          ],
        ),
      ),
    );
  }

  Widget _emptyCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 26),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.all(Radius.circular(24)),
        boxShadow: AppPal.shadow,
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: AppColors.headerGradient),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.groups_rounded, color: AppColors.inkSoft, size: 30),
          ),
          const SizedBox(height: 16),
          const Text('No teams yet',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.ink)),
          const SizedBox(height: 6),
          const Text('Join or create a team to start\nyour kite battle journey.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, height: 1.45, color: AppColors.muted)),
          const SizedBox(height: 20),
          GestureDetector(
            onTap: () => _go(const JoinTeamScreen()),
            child: Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 28),
              decoration: const BoxDecoration(
                gradient: AppColors.softGradient,
                borderRadius: BorderRadius.all(Radius.circular(23)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.search_rounded, color: AppColors.ink, size: 19),
                  SizedBox(width: 8),
                  Text('Explore Teams',
                      style: TextStyle(color: AppColors.ink, fontSize: 14.5, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
