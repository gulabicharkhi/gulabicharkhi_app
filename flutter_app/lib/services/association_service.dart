import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'auth_service.dart';

/// Associations tab: GET /api/associations/page/home, /tournaments/all, POST register
class AssociationService {
  static const _timeout = Duration(seconds: 60);

  static Future<Map<String, dynamic>> _call(String method, String path, [Map<String, dynamic>? body]) async {
    try {
      final headers = {'Content-Type': 'application/json'};
      final token = await AuthService.getToken();
      if (token != null) headers['Authorization'] = 'Bearer $token';
      final uri = Uri.parse('${AuthService.baseUrl}$path');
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

  static Future<Map<String, dynamic>> home() => _call('GET', '/associations/page/home');
  static Future<Map<String, dynamic>> detail(String id) => _call('GET', '/associations/$id');
  static Future<Map<String, dynamic>> tournaments() => _call('GET', '/associations/tournaments/all');

  static Future<Map<String, dynamic>> registerTournament(String id) =>
      _call('POST', '/associations/tournaments/$id/register');

  static Future<Map<String, dynamic>> becomeMember(String assocId,
          {required String fullName, required String phone, String city = ''}) =>
      _call('POST', '/associations/$assocId/register',
          {'fullName': fullName, 'phone': phone, 'city': city});

  static List<Map<String, dynamic>> asList(dynamic v) => v is List
      ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : <Map<String, dynamic>>[];
}
