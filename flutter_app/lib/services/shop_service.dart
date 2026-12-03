import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'auth_service.dart';

/// Delivery rules. KEEP IN SYNC with FREE_SHIPPING_ABOVE / SHIPPING_FEE in backend/routes/orders.js
/// (the server always recalculates the real total - this is only for showing the price in the app).
class ShopConfig {
  static const num freeShippingAbove = 499;
  static const num shippingFee = 49;
  static num shippingFor(num subtotal) => subtotal <= 0 || subtotal >= freeShippingAbove ? 0 : shippingFee;
}

/// Shop products + blog posts + orders (GET/POST /api/shop/..., /api/orders/...) and the local cart.
class ShopService {
  static const _timeout = Duration(seconds: 60);

  static Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) async {
    try {
      final headers = {'Content-Type': 'application/json'};
      final token = await AuthService.getToken();
      if (token != null) headers['Authorization'] = 'Bearer $token';
      final uri = Uri.parse('${AuthService.baseUrl}$path').replace(queryParameters: query);
      late http.Response res;
      if (method == 'POST') {
        res = await http.post(uri, headers: headers, body: jsonEncode(body ?? {})).timeout(_timeout);
      } else {
        res = await http.get(uri, headers: headers).timeout(_timeout);
      }
      final decoded = jsonDecode(res.body);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      return {'success': false, 'message': 'Unexpected server response (${res.statusCode})'};
    } on TimeoutException {
      return {'success': false, 'message': 'The server did not respond. Check the internet / backend.'};
    } catch (_) {
      return {'success': false, 'message': 'Could not connect to the server.'};
    }
  }

  static Future<Map<String, dynamic>> _get(String path, [Map<String, String>? query]) =>
      _send('GET', path, query: query);

  // ---------------- Products + blog ----------------
  /// category: all | manjha | kites | kits | accessories
  static Future<Map<String, dynamic>> products({
    String category = 'all',
    bool featured = false,
    int limit = 24,
  }) =>
      _get('/shop/products', {
        if (category != 'all') 'category': category,
        if (featured) 'featured': '1',
        'limit': '$limit',
      });

  static Future<Map<String, dynamic>> product(String id) => _get('/shop/products/$id');

  static Future<Map<String, dynamic>> posts({int limit = 20}) =>
      _get('/shop/posts', {'limit': '$limit'});

  static Future<Map<String, dynamic>> post(String id) => _get('/shop/posts/$id');

  // ---------------- Orders ----------------
  /// items: [{productId, qty}]  address: {name, phone, line1, line2, city, state, pincode}
  /// paymentMethod: cod | online
  static Future<Map<String, dynamic>> placeOrder({
    required List<Map<String, dynamic>> items,
    required Map<String, dynamic> address,
    required String paymentMethod,
    bool usePoints = false, // Refer & Earn: pay part of the order with points
  }) =>
      _send('POST', '/orders', body: {
        'items': items,
        'address': address,
        'paymentMethod': paymentMethod,
        if (usePoints) 'usePoints': true,
      });

  static Future<Map<String, dynamic>> orders() => _get('/orders');

  static Future<Map<String, dynamic>> order(String id) => _get('/orders/$id');

  static Future<Map<String, dynamic>> cancelOrder(String id) => _send('POST', '/orders/$id/cancel');

  static Future<Map<String, dynamic>> lastAddress() => _get('/orders/last-address');

  static List<Map<String, dynamic>> asList(dynamic v) => v is List
      ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : <Map<String, dynamic>>[];
}

/// Local (in-app) cart. Prices shown here are only a preview - the server recalculates them on checkout.
class Cart {
  /// productId -> {product, qty}
  static final ValueNotifier<Map<String, Map<String, dynamic>>> items =
      ValueNotifier({});

  static int get count =>
      items.value.values.fold(0, (s, e) => s + (e['qty'] as int));

  static num get total => items.value.values.fold<num>(
      0, (s, e) => s + ((e['product']['price'] as num? ?? 0) * (e['qty'] as int)));

  static int qtyOf(String id) => (items.value[id]?['qty'] as int?) ?? 0;

  static void add(Map<String, dynamic> product, {int qty = 1}) {
    final id = product['id'].toString();
    final next = Map<String, Map<String, dynamic>>.from(items.value);
    final cur = next[id];
    var q = (cur?['qty'] as int? ?? 0) + qty;
    if (q > 20) q = 20; // same limit as the server
    next[id] = {'product': product, 'qty': q};
    items.value = next;
  }

  static void setQty(String id, int qty) {
    final next = Map<String, Map<String, dynamic>>.from(items.value);
    if (qty <= 0) {
      next.remove(id);
    } else if (next[id] != null) {
      next[id] = {'product': next[id]!['product'], 'qty': qty > 20 ? 20 : qty};
    }
    items.value = next;
  }

  static void remove(String id) => setQty(id, 0);

  static void clear() => items.value = {};

  /// Cart lines as a plain list: [{product, qty}]
  static List<Map<String, dynamic>> get lines => items.value.values
      .map((e) => {'product': Map<String, dynamic>.from(e['product']), 'qty': e['qty']})
      .toList();
}
