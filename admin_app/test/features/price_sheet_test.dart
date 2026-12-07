import 'package:admin_app/core/keys.dart';
import 'package:admin_app/features/schedule/presentation/pages/schedule_screen/price_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setUpApp);

  testWidgets('the price sheet loads a stored price as it is and saves it back unchanged', (tester) async {
    double? saved;
    var initial = 200.50;

    await tester.pumpWidget(testApp(Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () async => saved = await PriceSheet.show(context, initial),
            child: const Text('open'),
          ),
        ),
      ),
    )));
    await settleTranslations(tester);

    Future<void> openSheet() async {
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    String shownPrice() => tester.widget<TextField>(find.byKey(PriceSheetKeys.priceField)).controller!.text;

    // A stored 200.50 must not come back as 201.
    await openSheet();
    expect(shownPrice(), '200.50');
    await tester.tap(find.byKey(PriceSheetKeys.saveButton));
    await tester.pumpAndSettle();
    expect(saved, 200.50);

    // A whole amount stays bare.
    initial = 200;
    await openSheet();
    expect(shownPrice(), '200');
    await tester.tap(find.byKey(PriceSheetKeys.saveButton));
    await tester.pumpAndSettle();
    expect(saved, 200);
  });
}
