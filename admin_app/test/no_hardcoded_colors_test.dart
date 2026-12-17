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
        // A line may opt out with the marker, and only where the colour is not part of the UI: the
        // media seam stamps a few pixels into the picture it uploads, which is image data. The marker
        // is checked here rather than an exempt directory, so the exception stays visible at its site.
        if (lines[i].contains('// non-ui-colour')) continue;
        if (pattern.hasMatch(lines[i])) bad.add('${f.path}:${i + 1}');
      }
    }
    expect(bad, isEmpty, reason: 'Use theme tokens instead:\n${bad.join('\n')}');
  });
}
