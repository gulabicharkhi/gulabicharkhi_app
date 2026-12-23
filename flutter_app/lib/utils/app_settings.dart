import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App-wide Theme + Language settings (saved on the device).
class AppLanguage {
  final String code;
  final String name; // shown in the dropdown (native name)
  final bool rtl;
  const AppLanguage(this.code, this.name, {this.rtl = false});
}

class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final AppSettings instance = AppSettings._();

  static const languages = <AppLanguage>[
    AppLanguage('en', 'English'),
    AppLanguage('hi', 'हिन्दी (Hindi)'),
    AppLanguage('ur', 'اردو (Urdu)', rtl: true),
    AppLanguage('fa', 'دری (Dari)', rtl: true),
    AppLanguage('bn', 'বাংলা (Bengali)'),
    AppLanguage('ar', 'العربية (Arabic)', rtl: true),
    AppLanguage('id', 'Bahasa Indonesia'),
    AppLanguage('pt', 'Português (Brasil)'),
    AppLanguage('es', 'Español'),
    AppLanguage('zh', '简体中文 (Simplified Chinese)'),
  ];

  static const _kLang = 'app_language';
  static const _kDark = 'app_dark_mode';

  String _lang = 'en';
  bool _dark = false;

  String get lang => _lang;
  bool get isDark => _dark;
  ThemeMode get themeMode => ThemeMode.light;
  bool get isRtl => languages.firstWhere((l) => l.code == _lang, orElse: () => languages.first).rtl;
  Locale get locale => Locale(_lang);

  /// Rebuild EVERY page that is currently open (Home, Shop, Matches, Profile ...) so they
  /// all pick up the new theme / language immediately. Pages keep their state (nothing is recreated).
  void _rebuildAllPages() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final root = WidgetsBinding.instance.rootElement;
      if (root == null) return;
      void rebuild(Element e) {
        e.markNeedsBuild();
        e.visitChildren(rebuild);
      }
      root.visitChildren(rebuild);
    });
    SchedulerBinding.instance.scheduleFrame();
  }

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _lang = p.getString(_kLang) ?? 'en';
      _dark = p.getBool(_kDark) ?? false;
    } catch (_) {}
  }

  Future<void> setLanguage(String code) async {
    if (code == _lang) return;
    _lang = code;
    notifyListeners();
    _rebuildAllPages();
    try {
      (await SharedPreferences.getInstance()).setString(_kLang, code);
    } catch (_) {}
  }

  Future<void> setDark(bool value) async {
    if (value == _dark) return;
    _dark = value;
    notifyListeners();
    _rebuildAllPages();
    try {
      (await SharedPreferences.getInstance()).setBool(_kDark, value);
    } catch (_) {}
  }

  Future<void> toggleTheme() => setDark(!_dark);
}
