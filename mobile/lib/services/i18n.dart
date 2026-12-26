import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bilingual (Spanish / English) localization service for Opal Mobile.
/// Supports 'auto' (follows system locale), 'es', and 'en'.
class OpalI18n extends ChangeNotifier {
  static const String _prefKey = 'opal_locale';
  static final OpalI18n instance = OpalI18n._();

  OpalI18n._();

  String _configured = 'auto';

  String get configured => _configured;

  bool get isSpanish {
    if (_configured == 'es') return true;
    if (_configured == 'en') return false;
    final code = PlatformDispatcher.instance.locale.languageCode.toLowerCase();
    return code.startsWith('es');
  }

  String get activeCode => isSpanish ? 'es' : 'en';

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey);
      if (saved == 'es' || saved == 'en' || saved == 'auto') {
        _configured = saved!;
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setLocale(String mode) async {
    if (mode != 'auto' && mode != 'es' && mode != 'en') return;
    _configured = mode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, mode);
    } catch (_) {}
  }
}

/// Returns Spanish text when the active locale is Spanish, otherwise English.
String tr(String es, String en) => OpalI18n.instance.isSpanish ? es : en;
