import 'package:flutter/material.dart';
import '../services/hub_service.dart';
import '../widgets/hub_widgets.dart';
import '../utils/app_strings.dart';
import 'messages_screen.dart';
import 'info_pages.dart';
import 'tournament_hub_screen.dart';
import 'feed_screens.dart';
import 'score_center_screen.dart';
import 'referral_screen.dart';
import 'kaata_screen.dart';
import '../utils/app_theme.dart';

/// The page opened by the 3-line (menu) icon in the dashboard header.
/// Lists every extra page of the app.
class MoreMenuScreen extends StatefulWidget {
  const MoreMenuScreen({super.key});
  @override
  State<MoreMenuScreen> createState() => _MoreMenuScreenState();
}

class _Item {
  final IconData icon;
  final String title;
  final String sub;
  final Widget Function() page;
  final bool badge; // shows unread message count
  const _Item(this.icon, this.title, this.sub, this.page, {this.badge = false});
}

class _Group {
  final String title;
  final List<_Item> items;
  const _Group(this.title, this.items);
}

class _MoreMenuScreenState extends State<MoreMenuScreen> {
  int _unread = 0;

  static final _groups = <_Group>[
    _Group('PLAY', [
      _Item(Icons.emoji_events_rounded, 'Tournaments', 'Notices, registration & scores', () => const TournamentHubScreen()),
      _Item(Icons.scoreboard_rounded, 'Score Center', '5 / 7 / 9 scores, player-wise cuts', () => const ScoreCenterScreen()),
    ]),
    _Group('COMMUNITY', [
      _Item(Icons.chat_bubble_rounded, 'Direct Messages', 'Chat with players & captains', () => const MessagesScreen(), badge: true),
      _Item(Icons.groups_2_rounded, 'Community & Events', 'Kite flyers, meets & events', () => const CommunityScreen()),
      _Item(Icons.military_tech_rounded, 'Seniors & Vlogs', 'Senior players and their vlogs', () => const SeniorsVlogsScreen()),
      _Item(Icons.live_tv_rounded, 'Streaming', 'Live matches & replays', () => const StreamingScreen()),
    ]),
    _Group('KAATA', [
      _Item(Icons.menu_book_rounded, 'Kaata (Ledger)', 'Track who owes you and what you owe', () => const KaataScreen()),
    ]),
    _Group('REWARDS', [
      _Item(Icons.card_giftcard_rounded, 'Refer & Earn', 'Invite friends, get shop discounts', () => const ReferralScreen()),
    ]),
    _Group('HELP & INFO', [
      _Item(Icons.rocket_launch_rounded, 'Getting Started', 'Step-by-step onboarding guide', () => const OnboardingScreen()),
      _Item(Icons.gavel_rounded, 'Rules & Regulations', 'Safety, fair play, timing', () => const RulesScreen()),
      _Item(Icons.content_cut_rounded, 'Kite Scoring Rules', 'How cuts become points', () => const ScoringRulesScreen()),
      _Item(Icons.verified_user_rounded, 'Product Insurance', 'Claim damaged / lost products', () => const InsuranceScreen()),
    ]),
  ];

  @override
  void initState() {
    super.initState();
    _loadUnread();
  }

  Future<void> _loadUnread() async {
    final r = await HubService.unreadMessages();
    if (!mounted) return;
    setState(() => _unread = (r['count'] as num?)?.toInt() ?? 0);
  }

  @override
  Widget build(BuildContext context) {
    return HubScaffold(
      title: 'Menu'.tr,
      subtitle: 'All pages of Gulabi Charkhi'.tr,
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 30), children: [
        for (final g in _groups) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8, top: 6),
            child: Text(g.title.tr, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Hub.grey, letterSpacing: 1.2)),
          ),
          Container(
            decoration: Hub.card(),
            child: Column(children: [
              for (var i = 0; i < g.items.length; i++) ...[
                InkWell(
                  borderRadius: const BorderRadius.all(Radius.circular(12)),
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => g.items[i].page()));
                    if (mounted) _loadUnread();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: const BoxDecoration(gradient: LinearGradient(colors: AppColors.headerGradient), borderRadius: BorderRadius.all(Radius.circular(12))),
                        child: Icon(g.items[i].icon, color: AppColors.ink, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(g.items[i].title.tr, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                          Text(g.items[i].sub.tr, style: const TextStyle(color: Hub.grey, fontSize: 12)),
                        ]),
                      ),
                      if (g.items[i].badge && _unread > 0)
                        Container(
                          margin: const EdgeInsets.only(right: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: const BoxDecoration(color: Color(0xFFF7F2FF), borderRadius: BorderRadius.all(Radius.circular(8))),
                          child: Text(_unread > 9 ? '9+' : '$_unread', style: const TextStyle(color: AppColors.ink, fontSize: 11, fontWeight: FontWeight.w900)),
                        ),
                      const Icon(Icons.chevron_right_rounded, color: Hub.grey),
                    ]),
                  ),
                ),
                if (i != g.items.length - 1) Divider(height: 1, indent: 68, endIndent: 14, color: AppPal.line),
              ],
            ]),
          ),
          const SizedBox(height: 10),
        ],
      ]),
    );
  }
}
