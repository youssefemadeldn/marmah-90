import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// A root-navigator pop from a screen removes the whole screen (the shell page) and leaves a black screen.
// Close dialogs and sheets through their own route (see DialogHelper / closeOwnRoute), never like this.
void main() {
  test('no screen pops the root navigator directly', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      if (f.path.endsWith('core/helpers/dialog_helper.dart')) continue;
      final src = f.readAsStringSync();
      if (RegExp(r'rootNavigator:\s*true\)\s*\.\s*pop').hasMatch(src)) offenders.add(f.path);
    }
    expect(offenders, isEmpty);
  });
}
