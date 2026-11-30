import 'package:shared_preferences/shared_preferences.dart';
import 'auth_service.dart';

/// Subscription plans for creating more than one team.
/// Change the prices / limits here.
class SubPlan {
  final String id;
  final String name;
  final int price; // INR per month
  final int maxTeams; // total teams a captain can create
  final String tagline;
  final List<String> perks;
  final bool popular;
  const SubPlan({
    required this.id,
    required this.name,
    required this.price,
    required this.maxTeams,
    required this.tagline,
    required this.perks,
    this.popular = false,
  });
}

class SubscriptionService {
  /// Teams a user can create without any plan
  static const int freeTeams = 1;

  static const plans = <SubPlan>[
    SubPlan(
      id: 'starter',
      name: 'Starter',
      price: 99,
      maxTeams: 2,
      tagline: 'For a second squad',
      perks: ['Create up to 2 teams', 'Team invite codes & QR', 'Standard support'],
    ),
    SubPlan(
      id: 'pro',
      name: 'Pro',
      price: 249,
      maxTeams: 5,
      tagline: 'For serious captains',
      perks: ['Create up to 5 teams', 'Priority battle scheduling', 'Team analytics', 'Priority support'],
      popular: true,
    ),
    SubPlan(
      id: 'max',
      name: 'Max',
      price: 499,
      maxTeams: 15,
      tagline: 'For clubs & associations',
      perks: ['Create up to 15 teams', 'Everything in Pro', 'Tournament registration perks', 'Dedicated support'],
    ),
  ];

  static SubPlan? byId(String? id) {
    for (final p in plans) {
      if (p.id == id) return p;
    }
    return null;
  }

  // The plan is stored per user
  static Future<String> _key() async {
    final u = await AuthService.getCurrentUser();
    final id = (u?['id'] ?? u?['_id'] ?? u?['email'] ?? 'guest').toString();
    return 'sub_plan_$id';
  }

  static Future<SubPlan?> current() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(await _key());
    if (raw == null) return null;
    final parts = raw.split('|');
    final plan = byId(parts.first);
    if (plan == null) return null;
    if (parts.length > 1) {
      final exp = DateTime.tryParse(parts[1]);
      if (exp != null && exp.isBefore(DateTime.now())) return null; // expired
    }
    return plan;
  }

  static Future<int> allowedTeams() async {
    final p = await current();
    return p?.maxTeams ?? freeTeams;
  }

  /// Call this ONLY after the payment is verified.
  static Future<void> activate(SubPlan plan, {int months = 1}) async {
    final prefs = await SharedPreferences.getInstance();
    final exp = DateTime.now().add(Duration(days: 30 * months));
    await prefs.setString(await _key(), '${plan.id}|${exp.toIso8601String()}');
  }
}
