import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data/storefront.dart';

enum AppLanguage { ru, kk }

class AppState extends ChangeNotifier {
  AppState._();

  static AppState of(BuildContext context) => AppStateScope.of(context);

  static final AppState instance = AppState._();

  ThemeMode _themeMode = ThemeMode.dark;
  AppLanguage _language = AppLanguage.kk;

  ThemeMode get themeMode => _themeMode;
  AppLanguage get language => _language;

  bool get isDark => _themeMode == ThemeMode.dark;

  Storefront _kk = const Storefront();
  Storefront _ru = const Storefront();
  Storefront get store => _language == AppLanguage.kk ? _kk : _ru;

  void publishStore(Map<String, dynamic> data) {
    final kk = Storefront.fromJson(data, kk: true);
    final ru = Storefront.fromJson(data, kk: false);
    _scheduled = kk.studio.rows('links').isNotEmpty ? data : null;
    _kk = kk;
    _ru = ru;
    notifyListeners();
  }

  Map<String, dynamic>? _scheduled;
  void refreshStudio() {
    if (_scheduled != null) {
      publishStore(_scheduled!);
    } else {
      notifyListeners();
    }
  }

  void _applySystemUi() {
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      ),
    );
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final dark = prefs.getBool('dark_mode') ?? true;
    final lang = prefs.getString('language') ?? 'kk';
    _themeMode = dark ? ThemeMode.dark : ThemeMode.light;
    _language = lang == 'kk' ? AppLanguage.kk : AppLanguage.ru;
    _applySystemUi();
    notifyListeners();
  }

  Future<void> setDark(bool value) async {
    _themeMode = value ? ThemeMode.dark : ThemeMode.light;
    _applySystemUi();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dark_mode', value);
  }

  Future<void> toggleDark() => setDark(!isDark);

  Future<void> setLanguage(AppLanguage value) async {
    _language = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', value == AppLanguage.kk ? 'kk' : 'ru');
  }
}

class AppStateScope extends InheritedNotifier<AppState> {
  const AppStateScope({
    super.key,
    required super.notifier,
    required super.child,
  });

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppStateScope>();
    return scope?.notifier ?? AppState.instance;
  }
}
