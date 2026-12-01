// ============================================================
// lib/services/vendor_service.dart
// API calls for vendor shops + vendor products
// ============================================================

import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'auth_service.dart';
import 'shop_service.dart'; // for ShopConfig constants

class VendorService {
  static const _timeout = Duration(seconds: 60);

  static Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    String? tokenOverride,
  }) async {
    try {
      final headers = {'Content-Type': 'application/json'};
      final token = tokenOverride ?? await AuthService.getToken();
      if (token != null) headers['Authorization'] = 'Bearer $token';
      final uri = Uri.parse('${AuthService.baseUrl}$path')
          .replace(queryParameters: query);
      late http.Response res;
      if (method == 'POST') {
        res = await http
            .post(uri, headers: headers, body: jsonEncode(body ?? {}))
            .timeout(_timeout);
      } else if (method == 'PUT') {
        res = await http
            .put(uri, headers: headers, body: jsonEncode(body ?? {}))
            .timeout(_timeout);
      } else {
        res = await http.get(uri, headers: headers).timeout(_timeout);
      }
      final decoded = jsonDecode(res.body);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      return {'success': false, 'message': 'Unexpected response (${res.statusCode})'};
    } on TimeoutException {
      return {'success': false, 'message': 'Server did not respond. Check your internet.'};
    } catch (_) {
      return {'success': false, 'message': 'Could not connect to server.'};
    }
  }

  // ── App-facing (user browsing shops) ─────────────────────────────────

  /// GET /api/vendor/shops  — all active shops for the Shop tab
  static Future<Map<String, dynamic>> shops({String? city, int limit = 50}) =>
      _send('GET', '/vendor/shops', query: {
        if (city != null && city.isNotEmpty) 'city': city,
        'limit': '$limit',
      });

  /// GET /api/vendor/shops/:id  — single shop page
  static Future<Map<String, dynamic>> shopDetail(String id) =>
      _send('GET', '/vendor/shops/$id');

  /// GET /api/vendor/products/all  — all vendor products (mixed in shop tab)
  static Future<Map<String, dynamic>> allProducts({
    String category = 'all',
    String? shopId,
    bool featured = false,
    int limit = 48,
  }) =>
      _send('GET', '/vendor/products/all', query: {
        if (category != 'all') 'category': category,
        if (shopId != null) 'shopId': shopId,
        if (featured) 'featured': '1',
        'limit': '$limit',
      });

  /// POST /api/vendor/buy  — user buys vendor products
  static Future<Map<String, dynamic>> buyProducts({
    required List<Map<String, dynamic>> items,
    required Map<String, dynamic> address,
    required String paymentMethod,
  }) =>
      _send('POST', '/vendor/buy', body: {
        'items': items,
        'address': address,
        'paymentMethod': paymentMethod,
      });

  /// GET /api/vendor/my-orders  — user's vendor orders
  static Future<Map<String, dynamic>> myVendorOrders() =>
      _send('GET', '/vendor/my-orders');

  static List<Map<String, dynamic>> asList(dynamic v) => v is List
      ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : <Map<String, dynamic>>[];
}
