import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../services/team_service.dart';
import '../services/subscription_service.dart';
import '../widgets/team_widgets.dart';
import 'create_team_screen.dart';
import 'join_team_screen.dart';
import 'subscription_screen.dart';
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
    return Scaffold(
      backgroundColor: kTeamPageBg,
      body: Column(
        children: [
          GradientHeader(
            title: 'Teams',
            subtitle: 'Form your kite battle squad',
            showBack: widget.showBack,
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.primaryPink,
              onRefresh: () => _load(silent: true),
              child: ListView(
                padding: EdgeInsets.fromLTRB(16, 6, 16, widget.bottomPadding),
                children: [
                  const SectionLabel('Get started'),
                  _actionCard(
                    filled: false,
                    icon: Icons.person_add_alt_1_rounded,
                    title: 'Join a Team',
                    subtitle: 'Browse, scan a QR, or enter an invite code',
                    colors: const [Color(0xFF8B5CF6), Color(0xFFB3BFFF)],
                    onTap: () => _go(const JoinTeamScreen()),
                  ),
                  const SizedBox(height: 10),
                  _actionCard(
                    filled: true,
                    icon: Icons.add_circle_outline_rounded,
                    title: 'Create your Team',
                    subtitle: 'Start your own squad (more teams with a plan)',
                    colors: const [Color(0xFFDD7BDF), Color(0xFFE91E63)],
                    onTap: _createTeam,
                  ),
                  SectionLabel('My teams',
                      trailing: Text('${_teams.length} ${_teams.length == 1 ? 'team' : 'teams'}',
                          style: const TextStyle(fontSize: 12, color: AppColors.textGrey))),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.all(28),
                      child: Center(child: CircularProgressIndicator(color: AppColors.primaryPink)),
                    )
                  else if (_teams.isEmpty)
                    const WhiteCard(
                      child: EmptyState(
                        icon: Icons.groups_outlined,
                        title: 'No teams yet',
                        message: 'Join an existing team or create your own to start battling.',
                      ),
                    )
                  else
                    ..._teams.map((t) => TeamRow(
                          team: t,
                          onTap: () => _go(TeamDetailScreen(teamId: t['id'].toString())),
                          trailing: t['isCaptain'] == true
                              ? MiniPill('Captain', fg: AppColors.primaryPink, bg: AppPal.tint)
                              : const Icon(Icons.chevron_right_rounded, color: AppColors.textGrey),
                        )),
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
      ),
    );
  }

  Widget _actionCard({
    required bool filled,
    required IconData icon,
    required String title,
    required String subtitle,
    required List<Color> colors,
    required VoidCallback onTap,
  }) {
    return Opacity(
      opacity: 1,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: colors,
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: const BorderRadius.all(Radius.circular(14)),
            boxShadow: [
              BoxShadow(
                color: colors.first.withValues(alpha: 0.28),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: const BorderRadius.all(Radius.circular(12)),
                ),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12)),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
