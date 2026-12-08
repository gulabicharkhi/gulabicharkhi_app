import 'package:flutter/material.dart';
import '../services/hub_service.dart';
import '../services/page_content_service.dart';
import '../widgets/hub_widgets.dart';
import '../utils/app_theme.dart';

/// Admin-only editor for the text pages: Rules, Scoring Rules, Getting Started, Insurance.
/// Pops with `true` when something was saved / reset so the caller reloads.
class PageEditorScreen extends StatefulWidget {
  final String pageKey; // rules | scoring | onboarding | insurance
  final Map<String, dynamic> data;
  const PageEditorScreen({super.key, required this.pageKey, required this.data});

  @override
  State<PageEditorScreen> createState() => _PageEditorScreenState();
}

class _SectionEd {
  String icon;
  final TextEditingController title;
  final TextEditingController points; // one point per line
  _SectionEd(this.icon, String t, String p)
      : title = TextEditingController(text: t),
        points = TextEditingController(text: p);
  void dispose() {
    title.dispose();
    points.dispose();
  }
}

class _StepEd {
  final TextEditingController emoji;
  final TextEditingController title;
  final TextEditingController text;
  _StepEd(String e, String t, String x)
      : emoji = TextEditingController(text: e),
        title = TextEditingController(text: t),
        text = TextEditingController(text: x);
  void dispose() {
    emoji.dispose();
    title.dispose();
    text.dispose();
  }
}

class _PageEditorScreenState extends State<PageEditorScreen> {
  final _title = TextEditingController();
  final _subtitle = TextEditingController();
  final _intro = TextEditingController();
  final _coverTitle = TextEditingController();
  final _coverPoints = TextEditingController();
  final List<_SectionEd> _sections = [];
  final List<_StepEd> _steps = [];
  // removed rows are disposed with the screen (disposing while still on screen would assert)
  final List<_SectionEd> _trashS = [];
  final List<_StepEd> _trashT = [];
  bool _busy = false;

  bool get _isRules => widget.pageKey == 'rules' || widget.pageKey == 'scoring';
  bool get _isOnboarding => widget.pageKey == 'onboarding';
  bool get _isInsurance => widget.pageKey == 'insurance';

  static String _s(dynamic v) => (v ?? '').toString();

  @override
  void initState() {
    super.initState();
    _fill(widget.data);
  }

  @override
  void dispose() {
    for (final c in [_title, _subtitle, _intro, _coverTitle, _coverPoints]) {
      c.dispose();
    }
    for (final s in _sections) {
      s.dispose();
    }
    for (final s in _steps) {
      s.dispose();
    }
    for (final s in _trashS) {
      s.dispose();
    }
    for (final s in _trashT) {
      s.dispose();
    }
    super.dispose();
  }

  List<String> _lines(TextEditingController c) =>
      c.text.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  void _fill(Map<String, dynamic> d) {
    for (final s in _sections) {
      s.dispose();
    }
    for (final s in _steps) {
      s.dispose();
    }
    _sections.clear();
    _steps.clear();
    _title.text = _s(d['title']);
    _subtitle.text = _s(d['subtitle']);
    _intro.text = _s(d['intro']);
    _coverTitle.text = _s(d['coverTitle']);
    if (_isInsurance) {
      _coverPoints.text = (d['points'] is List ? (d['points'] as List) : const []).map(_s).join('\n');
    }
    if (_isRules) {
      for (final s in HubService.asList(d['sections'])) {
        final icon = PageIcons.all.containsKey(_s(s['icon'])) ? _s(s['icon']) : 'info';
        final pts = (s['points'] is List ? (s['points'] as List) : const []).map(_s).join('\n');
        _sections.add(_SectionEd(icon, _s(s['title']), pts));
      }
    }
    if (_isOnboarding) {
      for (final s in HubService.asList(d['steps'])) {
        _steps.add(_StepEd(_s(s['emoji']), _s(s['title']), _s(s['text'])));
      }
    }
  }

  Map<String, dynamic> _collect() {
    final out = <String, dynamic>{
      'title': _title.text.trim(),
      'subtitle': _subtitle.text.trim(),
    };
    if (_isRules) {
      out['intro'] = _intro.text.trim();
      out['sections'] = [
        for (final s in _sections) {'icon': s.icon, 'title': s.title.text.trim(), 'points': _lines(s.points)},
      ];
    } else if (_isOnboarding) {
      out['steps'] = [
        for (final s in _steps) {'emoji': s.emoji.text.trim(), 'title': s.title.text.trim(), 'text': s.text.text.trim()},
      ];
    } else if (_isInsurance) {
      out['coverTitle'] = _coverTitle.text.trim();
      out['points'] = _lines(_coverPoints);
    }
    return out;
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final res = await PageContentService.save(widget.pageKey, _collect());
    if (!mounted) return;
    setState(() => _busy = false);
    if (res['success'] == true) {
      Hub.toast(context, _s(res['message']).isEmpty ? 'Saved' : _s(res['message']));
      Navigator.pop(context, true);
    } else {
      Hub.toast(context, _s(res['message']).isEmpty ? 'Could not save' : _s(res['message']), error: true);
    }
  }

  Future<void> _reset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset to default?'),
        content: const Text('The current text of this page will be replaced by the original text. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset', style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final res = await PageContentService.reset(widget.pageKey);
    if (!mounted) return;
    setState(() => _busy = false);
    if (res['success'] == true) {
      Hub.toast(context, _s(res['message']).isEmpty ? 'Reset' : _s(res['message']));
      Navigator.pop(context, true);
    } else {
      Hub.toast(context, _s(res['message']).isEmpty ? 'Could not reset' : _s(res['message']), error: true);
    }
  }

  // ── small UI helpers ──
  Widget _tf(TextEditingController c, String label, {int lines = 1, int? max, String? hint, TextInputType? type}) => TextField(
        controller: c,
        minLines: lines,
        maxLines: max ?? (lines > 1 ? lines + 4 : 1),
        keyboardType: lines > 1 ? TextInputType.multiline : type,
        textCapitalization: TextCapitalization.sentences,
        decoration: Hub.field(label, hint: hint),
      );

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(t, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Hub.grey, letterSpacing: 1)),
      );

  Widget _cardShell({required String heading, required List<Widget> tools, required List<Widget> children}) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: Hub.card(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(heading, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink))),
            ...tools,
          ]),
          const SizedBox(height: 8),
          ...children,
        ]),
      );

  Widget _tool(IconData i, VoidCallback? onTap, {Color color = Hub.grey}) => IconButton(
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
        icon: Icon(i, size: 20, color: onTap == null ? AppColors.line : color),
        onPressed: onTap,
      );

  void _move<T>(List<T> list, int i, int d) {
    final j = i + d;
    if (j < 0 || j >= list.length) return;
    setState(() {
      final x = list.removeAt(i);
      list.insert(j, x);
    });
  }

  Widget _addButton(String label, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: OutlinedButton.icon(
          onPressed: onTap,
          icon: const Icon(Icons.add_rounded, color: AppColors.ink),
          label: Text(label, style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800)),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(46),
            side: const BorderSide(color: AppColors.line),
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
          ),
        ),
      );

  Widget _iconPicker(_SectionEd s) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: AppPal.card, borderRadius: const BorderRadius.all(Radius.circular(16)), border: Border.all(color: AppColors.line)),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: s.icon,
            isExpanded: true,
            items: [
              for (final e in PageIcons.all.entries)
                DropdownMenuItem(
                  value: e.key,
                  child: Row(children: [
                    Icon(e.value, size: 20, color: AppColors.ink),
                    const SizedBox(width: 10),
                    Text(e.key.replaceAll('_', ' ')),
                  ]),
                ),
            ],
            onChanged: (v) => setState(() => s.icon = v ?? s.icon),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final names = {'rules': 'Rules & Regulations', 'scoring': 'Kite Scoring Rules', 'onboarding': 'Getting Started', 'insurance': 'Product Insurance'};
    return HubScaffold(
      title: 'Edit page',
      subtitle: names[widget.pageKey],
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        children: [
          _label('PAGE HEADER'),
          _tf(_title, 'Page title *'),
          const SizedBox(height: 10),
          _tf(_subtitle, 'Subtitle (small line under the title)'),

          if (_isRules) ...[
            _label('INTRO'),
            _tf(_intro, 'Intro text', lines: 3),
            _label('SECTIONS  (one point per line)'),
            for (var i = 0; i < _sections.length; i++)
              _cardShell(
                heading: 'Section ${i + 1}',
                tools: [
                  _tool(Icons.arrow_upward_rounded, i == 0 ? null : () => _move(_sections, i, -1)),
                  _tool(Icons.arrow_downward_rounded, i == _sections.length - 1 ? null : () => _move(_sections, i, 1)),
                  _tool(Icons.delete_outline_rounded, () => setState(() => _trashS.add(_sections.removeAt(i))), color: Color(0xFFF7F2FF)),
                ],
                children: [
                  _iconPicker(_sections[i]),
                  const SizedBox(height: 10),
                  _tf(_sections[i].title, 'Section title *'),
                  const SizedBox(height: 10),
                  _tf(_sections[i].points, 'Points *', lines: 4, max: 14, hint: 'One point per line'),
                ],
              ),
            _addButton('Add section', () => setState(() => _sections.add(_SectionEd('info', '', '')))),
          ],

          if (_isOnboarding) ...[
            _label('STEPS  (swipe screens)'),
            for (var i = 0; i < _steps.length; i++)
              _cardShell(
                heading: 'Step ${i + 1}',
                tools: [
                  _tool(Icons.arrow_upward_rounded, i == 0 ? null : () => _move(_steps, i, -1)),
                  _tool(Icons.arrow_downward_rounded, i == _steps.length - 1 ? null : () => _move(_steps, i, 1)),
                  _tool(Icons.delete_outline_rounded, () => setState(() => _trashT.add(_steps.removeAt(i))), color: Color(0xFFF7F2FF)),
                ],
                children: [
                  _tf(_steps[i].emoji, 'Emoji', hint: '🪁'),
                  const SizedBox(height: 10),
                  _tf(_steps[i].title, 'Title *'),
                  const SizedBox(height: 10),
                  _tf(_steps[i].text, 'Description', lines: 3),
                ],
              ),
            _addButton('Add step', () => setState(() => _steps.add(_StepEd('🪁', '', '')))),
          ],

          if (_isInsurance) ...[
            _label('COVERAGE BOX'),
            _tf(_coverTitle, 'Box heading', hint: 'What is covered'),
            const SizedBox(height: 10),
            _tf(_coverPoints, 'Points *', lines: 5, max: 14, hint: 'One point per line'),
          ],

          const SizedBox(height: 22),
          HubButton('Save changes', _save, busy: _busy, icon: Icons.check_rounded),
          const SizedBox(height: 6),
          Center(
            child: TextButton.icon(
              onPressed: _busy ? null : _reset,
              icon: const Icon(Icons.restart_alt_rounded, size: 19, color: Hub.grey),
              label: const Text('Reset to default text', style: TextStyle(color: Hub.grey, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}
