import 'package:admin_app/core/keys.dart';
import 'package:admin_app/features/settings/domain/entities/pitch_settings.dart';
import 'package:admin_app/features/settings/presentation/pages/settings_screen/settings_form.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/test_app.dart';

const _settings = PitchSettings(
  name: 'Marmah 90',
  nameAr: 'Marmah 90',
  openTime: '13:00:00',
  closeTime: '02:00:00',
  slotMinutes: 90,
  defaultPrice: 200.50,
  holdMinutes: 10,
  contactPhone: '+201000000000',
  reminderMinutesBefore: 60,
  playerCancelMinutes: 180,
  bookingWindowDays: 14,
  maxActiveHolds: 1,
  maxUpcoming: 3,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setUpApp);

  testWidgets('the default price loads 200.50 and saves back 200.50', (tester) async {
    tester.view.physicalSize = const Size(1200, 4200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    PitchSettings? saved;
    await tester.pumpWidget(testApp(Scaffold(body: SettingsForm(settings: _settings, onSave: (s) => saved = s))));
    await settleTranslations(tester);

    expect(tester.widget<TextFormField>(find.byKey(SettingsKeys.defaultPriceField)).controller!.text, '200.50');

    await tester.tap(find.byKey(SettingsKeys.saveButton));
    await tester.pumpAndSettle();
    expect(saved, isNotNull);
    expect(saved!.defaultPrice, 200.50);
  });
}
