import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'l10n/strings_core.dart';
import 'l10n/strings_device.dart';
import 'l10n/strings_jobs.dart';
import 'l10n/strings_pages.dart';
import 'l10n/strings_backup.dart';
import 'l10n/strings_services.dart';
import 'services/platform.dart';

/// UI languages. Turkish is the source language: every translation key is
/// the Turkish text itself.
enum Lang {
  tr('Türkçe', 'tr'),
  en('English', 'en'),
  ku('Kurdî (Kurmancî)', 'ku');

  const Lang(this.label, this.code);
  final String label;
  final String code;

  static Lang? fromCode(String? c) {
    for (final l in values) {
      if (l.code == c) return l;
    }
    return null;
  }
}

/// All translation tables, Turkish key → (English, Kurdish).
final Map<String, (String, String)> translations = {
  ...coreStrings,
  ...deviceStrings,
  ...pageStrings,
  ...backupStrings,
  ...serviceStrings,
  ...jobStrings,
};

/// Current UI language; persisted in settings.json as `lang`.
class L10n extends ChangeNotifier {
  L10n._();
  static final L10n instance = L10n._();

  Lang lang = Lang.tr;

  Future<void> init({String? override}) async {
    final saved = Lang.fromCode(override) ?? Lang.fromCode((await Settings.load()).getString('lang'));
    lang = saved ?? systemDefault();
    notifyListeners();
  }

  static Lang systemDefault() {
    for (final l in ui.PlatformDispatcher.instance.locales) {
      switch (l.languageCode) {
        case 'tr':
          return Lang.tr;
        case 'ku' || 'kmr' || 'ckb':
          return Lang.ku;
        case 'en':
          return Lang.en;
      }
    }
    return Lang.en;
  }

  Future<void> set(Lang l) async {
    if (l == lang) return;
    lang = l;
    notifyListeners();
    await (await Settings.load()).setString('lang', l.code);
  }
}

Lang get currentLang => L10n.instance.lang;

/// Translates the Turkish text [key] into the current language and fills
/// `{name}` placeholders from [args].
///
/// A placeholder may carry plural forms, `{n|app|apps}`: the first form is
/// used when `n == 1`, the second otherwise, and `{n}` elsewhere in the text
/// prints the number. Turkish keys never need plural forms.
String t(String key, [Map<String, Object?> args = const {}]) => translate(key, currentLang, args);

String translate(String key, Lang lang, [Map<String, Object?> args = const {}]) {
  var s = key;
  if (lang != Lang.tr) {
    final e = translations[key];
    if (e == null) {
      assert(() {
        debugPrint('l10n: missing translation for "$key"');
        return true;
      }());
    } else {
      s = lang == Lang.en ? e.$1 : e.$2;
    }
  }
  if (!s.contains('{')) return s;
  return s.replaceAllMapped(RegExp(r'\{(\w+)(?:\|([^|}]*)\|([^}]*))?\}'), (m) {
    final v = args[m.group(1)];
    if (m.group(2) != null) {
      return (v is num && v == 1) ? m.group(2)! : m.group(3)!;
    }
    return v == null ? m.group(0)! : (v is int ? fmtInt(v) : '$v');
  });
}

// ---------------------------------------------------------------------------
// Number and date formatting

/// Decimal separator: comma in Turkish and Kurdish, point in English.
String get decimalSep => currentLang == Lang.en ? '.' : ',';
String get _groupSep => currentLang == Lang.en ? ',' : '.';

/// 1234567 → "1.234.567" (tr, ku) / "1,234,567" (en).
String fmtInt(int v) {
  final neg = v < 0;
  final s = v.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(_groupSep);
    b.write(s[i]);
  }
  return neg ? '-$b' : '$b';
}

/// 3.14159, 1 → "3,1" / "3.1".
String fmtDecimal(double v, int digits) => v.toStringAsFixed(digits).replaceAll('.', decimalSep);

/// 82 → "%82" (tr) / "82%" (en, ku).
String fmtPercent(num v) => currentLang == Lang.tr ? '%$v' : '$v%';

const _months = {
  Lang.tr: ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'],
  Lang.en: ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
  Lang.ku: ['Rêb', 'Reş', 'Ada', 'Avr', 'Gul', 'Pûş', 'Tîr', 'Teb', 'Îlo', 'Cot', 'Mij', 'Ber'],
};

/// "15 Ara 2026 10:26" / "15 Dec 2026 10:26" / "15 Ber 2026 10:26".
String fmtDateTime(DateTime d) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.day} ${_months[currentLang]![d.month - 1]} ${d.year} ${two(d.hour)}:${two(d.minute)}';
}

/// "15 Ara 2026".
String fmtDate(DateTime d) => '${d.day} ${_months[currentLang]![d.month - 1]} ${d.year}';
