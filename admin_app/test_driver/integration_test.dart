// Entry point for `flutter drive` runs of integration_test/: it writes the test
// result and every screenshot the test takes back to this machine, so CI can
// upload them as artifacts. Screenshots land in SCREENSHOT_DIR (build/screenshots
// when it is not set), one file per step: <goal id>-<step>-<slug>.png.

// ignore_for_file: avoid_print

import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  final directory = Directory(
    Platform.environment['SCREENSHOT_DIR'] ?? 'build/screenshots',
  );
  await directory.create(recursive: true);

  await integrationDriver(
    onScreenshot: (String name, List<int> bytes, [Map<String, Object?>? args]) async {
      final file = File('${directory.path}/$name.png');
      await file.writeAsBytes(bytes, flush: true);
      print('screenshot ${file.path} (${bytes.length} bytes)');
      return true;
    },
    // A failed walk is exactly the run whose evidence matters, so keep the
    // result and the screenshots when a step fails.
    writeResponseOnFailure: true,
  );
}
