import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Colours live only in lib/core/theme. Widgets must use the theme.
void main() {
  test('no hardcoded colours outside lib/core/theme', () {
    final bad = <String>[];
    final pattern = RegExp(
      r'(?<![A-Za-z])Color\(\s*0x|Color\.from(ARGB|RGBO)|(?<![A-Za-z])Colors\.(?!transparent)\w+',
    );
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (f.path.replaceAll('\\', '/').contains('lib/core/theme/')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (pattern.hasMatch(lines[i])) bad.add('${f.path}:${i + 1}');
      }
    }
    expect(bad, isEmpty, reason: 'Use theme tokens instead:\n${bad.join('\n')}');
  });
}
