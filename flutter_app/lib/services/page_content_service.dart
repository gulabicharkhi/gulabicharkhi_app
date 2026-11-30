import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'hub_service.dart';

/// Result of loading an editable page (Rules, Scoring Rules, Getting Started, Insurance).
/// [data] is null only when the server AND the saved copy are both unavailable.
class PageContentResult {
  final Map<String, dynamic>? data;
  final String? error;
  final bool fromCache;
  const PageContentResult({this.data, this.error, this.fromCache = false});
}

/// The text of these pages lives in the database (edited by admins inside the app).
/// The last successfully loaded copy is kept on the phone so the page still opens offline.
class PageContentService {
  static String _ck(String key) => 'page_content_cache_$key';

  static Future<PageContentResult> load(String key) async {
    final res = await HubService.page(key);
    if (res['success'] == true) {
      final data = HubService.asMap(HubService.asMap(res['page'])['data']);
      if (data.isNotEmpty) {
        await _writeCache(key, data);
        return PageContentResult(data: data);
      }
    }
    final cached = await _readCache(key);
    if (cached != null) return PageContentResult(data: cached, fromCache: true);
    return PageContentResult(error: (res['message'] ?? 'Could not load this page.').toString());
  }

  /// Admin only (the server checks it too)
  static Future<Map<String, dynamic>> save(String key, Map<String, dynamic> data) async {
    final res = await HubService.savePage(key, data);
    await _cacheFromResponse(key, res);
    return res;
  }

  /// Admin only: back to the built-in starting text
  static Future<Map<String, dynamic>> reset(String key) async {
    final res = await HubService.resetPage(key);
    await _cacheFromResponse(key, res);
    return res;
  }

  static Future<void> _cacheFromResponse(String key, Map<String, dynamic> res) async {
    if (res['success'] != true) return;
    final data = HubService.asMap(HubService.asMap(res['page'])['data']);
    if (data.isNotEmpty) await _writeCache(key, data);
  }

  static Future<void> _writeCache(String key, Map<String, dynamic> data) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(_ck(key), jsonEncode(data));
    } catch (_) {}
  }

  static Future<Map<String, dynamic>?> _readCache(String key) async {
    try {
      final sp = await SharedPreferences.getInstance();
      final s = sp.getString(_ck(key));
      if (s == null) return null;
      final d = jsonDecode(s);
      if (d is Map) return Map<String, dynamic>.from(d);
    } catch (_) {}
    return null;
  }
}

/// Icons an admin can pick for a rule section (names must match ICONS in backend/config/pageDefaults.js)
class PageIcons {
  static const Map<String, IconData> all = {
    'groups': Icons.groups_rounded,
    'health_and_safety': Icons.health_and_safety_rounded,
    'handshake': Icons.handshake_rounded,
    'schedule': Icons.schedule_rounded,
    'emoji_events': Icons.emoji_events_rounded,
    'content_cut': Icons.content_cut_rounded,
    'verified': Icons.verified_rounded,
    'flag': Icons.flag_rounded,
    'local_fire_department': Icons.local_fire_department_rounded,
    'leaderboard': Icons.leaderboard_rounded,
    'gavel': Icons.gavel_rounded,
    'info': Icons.info_rounded,
    'warning': Icons.warning_rounded,
    'shield': Icons.shield_rounded,
    'star': Icons.star_rounded,
    'notifications': Icons.notifications_rounded,
    'lock': Icons.lock_rounded,
    'sports': Icons.sports_rounded,
    'place': Icons.place_rounded,
    'payments': Icons.payments_rounded,
    'rule': Icons.rule_rounded,
    'campaign': Icons.campaign_rounded,
  };

  static IconData byName(dynamic name) => all[name?.toString()] ?? Icons.info_rounded;
}
