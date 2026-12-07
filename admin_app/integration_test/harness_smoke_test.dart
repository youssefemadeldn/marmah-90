// Proves the integration_test harness itself runs on a device: no app code, no
// network, no accounts. Goal walks are added as their own files next to this one.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the integration_test harness runs on this device', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: Text('harness ready')))));
    await tester.pumpAndSettle();
    expect(find.text('harness ready'), findsOneWidget);
  });
}
