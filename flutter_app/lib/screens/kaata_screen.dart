import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../services/app_settings.dart';
import '../services/kaata_service.dart';
import '../utils/app_strings.dart';
import '../utils/app_theme.dart';
import '../widgets/hub_widgets.dart';

// ════════════════════════════════════════════════════════════════════════════
// Kaata - digital ledger  (Menu > Kaata)
//   • People (customers / suppliers / friends) with a running balance
//   • "You Gave" / "You Got" entries  (the button wording can be changed in Settings)
//   • WhatsApp / share reminder with the balance
//   • Cashbook (income & expenses)
//   • Products & stock history
//   • Recurring entries (always reviewed by you before they go in the ledger)
//   • Works offline, optional cloud backup & restore
// ════════════════════════════════════════════════════════════════════════════

class _K {
  static KaataStore get s => KaataStore.instance;

  static String money(double v) {
    final a = v.abs();
    final txt = a == a.roundToDouble() ? a.toStringAsFixed(0) : a.toStringAsFixed(2);
    final parts = txt.split('.');
    final ip = parts[0];
    final buf = StringBuffer();
    for (var i = 0; i < ip.length; i++) {
      if (i > 0 && (ip.length - i) % 3 == 0) buf.write(',');
      buf.write(ip[i]);
    }
    return parts.length > 1 ? '$buf.${parts[1]}' : buf.toString();
  }

  static String cur(double v) => '${s.currency}${money(v)}';

  static String ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// picked date (yyyy-MM-dd) + the current time of day
  static DateTime when(String ymdText) {
    final d = DateTime.tryParse(ymdText) ?? DateTime.now();
    final n = DateTime.now();
    return DateTime(d.year, d.month, d.day, n.hour, n.minute, n.second);
  }

  static double amount(String v) => double.tryParse(v.replaceAll(',', '')) ?? 0;

  static String kindLabel(String kind) {
    switch (kind) {
      case 'out':
        return s.outLabel.tr;
      case 'in':
        return s.inLabel.tr;
      case 'income':
        return 'Income'.tr;
      default:
        return 'Expense'.tr;
    }
  }

  /// green = money coming to you, red = money going out
  static Color kindColor(String kind) => (kind == 'in' || kind == 'income') ? AppPal.green : AppPal.red;

  static String freqLabel(String f) {
    switch (f) {
      case 'daily':
        return 'Daily'.tr;
      case 'weekly':
        return 'Weekly'.tr;
      default:
        return 'Monthly'.tr;
    }
  }

  static String recTitle(KaataRecurring r) {
    if (r.isCash) {
      return r.category.isEmpty ? kindLabel(r.kind) : r.category;
    }
    return s.personById(r.personId)?.name ?? '—';
  }

  static Future<bool> confirm(BuildContext c, String title, String msg, {String yes = 'Delete'}) async {
    final r = await showDialog<bool>(
      context: c,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppPal.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title.tr, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800)),
        content: Text(msg.tr, style: const TextStyle(color: AppColors.inkSoft)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancel'.tr, style: const TextStyle(color: AppColors.muted))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(yes.tr, style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.w800))),
        ],
      ),
    );
    return r == true;
  }

  static Future<bool> openForm(BuildContext c, Widget sheet) async {
    final r = await showModalBottomSheet<bool>(
      context: c,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => sheet,
    );
    return r == true;
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Generic form bottom sheet (used for every "Add ..." form)
// ════════════════════════════════════════════════════════════════════════════
class _F {
  final String key;
  final String label;
  final IconData icon;
  final String type; // text | number | phone | multiline | date | choice | dropdown
  final List<List<String>> options; // [value, label]
  final String initial;
  final bool required;
  final String hint;
  const _F(this.key, this.label, this.icon, {this.type = 'text', this.options = const [], this.initial = '', this.required = false, this.hint = ''});
}

class _FormSheet extends StatefulWidget {
  final String title;
  final String submit;
  final List<_F> fields;

  /// return null when saved, or an error message to show
  final Future<String?> Function(Map<String, String> v) onSubmit;
  const _FormSheet({required this.title, required this.submit, required this.fields, required this.onSubmit});

  @override
  State<_FormSheet> createState() => _FormSheetState();
}

class _FormSheetState extends State<_FormSheet> {
  final Map<String, TextEditingController> _c = {};
  final Map<String, String> _v = {};
  String? _error;
  bool _busy = false;

  static bool _isText(String t) => t == 'text' || t == 'number' || t == 'phone' || t == 'multiline';

  @override
  void initState() {
    super.initState();
    for (final f in widget.fields) {
      if (_isText(f.type)) {
        _c[f.key] = TextEditingController(text: f.initial);
      } else if (f.type == 'date') {
        _v[f.key] = f.initial.isEmpty ? _K.ymd(DateTime.now()) : f.initial;
      } else if (f.type == 'choice') {
        _v[f.key] = f.initial.isNotEmpty ? f.initial : (f.options.isNotEmpty ? f.options.first[0] : '');
      } else {
        _v[f.key] = f.initial;
      }
    }
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final out = <String, String>{};
    for (final f in widget.fields) {
      final val = _c.containsKey(f.key) ? _c[f.key]!.text.trim() : (_v[f.key] ?? '');
      if (f.required && val.isEmpty) {
        setState(() => _error = '${f.label.tr} ${'is required'.tr}');
        return;
      }
      out[f.key] = val;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await widget.onSubmit(out);
    if (!mounted) return;
    if (err == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _busy = false;
        _error = err.tr;
      });
    }
  }

  Widget _fieldWidget(_F f) {
    switch (f.type) {
      case 'date':
        final d = DateTime.tryParse(_v[f.key] ?? '') ?? DateTime.now();
        return GestureDetector(
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: d,
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
              builder: (ctx, w) => Theme(data: Theme.of(ctx).copyWith(colorScheme: AppPal.picker(AppColors.pink)), child: w!),
            );
            if (picked != null) setState(() => _v[f.key] = _K.ymd(picked));
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.all(Radius.circular(14)), border: Border.all(color: AppColors.line)),
            child: Row(children: [
              Icon(f.icon, size: 20, color: AppColors.pink),
              const SizedBox(width: 10),
              Expanded(child: Text('${f.label.tr}:  ${Hub.date(d.toIso8601String())}', style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w600))),
              const Icon(Icons.edit_calendar_rounded, size: 18, color: AppColors.muted),
            ]),
          ),
        );
      case 'choice':
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text(f.label.tr, style: const TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w700)),
          ),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final o in f.options)
              GestureDetector(
                onTap: () => setState(() => _v[f.key] = o[0]),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    gradient: _v[f.key] == o[0] ? AppColors.gradient : null,
                    color: _v[f.key] == o[0] ? null : AppPal.soft,
                    borderRadius: const BorderRadius.all(Radius.circular(20)),
                  ),
                  child: Text(o[1].tr, style: TextStyle(color: _v[f.key] == o[0] ? Colors.white : AppColors.ink, fontWeight: FontWeight.w800, fontSize: 13)),
                ),
              ),
          ]),
        ]);
      case 'dropdown':
        final cur = f.options.any((o) => o[0] == _v[f.key]) ? _v[f.key] : null;
        return InputDecorator(
          decoration: Hub.field(f.label.tr, icon: f.icon),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: cur,
              isExpanded: true,
              isDense: true,
              hint: Text(f.hint.isEmpty ? f.label.tr : f.hint.tr, style: const TextStyle(color: AppColors.muted)),
              items: [for (final o in f.options) DropdownMenuItem<String>(value: o[0], child: Text(o[1], overflow: TextOverflow.ellipsis))],
              onChanged: (x) => setState(() => _v[f.key] = x ?? ''),
            ),
          ),
        );
      default:
        return TextField(
          controller: _c[f.key],
          keyboardType: f.type == 'number'
              ? const TextInputType.numberWithOptions(decimal: true)
              : f.type == 'phone'
                  ? TextInputType.phone
                  : f.type == 'multiline'
                      ? TextInputType.multiline
                      : TextInputType.text,
          inputFormatters: f.type == 'number' ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))] : null,
          maxLines: f.type == 'multiline' ? 3 : 1,
          textCapitalization: f.type == 'text' ? TextCapitalization.sentences : TextCapitalization.none,
          style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w600),
          decoration: Hub.field(f.label.tr, hint: f.hint.isEmpty ? null : f.hint.tr, icon: f.icon),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.vertical(top: Radius.circular(26))),
      padding: EdgeInsets.fromLTRB(18, 12, 18, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(4)))),
            const SizedBox(height: 14),
            Text(widget.title.tr, style: const TextStyle(color: AppColors.ink, fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            for (final f in widget.fields) ...[_fieldWidget(f), const SizedBox(height: 12)],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10, left: 4),
                child: Text(_error!, style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.w700, fontSize: 13)),
              ),
            HubButton(widget.submit.tr, _submit, busy: _busy),
          ]),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Kaata home
// ════════════════════════════════════════════════════════════════════════════
class KaataScreen extends StatefulWidget {
  const KaataScreen({super.key});
  @override
  State<KaataScreen> createState() => _KaataScreenState();
}

class _KaataScreenState extends State<KaataScreen> {
  final _store = KaataStore.instance;
  int _tab = 0;
  String _q = '';
  String _filter = 'all'; // all | get | give
  bool _ready = false;

  static const _tabs = ['Customers', 'Cashbook', 'Products', 'Recurring'];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _store.load();
    if (!mounted) return;
    setState(() => _ready = true);
  }

  // ── add actions ──────────────────────────────────────────────────────────
  Future<void> _addPerson() async {
    await _K.openForm(
      context,
      _FormSheet(
        title: 'Add person',
        submit: 'Save',
        fields: const [
          _F('name', 'Name', Icons.person_rounded, required: true),
          _F('phone', 'Phone (for reminders)', Icons.phone_rounded, type: 'phone'),
          _F('type', 'Type', Icons.category_rounded, type: 'choice', options: [
            ['customer', 'Customer'],
            ['supplier', 'Supplier'],
            ['friend', 'Friend'],
          ]),
        ],
        onSubmit: (v) async {
          await _store.addPerson(name: v['name']!, phone: v['phone']!, type: v['type']!);
          return null;
        },
      ),
    );
  }

  Future<void> _addCash() async {
    await _K.openForm(
      context,
      _FormSheet(
        title: 'Add income / expense',
        submit: 'Save',
        fields: const [
          _F('kind', 'Type', Icons.swap_vert_rounded, type: 'choice', options: [
            ['income', 'Income'],
            ['expense', 'Expense'],
          ], initial: 'income'),
          _F('amount', 'Amount', Icons.payments_rounded, type: 'number', required: true),
          _F('category', 'Category (rent, stock, salary ...)', Icons.label_rounded),
          _F('note', 'Note', Icons.notes_rounded),
          _F('date', 'Date', Icons.event_rounded, type: 'date'),
        ],
        onSubmit: (v) async {
          final a = _K.amount(v['amount']!);
          if (a <= 0) return 'Enter a valid amount';
          await _store.addCash(kind: v['kind']!, amount: a, category: v['category']!, note: v['note']!, date: _K.when(v['date']!));
          return null;
        },
      ),
    );
  }

  Future<void> _addProduct() async {
    await _K.openForm(
      context,
      _FormSheet(
        title: 'Add product',
        submit: 'Save',
        fields: const [
          _F('name', 'Product name', Icons.inventory_2_rounded, required: true),
          _F('unit', 'Unit', Icons.straighten_rounded, hint: 'pcs, kg, box ...', initial: 'pcs'),
          _F('price', 'Price', Icons.sell_rounded, type: 'number'),
          _F('stock', 'Opening stock', Icons.warehouse_rounded, type: 'number'),
        ],
        onSubmit: (v) async {
          await _store.addProduct(name: v['name']!, unit: v['unit']!, price: _K.amount(v['price']!), stock: _K.amount(v['stock']!));
          return null;
        },
      ),
    );
  }

  Future<void> _addRecurring() async {
    final opts = <List<String>>[
      ['out', _store.outLabel],
      ['in', _store.inLabel],
      ['income', 'Income'],
      ['expense', 'Expense'],
    ];
    await _K.openForm(
      context,
      _FormSheet(
        title: 'Add recurring entry',
        submit: 'Save',
        fields: [
          _F('kind', 'Type', Icons.swap_vert_rounded, type: 'choice', options: opts, initial: 'out'),
          _F('person', 'Person (for ledger entries)', Icons.person_rounded, type: 'dropdown', options: [
            for (final p in _store.people) [p.id, p.name]
          ]),
          const _F('category', 'Category (for income / expense)', Icons.label_rounded),
          const _F('amount', 'Amount', Icons.payments_rounded, type: 'number', required: true),
          const _F('note', 'Note', Icons.notes_rounded),
          const _F('frequency', 'Repeats', Icons.event_repeat_rounded, type: 'choice', options: [
            ['daily', 'Daily'],
            ['weekly', 'Weekly'],
            ['monthly', 'Monthly'],
          ], initial: 'monthly'),
          const _F('date', 'First date', Icons.event_rounded, type: 'date'),
        ],
        onSubmit: (v) async {
          final a = _K.amount(v['amount']!);
          if (a <= 0) return 'Enter a valid amount';
          final kind = v['kind']!;
          final isCash = kind == 'income' || kind == 'expense';
          if (!isCash && (v['person'] ?? '').isEmpty) return 'Choose a person for this entry';
          await _store.addRecurring(
            kind: kind,
            personId: isCash ? '' : v['person']!,
            category: isCash ? v['category']! : '',
            amount: a,
            note: v['note']!,
            frequency: v['frequency']!,
            start: DateTime.tryParse(v['date']!) ?? DateTime.now(),
          );
          return null;
        },
      ),
    );
  }

  void _onAdd() {
    switch (_tab) {
      case 0:
        _addPerson();
        break;
      case 1:
        _addCash();
        break;
      case 2:
        _addProduct();
        break;
      default:
        _addRecurring();
    }
  }

  Future<void> _openPerson(KaataPerson p) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => KaataPersonScreen(personId: p.id)));
  }

  Future<void> _openSettings() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const KaataSettingsScreen()));
  }

  Future<void> _review() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _PendingSheet(),
    );
  }

  // ── build ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    const icons = [Icons.person_add_alt_1_rounded, Icons.add_card_rounded, Icons.add_box_rounded, Icons.event_repeat_rounded];
    const labels = ['Add person', 'Add entry', 'Add product', 'Add recurring'];
    return HubScaffold(
      title: 'Kaata'.tr,
      subtitle: 'Your digital ledger — works offline'.tr,
      actions: [HubIconBtn(Icons.settings_rounded, _openSettings)],
      fab: FloatingActionButton.extended(
        backgroundColor: const Color(0xFFF7F2FF),
        onPressed: _onAdd,
        icon: Icon(icons[_tab], color: AppColors.ink),
        label: Text(labels[_tab].tr, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800)),
      ),
      body: !_ready
          ? const Center(child: CircularProgressIndicator(color: AppColors.ink))
          : AnimatedBuilder(animation: _store, builder: (_, __) => _content()),
    );
  }

  Widget _content() {
    final pending = _store.pendingRecurring();
    return Column(children: [
      _summary(),
      if (pending.isNotEmpty) _pendingBanner(pending.length),
      _tabBar(),
      Expanded(
        child: _tab == 0
            ? _peopleTab()
            : _tab == 1
                ? _cashTab()
                : _tab == 2
                    ? _productsTab()
                    : _recurringTab(),
      ),
    ]);
  }

  Widget _summary() {
    Widget box(String label, double v, Color c, Color bg, IconData icon) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: Hub.card(r: 16),
            child: Row(children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: bg, borderRadius: const BorderRadius.all(Radius.circular(11))),
                child: Icon(icon, color: c, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 11.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(_K.cur(v), style: TextStyle(color: c, fontSize: 17, fontWeight: FontWeight.w900)),
                  ),
                ]),
              ),
            ]),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Row(children: [
        box("You'll get", _store.totalToGet, AppPal.green, AppPal.greenBg, Icons.south_west_rounded),
        const SizedBox(width: 10),
        box("You'll give", _store.totalToGive, AppPal.red, AppPal.redBg, Icons.north_east_rounded),
      ]),
    );
  }

  Widget _pendingBanner(int n) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: GestureDetector(
        onTap: _review,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(color: AppPal.amberBg, borderRadius: const BorderRadius.all(Radius.circular(14))),
          child: Row(children: [
            Icon(Icons.event_available_rounded, color: AppPal.amber, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text('$n ${'recurring entries are waiting for your review'.tr}', style: TextStyle(color: AppPal.amber, fontWeight: FontWeight.w800, fontSize: 13)),
            ),
            Icon(Icons.chevron_right_rounded, color: AppPal.amber),
          ]),
        ),
      ),
    );
  }

  Widget _tabBar() {
    return SizedBox(
      height: 54,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        itemCount: _tabs.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final on = _tab == i;
          return GestureDetector(
            onTap: () => setState(() => _tab = i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: on ? AppColors.gradient : null,
                color: on ? null : AppPal.card,
                borderRadius: const BorderRadius.all(Radius.circular(20)),
                boxShadow: on ? null : AppPal.shadow,
              ),
              child: Text(_tabs[i].tr, style: TextStyle(color: on ? Colors.white : AppColors.ink, fontWeight: FontWeight.w800, fontSize: 13)),
            ),
          );
        },
      ),
    );
  }

  // ── Customers tab ────────────────────────────────────────────────────────
  Widget _peopleTab() {
    var list = _store.people.where((p) {
      if (_q.isEmpty) return true;
      final q = _q.toLowerCase();
      return p.name.toLowerCase().contains(q) || p.phone.contains(q);
    }).toList();
    if (_filter == 'get') list = list.where((p) => _store.balanceOf(p.id) > 0.004).toList();
    if (_filter == 'give') list = list.where((p) => _store.balanceOf(p.id) < -0.004).toList();
    list.sort((a, b) => _store.balanceOf(b.id).abs().compareTo(_store.balanceOf(a.id).abs()));

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: TextField(
          onChanged: (v) => setState(() => _q = v.trim()),
          style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w600),
          decoration: Hub.field('Search people'.tr, icon: Icons.search_rounded),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
        child: Row(children: [
          for (final f in const [
            ['all', 'All'],
            ['get', "You'll get"],
            ['give', "You'll give"],
          ]) ...[
            GestureDetector(
              onTap: () => setState(() => _filter = f[0]),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: _filter == f[0] ? AppColors.lavender : AppPal.tintPurple,
                  borderRadius: const BorderRadius.all(Radius.circular(16)),
                ),
                child: Text(f[1].tr, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800, fontSize: 12)),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ]),
      ),
      Expanded(
        child: list.isEmpty
            ? _empty(_store.people.isEmpty ? 'Add the people you deal with — customers, suppliers, friends.' : 'No one matches.', Icons.menu_book_rounded)
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _personTile(list[i]),
              ),
      ),
    ]);
  }

  Widget _personTile(KaataPerson p) {
    final b = _store.balanceOf(p.id);
    final owes = b > 0.004;
    final give = b < -0.004;
    final last = _store.lastActivity(p.id);
    final typeColor = p.type == 'supplier' ? AppColors.inkSoft : (p.type == 'friend' ? AppPal.amber : AppColors.pink);
    return GestureDetector(
      onTap: () => _openPerson(p),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: Hub.card(r: 16),
        child: Row(children: [
          _Avatar(p.name),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 4),
              Row(children: [
                HubChip(p.type.toUpperCase().tr, typeColor),
                if (last != null) ...[
                  const SizedBox(width: 8),
                  Flexible(child: Text(Hub.date(last), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 11.5))),
                ],
              ]),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(_K.cur(b), style: TextStyle(color: owes ? AppPal.green : (give ? AppPal.red : AppColors.muted), fontWeight: FontWeight.w900, fontSize: 15)),
            const SizedBox(height: 2),
            Text(owes ? "You'll get".tr : (give ? "You'll give".tr : 'Settled'.tr), style: const TextStyle(color: AppColors.muted, fontSize: 11, fontWeight: FontWeight.w700)),
          ]),
        ]),
      ),
    );
  }

  Widget _empty(String text, IconData icon) {
    return ListView(children: [
      const SizedBox(height: 60),
      Icon(icon, size: 54, color: AppColors.ink.withValues(alpha: 0.35)),
      const SizedBox(height: 10),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Text(text.tr, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
      ),
    ]);
  }

  // ── Cashbook tab ─────────────────────────────────────────────────────────
  Widget _cashTab() {
    final now = DateTime.now();
    final inc = _store.cashTotal('income', year: now.year, month: now.month);
    final exp = _store.cashTotal('expense', year: now.year, month: now.month);
    final net = inc - exp;
    final list = _store.cash.toList()..sort((a, b) => b.date.compareTo(a.date));
    final shown = list.take(300).toList();

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: Hub.card(),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('This month'.tr, style: const TextStyle(color: AppColors.muted, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.4)),
            const SizedBox(height: 8),
            Row(children: [
              _mini('Income', _K.cur(inc), AppPal.green),
              _mini('Expense', _K.cur(exp), AppPal.red),
              _mini('Net', '${net < 0 ? '-' : ''}${_K.cur(net)}', net < 0 ? AppPal.red : AppColors.ink),
            ]),
          ]),
        ),
      ),
      Expanded(
        child: shown.isEmpty
            ? _empty('Record your daily income and expenses here.', Icons.account_balance_wallet_rounded)
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                itemCount: shown.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final c = shown[i];
                  final isIn = c.kind == 'income';
                  final col = isIn ? AppPal.green : AppPal.red;
                  final sub = [Hub.date(c.date), if (c.note.isNotEmpty) c.note].join(' · ');
                  return Container(
                    padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                    decoration: Hub.card(r: 14),
                    child: Row(children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(color: isIn ? AppPal.greenBg : AppPal.redBg, borderRadius: const BorderRadius.all(Radius.circular(11))),
                        child: Icon(isIn ? Icons.south_west_rounded : Icons.north_east_rounded, color: col, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(c.category.isEmpty ? _K.kindLabel(c.kind) : c.category, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800)),
                          Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                        ]),
                      ),
                      Text('${isIn ? '+' : '-'}${_K.cur(c.amount)}', style: TextStyle(color: col, fontWeight: FontWeight.w900)),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.muted),
                        onPressed: () async {
                          if (await _K.confirm(context, 'Delete entry?', 'This entry will be removed from your cashbook.')) {
                            _store.deleteCash(c.id);
                          }
                        },
                      ),
                    ]),
                  );
                },
              ),
      ),
    ]);
  }

  Widget _mini(String label, String value, Color c) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label.tr, style: const TextStyle(color: AppColors.muted, fontSize: 11.5, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(value, style: TextStyle(color: c, fontWeight: FontWeight.w900, fontSize: 15))),
        ]),
      );

  // ── Products tab ─────────────────────────────────────────────────────────
  Widget _productsTab() {
    final list = _store.products.toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    if (list.isEmpty) return _empty('Add products to keep track of your stock.', Icons.inventory_2_rounded);
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final p = list[i];
        final low = p.stock <= 0;
        return GestureDetector(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => KaataProductScreen(productId: p.id))),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: Hub.card(r: 16),
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(gradient: LinearGradient(colors: AppColors.headerGradient), borderRadius: BorderRadius.all(Radius.circular(12))),
                child: const Icon(Icons.inventory_2_rounded, color: AppColors.ink, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800, fontSize: 15)),
                  Text('${_K.cur(p.price)} / ${p.unit}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(_K.money(p.stock), style: TextStyle(color: low ? AppPal.red : AppColors.ink, fontWeight: FontWeight.w900, fontSize: 17)),
                Text(low ? 'Out of stock'.tr : 'in stock'.tr, style: TextStyle(color: low ? AppPal.red : AppColors.muted, fontSize: 11, fontWeight: FontWeight.w700)),
              ]),
            ]),
          ),
        );
      },
    );
  }

  // ── Recurring tab ────────────────────────────────────────────────────────
  Widget _recurringTab() {
    final list = _store.recurring.toList()..sort((a, b) => a.nextDate.compareTo(b.nextDate));
    if (list.isEmpty) return _empty('Schedule repeating entries, income and expenses. You review each one before it goes into your ledger.', Icons.event_repeat_rounded);
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final r = list[i];
        final col = _K.kindColor(r.kind);
        return Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
          decoration: Hub.card(r: 16),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: col.withValues(alpha: 0.12), borderRadius: const BorderRadius.all(Radius.circular(12))),
              child: Icon(Icons.event_repeat_rounded, color: col, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_K.recTitle(r), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800)),
                Text('${_K.kindLabel(r.kind)} · ${_K.cur(r.amount)} · ${_K.freqLabel(r.frequency)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                Text('${'Next'.tr}: ${Hub.date(r.nextDate)}', style: const TextStyle(color: AppColors.inkSoft, fontSize: 11.5, fontWeight: FontWeight.w700)),
              ]),
            ),
            Switch(value: r.active, onChanged: (v) => _store.setRecurringActive(r.id, v)),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.muted),
              onPressed: () async {
                if (await _K.confirm(context, 'Delete recurring entry?', 'It will stop repeating. Entries already in your ledger stay.')) {
                  _store.deleteRecurring(r.id);
                }
              },
            ),
          ]),
        );
      },
    );
  }
}

class _Avatar extends StatelessWidget {
  final String name;
  final double size;
  const _Avatar(this.name, {this.size = 44});
  @override
  Widget build(BuildContext context) {
    final t = name.trim();
    final letter = t.isEmpty ? '?' : String.fromCharCode(t.runes.first).toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(gradient: AppColors.gradient, shape: BoxShape.circle),
      child: Text(letter, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: size * 0.4)),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Review sheet for due recurring entries  (Add / Skip)
// ════════════════════════════════════════════════════════════════════════════
class _PendingSheet extends StatefulWidget {
  const _PendingSheet();
  @override
  State<_PendingSheet> createState() => _PendingSheetState();
}

class _PendingSheetState extends State<_PendingSheet> {
  bool _closing = false;

  @override
  Widget build(BuildContext context) {
    final s = KaataStore.instance;
    return AnimatedBuilder(
      animation: s,
      builder: (ctx, _) {
        final items = s.pendingRecurring();
        if (items.isEmpty && !_closing) {
          _closing = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) Navigator.of(context).maybePop();
          });
        }
        return Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.8),
          decoration: BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.vertical(top: Radius.circular(26))),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: SafeArea(
            top: false,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(4)))),
              const SizedBox(height: 14),
              Text('Review recurring entries'.tr, style: const TextStyle(color: AppColors.ink, fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('Nothing is added until you tap Add.'.tr, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final r = items[i];
                    final col = _K.kindColor(r.kind);
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: AppPal.soft, borderRadius: const BorderRadius.all(Radius.circular(16))),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text(_K.recTitle(r), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800, fontSize: 15))),
                          Text(_K.cur(r.amount), style: TextStyle(color: col, fontWeight: FontWeight.w900, fontSize: 15)),
                        ]),
                        const SizedBox(height: 2),
                        Text('${_K.kindLabel(r.kind)} · ${Hub.date(r.nextDate)}${r.note.isEmpty ? '' : ' · ${r.note}'}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                        const SizedBox(height: 10),
                        Row(children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => s.skipRecurring(r.id),
                              child: Container(
                                height: 42,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(color: AppPal.card, border: Border.all(color: AppColors.line), borderRadius: const BorderRadius.all(Radius.circular(12))),
                                child: Text('Skip'.tr, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => s.approveRecurring(r.id),
                              child: Container(
                                height: 42,
                                alignment: Alignment.center,
                                decoration: const BoxDecoration(gradient: LinearGradient(colors: AppColors.softColors), borderRadius: BorderRadius.all(Radius.circular(12))),
                                child: Text('Add'.tr, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800)),
                              ),
                            ),
                          ),
                        ]),
                      ]),
                    );
                  },
                ),
              ),
            ]),
          ),
        );
      },
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// One person's page: balance, entries, record money, reminder
// ════════════════════════════════════════════════════════════════════════════
class KaataPersonScreen extends StatefulWidget {
  final String personId;
  const KaataPersonScreen({super.key, required this.personId});
  @override
  State<KaataPersonScreen> createState() => _KaataPersonScreenState();
}

class _KaataPersonScreenState extends State<KaataPersonScreen> {
  final _store = KaataStore.instance;
  bool _left = false;

  Future<void> _record(String kind) async {
    await _K.openForm(
      context,
      _FormSheet(
        title: kind == 'out' ? _store.outLabel : _store.inLabel,
        submit: 'Save',
        fields: const [
          _F('amount', 'Amount', Icons.payments_rounded, type: 'number', required: true),
          _F('note', 'Note (what was it for?)', Icons.notes_rounded),
          _F('date', 'Date', Icons.event_rounded, type: 'date'),
        ],
        onSubmit: (v) async {
          final a = _K.amount(v['amount']!);
          if (a <= 0) return 'Enter a valid amount';
          await _store.addEntry(personId: widget.personId, kind: kind, amount: a, note: v['note']!, date: _K.when(v['date']!));
          return null;
        },
      ),
    );
  }

  Future<void> _edit(KaataPerson p) async {
    await _K.openForm(
      context,
      _FormSheet(
        title: 'Edit person',
        submit: 'Save',
        fields: [
          _F('name', 'Name', Icons.person_rounded, required: true, initial: p.name),
          _F('phone', 'Phone (for reminders)', Icons.phone_rounded, type: 'phone', initial: p.phone),
          _F('type', 'Type', Icons.category_rounded, type: 'choice', initial: p.type, options: const [
            ['customer', 'Customer'],
            ['supplier', 'Supplier'],
            ['friend', 'Friend'],
          ]),
        ],
        onSubmit: (v) async {
          await _store.updatePerson(p.id, name: v['name']!, phone: v['phone']!, type: v['type']!);
          return null;
        },
      ),
    );
  }

  Future<void> _delete(KaataPerson p) async {
    final ok = await _K.confirm(context, 'Delete this person?', 'All entries of this person will be deleted too.');
    if (!ok) return;
    await _store.deletePerson(p.id);
    if (mounted) Navigator.pop(context);
  }

  void _remind(KaataPerson p, double bal) {
    if (bal <= 0.004) {
      Hub.toast(context, 'Nothing to remind — this person does not owe you.'.tr);
      return;
    }
    final text = '${'Hello'.tr} ${p.name}, ${'this is a friendly reminder that your balance with me is'.tr} ${_K.cur(bal)}. ${'Please clear it when you can. Thank you!'.tr}';
    Share.share(text);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        final p = _store.personById(widget.personId);
        if (p == null) {
          if (!_left) {
            _left = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) Navigator.of(context).maybePop();
            });
          }
          return const Scaffold(body: SizedBox.shrink());
        }
        final bal = _store.balanceOf(p.id);
        final owes = bal > 0.004;
        final give = bal < -0.004;

        final asc = _store.entries.where((e) => e.personId == p.id).toList()..sort((a, b) => a.date.compareTo(b.date));
        double run = 0;
        final running = <String, double>{};
        for (final e in asc) {
          run += e.signed;
          running[e.id] = run;
        }
        final list = asc.reversed.toList();

        return HubScaffold(
          title: p.name,
          subtitle: p.phone.isEmpty ? p.type.tr : '${p.type.tr} · ${p.phone}',
          actions: [
            HubIconBtn(Icons.notifications_active_rounded, () => _remind(p, bal)),
            HubIconBtn(Icons.edit_rounded, () => _edit(p)),
            HubIconBtn(Icons.delete_outline_rounded, () => _delete(p)),
          ],
          body: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: Hub.card(),
                child: Row(children: [
                  _Avatar(p.name, size: 50),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(owes ? "You'll get".tr : (give ? "You'll give".tr : 'Settled'.tr), style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w800, fontSize: 12)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(_K.cur(bal), style: TextStyle(color: owes ? AppPal.green : (give ? AppPal.red : AppColors.ink), fontWeight: FontWeight.w900, fontSize: 28)),
                      ),
                    ]),
                  ),
                  if (owes)
                    GestureDetector(
                      onTap: () => _remind(p, bal),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(color: AppPal.greenBg, borderRadius: const BorderRadius.all(Radius.circular(14))),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.chat_rounded, size: 17, color: AppPal.green),
                          const SizedBox(width: 6),
                          Text('Remind'.tr, style: TextStyle(color: AppPal.green, fontWeight: FontWeight.w800, fontSize: 13)),
                        ]),
                      ),
                    ),
                ]),
              ),
            ),
            Expanded(
              child: list.isEmpty
                  ? ListView(children: [
                      const SizedBox(height: 70),
                      Icon(Icons.receipt_long_rounded, size: 52, color: AppColors.ink.withValues(alpha: 0.35)),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 36),
                        child: Text('No entries yet. Record what they took or paid.'.tr, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
                      ),
                    ])
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) => _entryTile(list[i], running[list[i].id] ?? 0),
                    ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(16, 10, 16, 12 + MediaQuery.of(context).padding.bottom),
              decoration: BoxDecoration(color: AppPal.card, boxShadow: AppPal.shadow),
              child: Row(children: [
                Expanded(child: _bigBtn(_store.outLabel.tr, Icons.north_east_rounded, AppPal.red, () => _record('out'))),
                const SizedBox(width: 12),
                Expanded(child: _bigBtn(_store.inLabel.tr, Icons.south_west_rounded, AppPal.green, () => _record('in'))),
              ]),
            ),
          ]),
        );
      },
    );
  }

  Widget _bigBtn(String label, IconData icon, Color c, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: c, borderRadius: const BorderRadius.all(Radius.circular(14))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: Colors.white, size: 19),
            const SizedBox(width: 6),
            Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15))),
          ]),
        ),
      );

  Widget _entryTile(KaataEntry e, double running) {
    final isOut = e.kind == 'out';
    final col = isOut ? AppPal.red : AppPal.green;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: Hub.card(r: 14),
      child: Row(children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: isOut ? AppPal.redBg : AppPal.greenBg, borderRadius: const BorderRadius.all(Radius.circular(11))),
          child: Icon(isOut ? Icons.north_east_rounded : Icons.south_west_rounded, color: col, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_K.kindLabel(e.kind), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800)),
            Text(e.note.isEmpty ? Hub.date(e.date) : '${Hub.date(e.date)} · ${e.note}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(_K.cur(e.amount), style: TextStyle(color: col, fontWeight: FontWeight.w900)),
          Text('${'Bal'.tr} ${running < 0 ? '-' : ''}${_K.cur(running)}', style: const TextStyle(color: AppColors.muted, fontSize: 10.5)),
        ]),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.muted),
          onPressed: () async {
            if (await _K.confirm(context, 'Delete entry?', 'The balance will be updated.')) {
              _store.deleteEntry(e.id);
            }
          },
        ),
      ]),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Product page: stock in / out + stock history
// ════════════════════════════════════════════════════════════════════════════
class KaataProductScreen extends StatefulWidget {
  final String productId;
  const KaataProductScreen({super.key, required this.productId});
  @override
  State<KaataProductScreen> createState() => _KaataProductScreenState();
}

class _KaataProductScreenState extends State<KaataProductScreen> {
  final _store = KaataStore.instance;
  bool _left = false;

  Future<void> _adjust(bool isIn) async {
    await _K.openForm(
      context,
      _FormSheet(
        title: isIn ? 'Stock in' : 'Stock out',
        submit: 'Save',
        fields: const [
          _F('qty', 'Quantity', Icons.numbers_rounded, type: 'number', required: true),
          _F('note', 'Note', Icons.notes_rounded),
        ],
        onSubmit: (v) async {
          final q = _K.amount(v['qty']!);
          if (q <= 0) return 'Enter a valid quantity';
          final p = _store.productById(widget.productId);
          if (p == null) return 'Product not found';
          if (!isIn && q > p.stock) return 'Not enough stock';
          await _store.adjustStock(widget.productId, isIn ? q : -q, note: v['note']!);
          return null;
        },
      ),
    );
  }

  Future<void> _delete() async {
    final ok = await _K.confirm(context, 'Delete this product?', 'Its stock history will be deleted too.');
    if (!ok) return;
    await _store.deleteProduct(widget.productId);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        final p = _store.productById(widget.productId);
        if (p == null) {
          if (!_left) {
            _left = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) Navigator.of(context).maybePop();
            });
          }
          return const Scaffold(body: SizedBox.shrink());
        }
        final logs = _store.logsOf(p.id);
        final low = p.stock <= 0;
        return HubScaffold(
          title: p.name,
          subtitle: '${_K.cur(p.price)} / ${p.unit}',
          actions: [HubIconBtn(Icons.delete_outline_rounded, _delete)],
          body: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: Hub.card(),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('In stock'.tr, style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w800, fontSize: 12)),
                      Text('${_K.money(p.stock)} ${p.unit}', style: TextStyle(color: low ? AppPal.red : AppColors.ink, fontWeight: FontWeight.w900, fontSize: 28)),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('Stock value'.tr, style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w800, fontSize: 12)),
                    Text(_K.cur(p.stock * p.price), style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w900, fontSize: 16)),
                  ]),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Row(children: [
                Expanded(child: HubButton('Stock out'.tr, () => _adjust(false), icon: Icons.remove_circle_outline_rounded)),
                const SizedBox(width: 12),
                Expanded(child: HubButton('Stock in'.tr, () => _adjust(true), icon: Icons.add_circle_outline_rounded)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text('STOCK HISTORY'.tr, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Hub.grey, letterSpacing: 1.2)),
              ),
            ),
            Expanded(
              child: logs.isEmpty
                  ? Center(child: Text('No stock changes yet.'.tr, style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                      itemCount: logs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final l = logs[i];
                        final isIn = l.change > 0;
                        final col = isIn ? AppPal.green : AppPal.red;
                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: Hub.card(r: 14),
                          child: Row(children: [
                            Icon(isIn ? Icons.add_circle_rounded : Icons.remove_circle_rounded, color: col, size: 24),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('${isIn ? '+' : '-'}${_K.money(l.change)} ${p.unit}', style: TextStyle(color: col, fontWeight: FontWeight.w900)),
                                Text(l.note.isEmpty ? Hub.dateTime(l.date) : '${Hub.dateTime(l.date)} · ${l.note}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                              ]),
                            ),
                            Text('${'Stock'.tr}: ${_K.money(l.after)}', style: const TextStyle(color: AppColors.inkSoft, fontWeight: FontWeight.w700, fontSize: 12)),
                          ]),
                        );
                      },
                    ),
            ),
          ]),
        );
      },
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Settings: button wording, currency, language, cloud backup, delete data
// ════════════════════════════════════════════════════════════════════════════
class KaataSettingsScreen extends StatefulWidget {
  const KaataSettingsScreen({super.key});
  @override
  State<KaataSettingsScreen> createState() => _KaataSettingsScreenState();
}

class _KaataSettingsScreenState extends State<KaataSettingsScreen> {
  final _store = KaataStore.instance;
  bool _busy = false;
  String _status = '';

  Future<void> _editWording() async {
    await _K.openForm(
      context,
      _FormSheet(
        title: 'Buttons & currency',
        submit: 'Save',
        fields: [
          _F('out', 'Money-out button', Icons.north_east_rounded, initial: _store.outLabel, required: true, hint: 'e.g. You Gave, Credit, Udhaar'),
          _F('in', 'Money-in button', Icons.south_west_rounded, initial: _store.inLabel, required: true, hint: 'e.g. You Got, Payment, Jama'),
          _F('cur', 'Currency symbol', Icons.currency_exchange_rounded, initial: _store.currency, required: true, hint: '₹  ؋  \$  Rs'),
        ],
        onSubmit: (v) async {
          await _store.setWording(outLabel: v['out'], inLabel: v['in'], currency: v['cur']);
          return null;
        },
      ),
    );
  }

  Future<void> _run(Future<Map<String, dynamic>> Function() job, {String? okFallback}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = '';
    });
    final res = await job();
    if (!mounted) return;
    final ok = res['success'] == true;
    final msg = (res['message'] ?? (ok ? (okFallback ?? 'Done') : 'Something went wrong')).toString();
    setState(() {
      _busy = false;
      _status = msg;
    });
    Hub.toast(context, msg.tr, error: !ok);
  }

  Future<void> _restore() async {
    final ok = await _K.confirm(context, 'Restore from cloud?', 'This replaces the Kaata on this phone with your last cloud backup.', yes: 'Restore');
    if (!ok) return;
    await _run(KaataCloud.restore);
  }

  Future<void> _deleteCloud() async {
    final ok = await _K.confirm(context, 'Delete cloud backup?', 'Your backup is removed from our server. The Kaata on this phone is not touched.');
    if (!ok) return;
    await _run(KaataCloud.deleteCloud);
  }

  Future<void> _deletePhone() async {
    final ok = await _K.confirm(context, 'Delete all Kaata data?', 'Everything in your Kaata on this phone will be erased. This cannot be undone.', yes: 'Delete all');
    if (!ok) return;
    await _store.clearAll();
    if (mounted) Hub.toast(context, 'Your Kaata data was deleted from this phone.'.tr);
  }

  Widget _section(String title, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8, top: 4),
            child: Text(title.tr, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Hub.grey, letterSpacing: 1.2)),
          ),
          Container(width: double.infinity, padding: const EdgeInsets.all(14), decoration: Hub.card(), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return HubScaffold(
      title: 'Kaata Settings'.tr,
      subtitle: 'Wording, language & backup'.tr,
      body: AnimatedBuilder(
        animation: Listenable.merge([_store, AppSettings.instance]),
        builder: (context, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 30), children: [
          _section('BUTTONS & CURRENCY', [
            Row(children: [
              Expanded(child: _pill(_store.outLabel.tr, AppPal.red, AppPal.redBg)),
              const SizedBox(width: 10),
              Expanded(child: _pill(_store.inLabel.tr, AppPal.green, AppPal.greenBg)),
              const SizedBox(width: 10),
              _pill(_store.currency, AppColors.ink, AppPal.tintPurple),
            ]),
            const SizedBox(height: 12),
            HubButton('Change wording'.tr, _editWording, icon: Icons.edit_rounded),
          ]),
          _section('LANGUAGE', [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final l in AppSettings.languages)
                GestureDetector(
                  onTap: () => AppSettings.instance.setLanguage(l.code),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      gradient: AppSettings.instance.lang == l.code ? AppColors.gradient : null,
                      color: AppSettings.instance.lang == l.code ? null : AppPal.soft,
                      borderRadius: const BorderRadius.all(Radius.circular(18)),
                    ),
                    child: Text(l.name, style: TextStyle(color: AppSettings.instance.lang == l.code ? Colors.white : AppColors.ink, fontWeight: FontWeight.w800, fontSize: 12.5)),
                  ),
                ),
            ]),
          ]),
          _section('CLOUD BACKUP', [
            Text('Your Kaata is saved on this phone and works offline. Sign in to back it up and restore it on a new phone.'.tr, style: const TextStyle(color: AppColors.inkSoft, fontSize: 13)),
            const SizedBox(height: 12),
            HubButton('Back up now'.tr, () => _run(KaataCloud.backup), busy: _busy, icon: Icons.cloud_upload_rounded),
            const SizedBox(height: 10),
            _outlineBtn('Restore from backup'.tr, Icons.cloud_download_rounded, AppColors.ink, _restore),
            const SizedBox(height: 10),
            _outlineBtn('Delete cloud backup'.tr, Icons.cloud_off_rounded, AppPal.red, _deleteCloud),
            if (_status.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_status.tr, style: const TextStyle(color: AppColors.muted, fontSize: 12.5, fontWeight: FontWeight.w600))),
          ]),
          _section('YOUR DATA', [
            Text('Kaata is a record-keeping tool. It is not a bank, a lender, or a payment service — it does not move money or charge interest.'.tr, style: const TextStyle(color: AppColors.inkSoft, fontSize: 13)),
            const SizedBox(height: 12),
            _outlineBtn('Delete all Kaata data on this phone'.tr, Icons.delete_forever_rounded, AppPal.red, _deletePhone),
          ]),
        ]),
      ),
    );
  }

  Widget _pill(String t, Color c, Color bg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, borderRadius: const BorderRadius.all(Radius.circular(12))),
        child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c, fontWeight: FontWeight.w900, fontSize: 13)),
      );

  Widget _outlineBtn(String label, IconData icon, Color c, VoidCallback onTap) => GestureDetector(
        onTap: _busy ? null : onTap,
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: AppPal.card, border: Border.all(color: c.withValues(alpha: 0.4)), borderRadius: const BorderRadius.all(Radius.circular(14))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: c, size: 19),
            const SizedBox(width: 8),
            Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 14))),
          ]),
        ),
      );
}
