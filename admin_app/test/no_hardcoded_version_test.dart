import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// The app version lives in pubspec.yaml. Code reads it, never repeats it.
void main() {
  test('no hardcoded app version in lib', () {
    final bad = <String>[];
    // A quoted version-like literal, e.g. '0.1.7' or "1.0.1".
    final pattern = RegExp(r'''['"][0-9]+\.[0-9]+\.[0-9]+''');
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (pattern.hasMatch(lines[i])) bad.add('${f.path}:${i + 1}');
      }
    }
    expect(
      bad,
      isEmpty,
      reason: 'Read the version with loadAppVersion() instead:\n${bad.join('\n')}',
    );
  });
}
