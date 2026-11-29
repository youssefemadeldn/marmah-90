import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, dynamic> load(String l) => jsonDecode(File('assets/translations/$l.json').readAsStringSync()) as Map<String, dynamic>;

  test('en and ar have the same keys', () {
    expect(load('ar').keys.toSet(), load('en').keys.toSet());
  });

  test('en and ar use the same placeholders', () {
    final re = RegExp(r'\{(\w+)\}');
    final en = load('en'), ar = load('ar');
    for (final k in en.keys) {
      final a = re.allMatches(en[k] as String).map((m) => m[1]).toSet();
      final b = re.allMatches(ar[k] as String).map((m) => m[1]).toSet();
      expect(b, a, reason: k);
    }
  });
}
