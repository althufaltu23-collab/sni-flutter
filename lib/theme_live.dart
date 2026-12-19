import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The institute's colour, chosen in the admin app and remembered on the phone.
/// Everything that reads LiveTheme.primary changes the moment it is switched.
class LiveTheme {
  static const _key = 'sni_theme';
  static final ValueNotifier<Color> primary =
      ValueNotifier(const Color(0xFF1B3A5C));

  static const choices = <String, Color>{
    'Navy': Color(0xFF1B3A5C),
    'Forest': Color(0xFF1F4D3A),
    'Wine': Color(0xFF5C1B2E),
    'Slate': Color(0xFF37414F),
    'Indigo': Color(0xFF3B3486),
  };

  static String nameOf(Color c) {
    for (final e in choices.entries) {
      if (e.value.value == c.value) return e.key;
    }
    return 'Navy';
  }

  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final n = p.getString(_key);
      if (n != null && choices.containsKey(n)) primary.value = choices[n]!;
    } catch (_) {}
  }

  static Future<void> set(String name) async {
    if (!choices.containsKey(name)) return;
    primary.value = choices[name]!;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, name);
    } catch (_) {}
  }
}
