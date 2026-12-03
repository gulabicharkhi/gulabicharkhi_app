import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'auth_service.dart';

/// Refer & Earn settings shown in the app.
/// KEEP maxRedeemPercent IN SYNC with CONFIG.maxRedeemPercent in backend/config/referral.js
/// (the server always recalculates the real discount - this is only for showing the price in the app).
class ReferralConfig {
  static const int maxRedeemPercent = 50; // max % of the cart value that can be paid with points
  /// How many points can be used on this subtotal (1 point = Rs 1)
  static int redeemable(num points, num subtotal) {
    final cap = (subtotal * maxRedeemPercent / 100).floor();
    final p = points.floor();
    return p < cap ? (p < 0 ? 0 : p) : cap;
  }
}

/// Refer & Earn  (GET /api/referral/me, POST /api/referral/apply)
class ReferralService {
  static const _timeout = Duration(seconds: 60);

  static Future<Map<String, dynamic>> _call(String method, String path, [Map<String, dynamic>? body]) async {
    try {
      final headers = {'Content-Type': 'application/json'};
      final token = await AuthService.getToken();
      if (token != null) headers['Authorization'] = 'Bearer $token';
      final uri = Uri.parse('${AuthService.baseUrl}/referral$path');
      final res = method == 'POST'
          ? await http.post(uri, headers: headers, body: jsonEncode(body ?? const {})).timeout(_timeout)
          : await http.get(uri, headers: headers).timeout(_timeout);
      final decoded = jsonDecode(res.body);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      return {'success': false, 'message': 'Unexpected server response (${res.statusCode})'};
    } on TimeoutException {
      return {'success': false, 'message': 'The server did not respond. Check the internet / backend.'};
    } catch (_) {
      return {'success': false, 'message': 'Could not connect to the server.'};
    }
  }

  /// code, points, invited, totalEarned, canApplyCode, config, shareText, history[]
  static Future<Map<String, dynamic>> me() => _call('GET', '/me');

  /// A new user enters a friend's code after signing up
  static Future<Map<String, dynamic>> apply(String code) => _call('POST', '/apply', {'code': code});
}
