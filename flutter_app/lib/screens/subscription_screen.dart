import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../services/subscription_service.dart';
import '../widgets/team_widgets.dart';
import 'payment_screen.dart';

/// Shown when a user wants to create more teams than their plan allows.
/// Pops with `true` once a plan has been paid for and activated.
class SubscriptionScreen extends StatefulWidget {
  /// How many teams the user has already created
  final int createdTeams;
  const SubscriptionScreen({super.key, this.createdTeams = 1});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  String _selected = 'pro';
  SubPlan? _current;

  @override
  void initState() {
    super.initState();
    SubscriptionService.current().then((p) {
      if (mounted) setState(() => _current = p);
    });
  }

  Future<void> _continue() async {
    final plan = SubscriptionService.byId(_selected)!;
    final paid = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PaymentScreen(plan: plan)),
    );
    if (paid == true && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final sel = SubscriptionService.byId(_selected)!;
    return Scaffold(
      backgroundColor: kTeamPageBg,
      body: Column(
        children: [
          const GradientHeader(title: 'Choose a plan', subtitle: 'Create more teams with a subscription'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              children: [
                WhiteCard(
                  margin: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline_rounded, color: AppColors.primaryPink, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'You have created ${widget.createdTeams} team${widget.createdTeams == 1 ? '' : 's'}. '
                          'The free plan allows ${SubscriptionService.freeTeams}. '
                          'Pick a plan to create more.'
                          '${_current != null ? '\nCurrent plan: ${_current!.name} (${_current!.maxTeams} teams)' : ''}',
                          style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.textDark),
                        ),
                      ),
                    ],
                  ),
                ),
                for (final p in SubscriptionService.plans) _planCard(p),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: GradientButton(
                text: 'Continue • ₹${sel.price}/month',
                icon: Icons.lock_outline_rounded,
                onPressed: _continue,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _planCard(SubPlan p) {
    final on = p.id == _selected;
    return GestureDetector(
      onTap: () => setState(() => _selected = p.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: on ? AppColors.primaryPink : Colors.transparent, width: 2),
          boxShadow: [
            BoxShadow(
              color: AppColors.primaryPurple.withValues(alpha: on ? 0.18 : 0.06),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    color: on ? AppColors.primaryPink : AppColors.textGrey, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(p.name,
                              style: const TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.textDark)),
                          if (p.popular) ...[
                            const SizedBox(width: 8),
                            const MiniPill('MOST POPULAR', fg: Colors.white, bg: AppColors.primaryPink),
                          ],
                        ],
                      ),
                      Text(p.tagline, style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('₹${p.price}',
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.primaryPink)),
                    const Text('per month', style: TextStyle(fontSize: 10.5, color: AppColors.textGrey)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final perk in p.perks)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_rounded, size: 16, color: Color(0xFF16A34A)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(perk, style: const TextStyle(fontSize: 13, color: AppColors.textDark)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
