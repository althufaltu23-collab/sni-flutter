import 'package:flutter/material.dart';

/// One place that holds the chosen language, so the whole app can switch.
class AppLang {
  static final ValueNotifier<Locale> notifier =
      ValueNotifier(const Locale('en'));
  static Locale get current => notifier.value;

  static void set(String code) {
    notifier.value = Locale(code);
  }

  static String get code => notifier.value.languageCode;
}
