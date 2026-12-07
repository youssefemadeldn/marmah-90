// Proves the integration_test harness itself runs on a device: no app code, no
// network, no accounts. It takes one screenshot too, so a green run means the
// emulator, the app install and the screenshot capture all work. Goal walks are
// added as their own files under integration_test/goals/.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the integration_test harness runs on this device', (tester) async {
    // Android captures screenshots from an image surface, not the live one, so
    // the surface is converted before the first frame is taken.
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
    }

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: Text('harness ready')))));
    await tester.pumpAndSettle();
    expect(find.text('harness ready'), findsOneWidget);

    await binding.takeScreenshot('harness-smoke-01-ready');
  });
}
