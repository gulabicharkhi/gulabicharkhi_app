import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'auth_service.dart';

// ════════════════════════════════════════════════════════════════════════════
// Kaata  (digital ledger)
//  • everything is saved ON THE PHONE (SharedPreferences) - works with no internet
//  • optional cloud backup / restore through the backend  (/api/kaata/backup)
//
// Balance of a person = sum(out) - sum(in)
//   out = "You Gave"  (goods / money you gave on credit, or you paid a supplier)
//   in  = "You Got"   (payment you received, or goods you took on credit)
//   balance > 0  -> they owe you   (You'll get)
//   balance < 0  -> you owe them   (You'll give)
// ════════════════════════════════════════════════════════════════════════════

int _idCounter = 0;
String _newId() => '${DateTime.now().microsecondsSinceEpoch}${_idCounter++}';

double _num(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse((v ?? '').toString()) ?? 0;
}

class KaataPerson {
  final String id;
  String name;
  String phone;
  String type; // customer | supplier | friend
  final String createdAt;

  KaataPerson({required this.id, required this.name, this.phone = '', this.type = 'customer', String? createdAt})
      : createdAt = createdAt ?? DateTime.now().toIso8601String();

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'phone': phone, 'type': type, 'createdAt': createdAt};

  factory KaataPerson.fromJson(Map<String, dynamic> j) => KaataPerson(
        id: (j['id'] ?? _newId()).toString(),
        name: (j['name'] ?? '').toString(),
        phone: (j['phone'] ?? '').toString(),
        type: (j['type'] ?? 'customer').toString(),
        createdAt: j['createdAt']?.toString(),
      );
}

class KaataEntry {
  final String id;
  final String personId;
  final String kind; // out | in
  final double amount;
  final String note;
  final String date; // ISO

  KaataEntry({required this.id, required this.personId, required this.kind, required this.amount, this.note = '', required this.date});

  double get signed => kind == 'out' ? amount : -amount;

  Map<String, dynamic> toJson() => {'id': id, 'personId': personId, 'kind': kind, 'amount': amount, 'note': note, 'date': date};

  factory KaataEntry.fromJson(Map<String, dynamic> j) => KaataEntry(
        id: (j['id'] ?? _newId()).toString(),
        personId: (j['personId'] ?? '').toString(),
        kind: (j['kind'] ?? 'out').toString() == 'in' ? 'in' : 'out',
        amount: _num(j['amount']),
        note: (j['note'] ?? '').toString(),
        date: (j['date'] ?? DateTime.now().toIso8601String()).toString(),
      );
}

class KaataCash {
  final String id;
  final String kind; // income | expense
  final double amount;
  final String category;
  final String note;
  final String date;

  KaataCash({required this.id, required this.kind, required this.amount, this.category = '', this.note = '', required this.date});

  Map<String, dynamic> toJson() => {'id': id, 'kind': kind, 'amount': amount, 'category': category, 'note': note, 'date': date};

  factory KaataCash.fromJson(Map<String, dynamic> j) => KaataCash(
        id: (j['id'] ?? _newId()).toString(),
        kind: (j['kind'] ?? 'expense').toString() == 'income' ? 'income' : 'expense',
        amount: _num(j['amount']),
        category: (j['category'] ?? '').toString(),
        note: (j['note'] ?? '').toString(),
        date: (j['date'] ?? DateTime.now().toIso8601String()).toString(),
      );
}

class KaataProduct {
  final String id;
  String name;
  String unit;
  double price;
  double stock;

  KaataProduct({required this.id, required this.name, this.unit = 'pcs', this.price = 0, this.stock = 0});

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'unit': unit, 'price': price, 'stock': stock};

  factory KaataProduct.fromJson(Map<String, dynamic> j) => KaataProduct(
        id: (j['id'] ?? _newId()).toString(),
        name: (j['name'] ?? '').toString(),
        unit: (j['unit'] ?? 'pcs').toString(),
        price: _num(j['price']),
        stock: _num(j['stock']),
      );
}

class KaataStockLog {
  final String id;
  final String productId;
  final double change; // + stock in, - stock out
  final double after;
  final String note;
  final String date;

  KaataStockLog({required this.id, required this.productId, required this.change, required this.after, this.note = '', required this.date});

  Map<String, dynamic> toJson() => {'id': id, 'productId': productId, 'change': change, 'after': after, 'note': note, 'date': date};

  factory KaataStockLog.fromJson(Map<String, dynamic> j) => KaataStockLog(
        id: (j['id'] ?? _newId()).toString(),
        productId: (j['productId'] ?? '').toString(),
        change: _num(j['change']),
        after: _num(j['after']),
        note: (j['note'] ?? '').toString(),
        date: (j['date'] ?? DateTime.now().toIso8601String()).toString(),
      );
}

/// A repeating entry. It never goes into the ledger by itself:
/// when it is due the person reviews it and taps Add or Skip.
class KaataRecurring {
  final String id;
  final String kind; // out | in | income | expense
  final String personId; // for out / in
  final String category; // for income / expense
  final double amount;
  final String note;
  final String frequency; // daily | weekly | monthly
  String nextDate; // ISO
  bool active;

  KaataRecurring({
    required this.id,
    required this.kind,
    this.personId = '',
    this.category = '',
    required this.amount,
    this.note = '',
    required this.frequency,
    required this.nextDate,
    this.active = true,
  });

  bool get isCash => kind == 'income' || kind == 'expense';

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind,
        'personId': personId,
        'category': category,
        'amount': amount,
        'note': note,
        'frequency': frequency,
        'nextDate': nextDate,
        'active': active,
      };

  factory KaataRecurring.fromJson(Map<String, dynamic> j) => KaataRecurring(
        id: (j['id'] ?? _newId()).toString(),
        kind: (j['kind'] ?? 'out').toString(),
        personId: (j['personId'] ?? '').toString(),
        category: (j['category'] ?? '').toString(),
        amount: _num(j['amount']),
        note: (j['note'] ?? '').toString(),
        frequency: (j['frequency'] ?? 'monthly').toString(),
        nextDate: (j['nextDate'] ?? DateTime.now().toIso8601String()).toString(),
        active: j['active'] != false,
      );
}

class KaataStore extends ChangeNotifier {
  KaataStore._();
  static final KaataStore instance = KaataStore._();

  static const _key = 'kaata_data_v1';

  final List<KaataPerson> people = [];
  final List<KaataEntry> entries = [];
  final List<KaataCash> cash = [];
  final List<KaataProduct> products = [];
  final List<KaataStockLog> stockLogs = [];
  final List<KaataRecurring> recurring = [];

  String currency = '₹';
  String outLabel = 'You Gave'; // the button that records money / goods going OUT
  String inLabel = 'You Got'; // the button that records money / goods coming IN

  bool _loaded = false;
  bool get loaded => _loaded;

  // ── load / save ──────────────────────────────────────────────────────────
  Future<void> load() async {
    if (_loaded) return;
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_key);
      if (raw != null && raw.isNotEmpty) _apply(jsonDecode(raw));
    } catch (_) {}
    _loaded = true;
    notifyListeners();
  }

  void _apply(dynamic decoded) {
    if (decoded is! Map) return;
    final m = Map<String, dynamic>.from(decoded);
    List<T> list<T>(String k, T Function(Map<String, dynamic>) f) {
      final v = m[k];
      if (v is! List) return <T>[];
      return v.whereType<Map>().map((e) => f(Map<String, dynamic>.from(e))).toList();
    }

    people
      ..clear()
      ..addAll(list('people', KaataPerson.fromJson));
    entries
      ..clear()
      ..addAll(list('entries', KaataEntry.fromJson));
    cash
      ..clear()
      ..addAll(list('cash', KaataCash.fromJson));
    products
      ..clear()
      ..addAll(list('products', KaataProduct.fromJson));
    stockLogs
      ..clear()
      ..addAll(list('stockLogs', KaataStockLog.fromJson));
    recurring
      ..clear()
      ..addAll(list('recurring', KaataRecurring.fromJson));
    currency = (m['currency'] ?? '₹').toString();
    outLabel = (m['outLabel'] ?? 'You Gave').toString();
    inLabel = (m['inLabel'] ?? 'You Got').toString();
  }

  String exportJson() => jsonEncode({
        'version': 1,
        'savedAt': DateTime.now().toIso8601String(),
        'currency': currency,
        'outLabel': outLabel,
        'inLabel': inLabel,
        'people': people.map((e) => e.toJson()).toList(),
        'entries': entries.map((e) => e.toJson()).toList(),
        'cash': cash.map((e) => e.toJson()).toList(),
        'products': products.map((e) => e.toJson()).toList(),
        'stockLogs': stockLogs.map((e) => e.toJson()).toList(),
        'recurring': recurring.map((e) => e.toJson()).toList(),
      });

  /// Replaces the whole ledger with a backup. Returns false when the data is not valid.
  Future<bool> importJson(String raw) async {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return false;
      _apply(decoded);
      await _save();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _save() async {
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, exportJson());
    } catch (_) {}
  }

  Future<void> clearAll() async {
    people.clear();
    entries.clear();
    cash.clear();
    products.clear();
    stockLogs.clear();
    recurring.clear();
    await _save();
  }

  // ── settings ─────────────────────────────────────────────────────────────
  Future<void> setWording({String? currency, String? outLabel, String? inLabel}) async {
    if (currency != null && currency.trim().isNotEmpty) this.currency = currency.trim();
    if (outLabel != null && outLabel.trim().isNotEmpty) this.outLabel = outLabel.trim();
    if (inLabel != null && inLabel.trim().isNotEmpty) this.inLabel = inLabel.trim();
    await _save();
  }

  // ── people & balances ────────────────────────────────────────────────────
  KaataPerson? personById(String id) {
    for (final p in people) {
      if (p.id == id) return p;
    }
    return null;
  }

  KaataProduct? productById(String id) {
    for (final p in products) {
      if (p.id == id) return p;
    }
    return null;
  }

  double balanceOf(String personId) {
    double b = 0;
    for (final e in entries) {
      if (e.personId == personId) b += e.signed;
    }
    return b;
  }

  /// total that people owe you
  double get totalToGet {
    double t = 0;
    for (final p in people) {
      final b = balanceOf(p.id);
      if (b > 0.004) t += b;
    }
    return t;
  }

  /// total that you owe people
  double get totalToGive {
    double t = 0;
    for (final p in people) {
      final b = balanceOf(p.id);
      if (b < -0.004) t += -b;
    }
    return t;
  }

  List<KaataEntry> entriesOf(String personId) {
    final l = entries.where((e) => e.personId == personId).toList();
    l.sort((a, b) => b.date.compareTo(a.date));
    return l;
  }

  String? lastActivity(String personId) {
    String? d;
    for (final e in entries) {
      if (e.personId == personId && (d == null || e.date.compareTo(d) > 0)) d = e.date;
    }
    return d;
  }

  Future<KaataPerson> addPerson({required String name, String phone = '', String type = 'customer'}) async {
    final p = KaataPerson(id: _newId(), name: name.trim(), phone: phone.trim(), type: type);
    people.add(p);
    await _save();
    return p;
  }

  Future<void> updatePerson(String id, {required String name, String phone = '', String type = 'customer'}) async {
    final p = personById(id);
    if (p == null) return;
    p.name = name.trim();
    p.phone = phone.trim();
    p.type = type;
    await _save();
  }

  Future<void> deletePerson(String id) async {
    people.removeWhere((p) => p.id == id);
    entries.removeWhere((e) => e.personId == id);
    recurring.removeWhere((r) => r.personId == id);
    await _save();
  }

  Future<void> addEntry({required String personId, required String kind, required double amount, String note = '', DateTime? date}) async {
    entries.add(KaataEntry(
      id: _newId(),
      personId: personId,
      kind: kind,
      amount: amount,
      note: note.trim(),
      date: (date ?? DateTime.now()).toIso8601String(),
    ));
    await _save();
  }

  Future<void> deleteEntry(String id) async {
    entries.removeWhere((e) => e.id == id);
    await _save();
  }

  // ── cashbook (income / expenses) ─────────────────────────────────────────
  Future<void> addCash({required String kind, required double amount, String category = '', String note = '', DateTime? date}) async {
    cash.add(KaataCash(
      id: _newId(),
      kind: kind,
      amount: amount,
      category: category.trim(),
      note: note.trim(),
      date: (date ?? DateTime.now()).toIso8601String(),
    ));
    await _save();
  }

  Future<void> deleteCash(String id) async {
    cash.removeWhere((c) => c.id == id);
    await _save();
  }

  double cashTotal(String kind, {required int year, required int month}) {
    double t = 0;
    for (final c in cash) {
      if (c.kind != kind) continue;
      final d = DateTime.tryParse(c.date)?.toLocal();
      if (d != null && d.year == year && d.month == month) t += c.amount;
    }
    return t;
  }

  // ── products & stock ─────────────────────────────────────────────────────
  Future<void> addProduct({required String name, String unit = 'pcs', double price = 0, double stock = 0}) async {
    final p = KaataProduct(id: _newId(), name: name.trim(), unit: unit.trim().isEmpty ? 'pcs' : unit.trim(), price: price, stock: stock);
    products.add(p);
    if (stock != 0) {
      stockLogs.add(KaataStockLog(id: _newId(), productId: p.id, change: stock, after: stock, note: 'Opening stock', date: DateTime.now().toIso8601String()));
    }
    await _save();
  }

  Future<void> adjustStock(String productId, double change, {String note = ''}) async {
    final p = productById(productId);
    if (p == null || change == 0) return;
    p.stock += change;
    stockLogs.add(KaataStockLog(id: _newId(), productId: productId, change: change, after: p.stock, note: note.trim(), date: DateTime.now().toIso8601String()));
    await _save();
  }

  Future<void> deleteProduct(String id) async {
    products.removeWhere((p) => p.id == id);
    stockLogs.removeWhere((l) => l.productId == id);
    await _save();
  }

  List<KaataStockLog> logsOf(String productId) {
    final l = stockLogs.where((e) => e.productId == productId).toList();
    l.sort((a, b) => b.date.compareTo(a.date));
    return l;
  }

  // ── recurring entries ────────────────────────────────────────────────────
  static DateTime advance(DateTime d, String frequency) {
    switch (frequency) {
      case 'daily':
        return DateTime(d.year, d.month, d.day + 1);
      case 'weekly':
        return DateTime(d.year, d.month, d.day + 7);
      default:
        final y = d.month == 12 ? d.year + 1 : d.year;
        final m = d.month == 12 ? 1 : d.month + 1;
        final last = DateTime(y, m + 1, 0).day;
        return DateTime(y, m, d.day > last ? last : d.day);
    }
  }

  Future<void> addRecurring({
    required String kind,
    String personId = '',
    String category = '',
    required double amount,
    String note = '',
    required String frequency,
    required DateTime start,
  }) async {
    recurring.add(KaataRecurring(
      id: _newId(),
      kind: kind,
      personId: personId,
      category: category.trim(),
      amount: amount,
      note: note.trim(),
      frequency: frequency,
      nextDate: DateTime(start.year, start.month, start.day).toIso8601String(),
    ));
    await _save();
  }

  Future<void> setRecurringActive(String id, bool active) async {
    for (final r in recurring) {
      if (r.id == id) r.active = active;
    }
    await _save();
  }

  Future<void> deleteRecurring(String id) async {
    recurring.removeWhere((r) => r.id == id);
    await _save();
  }

  /// Recurring items whose date has come - waiting for the person to review them.
  List<KaataRecurring> pendingRecurring() {
    final now = DateTime.now();
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final l = recurring.where((r) {
      if (!r.active) return false;
      final d = DateTime.tryParse(r.nextDate);
      return d != null && !d.isAfter(endOfToday);
    }).toList();
    l.sort((a, b) => a.nextDate.compareTo(b.nextDate));
    return l;
  }

  /// "Add" - puts this occurrence in the ledger / cashbook and moves to the next date.
  Future<void> approveRecurring(String id) async {
    final i = recurring.indexWhere((r) => r.id == id);
    if (i < 0) return;
    final r = recurring[i];
    final when = DateTime.tryParse(r.nextDate) ?? DateTime.now();
    if (r.isCash) {
      cash.add(KaataCash(id: _newId(), kind: r.kind, amount: r.amount, category: r.category, note: r.note, date: when.toIso8601String()));
    } else if (personById(r.personId) != null) {
      entries.add(KaataEntry(id: _newId(), personId: r.personId, kind: r.kind, amount: r.amount, note: r.note, date: when.toIso8601String()));
    }
    r.nextDate = advance(when, r.frequency).toIso8601String();
    await _save();
  }

  /// "Skip" - nothing is added, only moves to the next date.
  Future<void> skipRecurring(String id) async {
    final i = recurring.indexWhere((r) => r.id == id);
    if (i < 0) return;
    final r = recurring[i];
    final when = DateTime.tryParse(r.nextDate) ?? DateTime.now();
    r.nextDate = advance(when, r.frequency).toIso8601String();
    await _save();
  }
}

/// Optional cloud backup of the ledger  (needs the person to be signed in)
class KaataCloud {
  static const _timeout = Duration(seconds: 60);

  static Future<Map<String, dynamic>> _call(String method, {Map<String, dynamic>? body}) async {
    try {
      final token = await AuthService.getToken();
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': 'Please sign in to use cloud backup.'};
      }
      final headers = {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'};
      final uri = Uri.parse('${AuthService.baseUrl}/kaata/backup');
      late http.Response res;
      switch (method) {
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
      return {'success': false, 'message': 'The server did not respond. Check the internet.'};
    } catch (_) {
      return {'success': false, 'message': 'Could not connect to the server.'};
    }
  }

  static Future<Map<String, dynamic>> backup() => _call('PUT', body: {'data': KaataStore.instance.exportJson()});

  static Future<Map<String, dynamic>> restore() async {
    final res = await _call('GET');
    if (res['success'] != true) return res;
    final data = res['data'];
    if (data is! String || data.isEmpty) {
      return {'success': false, 'message': 'No backup found for this account.'};
    }
    final ok = await KaataStore.instance.importJson(data);
    return ok
        ? {'success': true, 'message': 'Your Kaata was restored.', 'updatedAt': res['updatedAt']}
        : {'success': false, 'message': 'The backup could not be read.'};
  }

  static Future<Map<String, dynamic>> deleteCloud() => _call('DELETE');
}
