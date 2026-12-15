import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:x_recover_android/l10n.dart';

/// Every `t('…')` / `t("…")` key used in lib/ must have an English and a
/// Kurdish translation with the same placeholders.
void main() {
  final keyPattern = RegExp(r"""\b(?:t|tl|translate)\(\s*(?:'((?:[^'\\]|\\.)*)'|"((?:[^"\\]|\\.)*)")""");

  Set<String> usedKeys() {
    final keys = <String>{};
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.contains('${Platform.pathSeparator}l10n')) continue;
      for (final m in keyPattern.allMatches(f.readAsStringSync())) {
        keys.add((m.group(1) ?? m.group(2)!).replaceAll(r"\'", "'").replaceAll(r'\"', '"').replaceAll(r'\n', '\n'));
      }
    }
    return keys;
  }

  Set<String> names(String s) => RegExp(r'\{(\w+)').allMatches(s).map((m) => m.group(1)!).toSet();

  test('all used keys are translated', () {
    final missing = usedKeys().where((k) => !translations.containsKey(k)).toList()..sort();
    expect(missing, isEmpty, reason: 'Missing translations:\n${missing.join('\n')}');
  });

  test('translations keep the placeholders and are not empty', () {
    final bad = <String>[];
    translations.forEach((k, v) {
      if (v.$1.trim().isEmpty || v.$2.trim().isEmpty) bad.add('empty: $k');
      final want = names(k);
      if (!setEquals(names(v.$1), want)) bad.add('en placeholders: $k');
      if (!setEquals(names(v.$2), want)) bad.add('ku placeholders: $k');
    });
    expect(bad, isEmpty, reason: bad.join('\n'));
  });

  test('plural forms and formatting', () {
    L10n.instance.lang = Lang.en;
    expect(translate('{n} öğe', Lang.tr, {'n': 3}), '3 öğe');
    expect(fmtInt(1234567), '1,234,567');
    expect(fmtPercent(82), '82%');
    L10n.instance.lang = Lang.tr;
    expect(fmtInt(1234567), '1.234.567');
    expect(fmtPercent(82), '%82');
    expect(fmtDecimal(31.5, 1), '31,5');
  });
}

bool setEquals(Set<String> a, Set<String> b) => a.length == b.length && a.containsAll(b);
