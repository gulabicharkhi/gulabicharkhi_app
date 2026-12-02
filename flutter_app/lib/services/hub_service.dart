import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'auth_service.dart';

/// Menu pages: messages, community / events, seniors / vlogs, streaming, screenshots,
/// insurance, tournament updates + scoring, score centre.   Backend: /api/hub/*
class HubService {
  static const _timeout = Duration(seconds: 60);

  static Future<Map<String, dynamic>> _call(String method, String path, [Map<String, dynamic>? body]) async {
    try {
      final headers = {'Content-Type': 'application/json'};
      final token = await AuthService.getToken();
      if (token != null) headers['Authorization'] = 'Bearer $token';
      final uri = Uri.parse('${AuthService.baseUrl}/hub$path');
      late http.Response res;
      switch (method) {
        case 'POST':
          res = await http.post(uri, headers: headers, body: jsonEncode(body ?? const {})).timeout(_timeout);
          break;
        case 'PUT':
          res = await http.put(uri, headers: headers, body: jsonEncode(body ?? const {})).timeout(_timeout);
          break;
        case 'DELETE':
          res = await http.delete(uri, headers: headers).timeout(_timeout);
          break;
        default:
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

  static String _id(String s) => Uri.encodeComponent(s);

  // who am I (isAdmin)
  static Future<Map<String, dynamic>> me() => _call('GET', '/me');

  // ── direct messages ──
  static Future<Map<String, dynamic>> conversations() => _call('GET', '/messages/conversations');
  static Future<Map<String, dynamic>> people([String q = '']) => _call('GET', '/messages/people?q=${_id(q)}');
  static Future<Map<String, dynamic>> thread(String userId) => _call('GET', '/messages/with/${_id(userId)}');
  static Future<Map<String, dynamic>> send(String userId, String text) =>
      _call('POST', '/messages/with/${_id(userId)}', {'text': text});
  static Future<Map<String, dynamic>> unreadMessages() => _call('GET', '/messages/unread-count');

  // ── content feeds: community | screenshot | event | senior | vlog | stream ──
  static Future<Map<String, dynamic>> content(String type) => _call('GET', '/content?type=${_id(type)}');
  static Future<Map<String, dynamic>> addContent(Map<String, dynamic> body) => _call('POST', '/content', body);
  static Future<Map<String, dynamic>> like(String id) => _call('POST', '/content/${_id(id)}/like');
  static Future<Map<String, dynamic>> deleteContent(String id) => _call('DELETE', '/content/${_id(id)}');

  // ── live streaming (Menu > Streaming) ──
  /// Admin: go live / end live
  static Future<Map<String, dynamic>> setStreamLive(String id, bool live) =>
      _call('POST', '/streams/${_id(id)}/live', {'live': live});
  static Future<Map<String, dynamic>> streamState(String id) => _call('GET', '/streams/${_id(id)}/state');
  /// Poll every ~3 sec: new chat messages + viewers + live status. [since] = createdAt of the last message you have.
  static Future<Map<String, dynamic>> streamChat(String id, {String? since}) =>
      _call('GET', '/streams/${_id(id)}/chat${since == null ? '' : '?since=${_id(since)}'}');
  static Future<Map<String, dynamic>> sendStreamChat(String id, String text) =>
      _call('POST', '/streams/${_id(id)}/chat', {'text': text});
  static Future<Map<String, dynamic>> deleteStreamChat(String id, String msgId) =>
      _call('DELETE', '/streams/${_id(id)}/chat/${_id(msgId)}');
  static Future<Map<String, dynamic>> leaveStream(String id) => _call('POST', '/streams/${_id(id)}/leave');

  // ── insurance ──
  static Future<Map<String, dynamic>> submitClaim(Map<String, dynamic> body) => _call('POST', '/insurance', body);
  static Future<Map<String, dynamic>> myClaims() => _call('GET', '/insurance/mine');

  // ── editable pages: rules | scoring | onboarding | insurance (text kept in the database) ──
  static Future<Map<String, dynamic>> page(String key) => _call('GET', '/pages/${_id(key)}');
  static Future<Map<String, dynamic>> savePage(String key, Map<String, dynamic> data) =>
      _call('PUT', '/pages/${_id(key)}', {'data': data});
  static Future<Map<String, dynamic>> resetPage(String key) => _call('DELETE', '/pages/${_id(key)}');

  // ── tournaments ──
  static Future<Map<String, dynamic>> tournaments() => _call('GET', '/tournaments/overview');
  static Future<Map<String, dynamic>> tournament(String id) => _call('GET', '/tournaments/${_id(id)}');
  /// Uses the existing association endpoint (the logged-in user's team gets registered)
  static Future<Map<String, dynamic>> registerTournament(String id) async {
    try {
      final token = await AuthService.getToken();
      final res = await http.post(
        Uri.parse('${AuthService.baseUrl}/associations/tournaments/${_id(id)}/register'),
        headers: {'Content-Type': 'application/json', if (token != null) 'Authorization': 'Bearer $token'},
        body: '{}',
      ).timeout(_timeout);
      final d = jsonDecode(res.body);
      if (d is Map) return Map<String, dynamic>.from(d);
    } catch (_) {}
    return {'success': false, 'message': 'Could not connect to the server.'};
  }
  static Future<Map<String, dynamic>> createTournament(Map<String, dynamic> body) => _call('POST', '/tournaments', body);
  static Future<Map<String, dynamic>> postNotice(String id, String title, String body, {bool all = false}) =>
      _call('POST', '/tournaments/${_id(id)}/notice', {'title': title, 'body': body, 'audience': all ? 'all' : 'registered'});
  static Future<Map<String, dynamic>> saveResults(String id, List<Map<String, dynamic>> rows) =>
      _call('PUT', '/tournaments/${_id(id)}/results', {'results': rows});

  // ── score centre ──
  /// all = true -> every live / finished match (Leaderboard > Scores); default = my team's matches
  static Future<Map<String, dynamic>> scoreMatches({bool all = false}) =>
      _call('GET', all ? '/scores/matches?scope=all' : '/scores/matches');
  static Future<Map<String, dynamic>> scoreMatch(String id) => _call('GET', '/scores/matches/${_id(id)}');

  static List<Map<String, dynamic>> asList(dynamic v) =>
      v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];
  static Map<String, dynamic> asMap(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
}
