import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'jiyue_theme.dart';

class ThemeProvider extends ChangeNotifier {
  static const _prefKey = 'jiyue_theme_id';
  static const _accentKey = 'opal_accent_idx';
  JiyueThemeColors _base = JiyueThemeColors.ink;
  int? _accentIdx;

  ThemeProvider() {
    _loadTheme();
  }

  int? get accentIdx => _accentIdx;
  JiyueThemeColors get colors => _accentIdx != null &&
          _accentIdx! >= 0 &&
          _accentIdx! < JiyueThemeColors.presetAccents.length
      ? _base.copyWithAccent(JiyueThemeColors.presetAccents[_accentIdx!].$2)
      : _base;
  JiyueThemeId get themeId => _base.id;

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final savedId = prefs.getString(_prefKey);
    if (savedId != null) {
      for (final t in JiyueThemeColors.allThemes) {
        if (t.id.name == savedId) {
          _base = t;
          break;
        }
      }
    }
    final savedAccent = prefs.getInt(_accentKey);
    if (savedAccent != null &&
        savedAccent >= 0 &&
        savedAccent < JiyueThemeColors.presetAccents.length) {
      _accentIdx = savedAccent;
    }
    notifyListeners();
  }

  Future<void> setTheme(JiyueThemeId id) async {
    _base = JiyueThemeColors.fromId(id);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, id.name);
  }

  Future<void> setAccentIndex(int? idx) async {
    _accentIdx = idx;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (idx == null) {
      await prefs.remove(_accentKey);
    } else {
      await prefs.setInt(_accentKey, idx);
    }
  }
}
