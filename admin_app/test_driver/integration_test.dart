// Host side of the admin screenshot run: receives every PNG the test captures
// and writes it straight to disk. tool/capture-screenshots.sh sets SHOT_DIR
// and SHOT_PREFIX (the language) for each pass.
import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  final dir = Directory(Platform.environment['SHOT_DIR'] ?? 'build/screenshots');
  final prefix = Platform.environment['SHOT_PREFIX'] ?? '';
  if (!dir.existsSync()) dir.createSync(recursive: true);

  await integrationDriver(
    onScreenshot: (String name, List<int> bytes, [Map<String, Object?>? args]) async {
      final file = File('${dir.path}/$prefix$name.png');
      file.writeAsBytesSync(bytes, flush: true);
      stdout.writeln('wrote ${file.path} (${bytes.length} bytes)');
      return true;
    },
  );
}
