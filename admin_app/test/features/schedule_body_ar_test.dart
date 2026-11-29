// ignore_for_file: depend_on_referenced_packages
import 'package:shared_preferences/shared_preferences.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import 'package:admin_app/features/schedule/domain/entities/schedule_slot.dart';
import 'package:admin_app/features/schedule/presentation/pages/schedule_screen/schedule_body.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    tzdata.initializeTimeZones();
    await initializeDateFormatting('ar');
  });

  for (final code in ['ar', 'en']) {
    testWidgets('ScheduleBody renders slots in $code', (tester) async {
      final slots = [
        ScheduleSlot(
          id: '1',
          businessDate: DateTime(2026, 11, 29),
          startsAt: DateTime.utc(2026, 11, 29, 13),
          endsAt: DateTime.utc(2026, 11, 29, 14, 30),
          price: 200,
          isClosed: false,
          status: SlotStatus.available,
        ),
      ];
      await tester.pumpWidget(EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('ar')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        startLocale: Locale(code),
        saveLocale: false,
        child: Builder(
          builder: (context) => ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, _) => MaterialApp(
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: [...context.localizationDelegates, ...GlobalMaterialLocalizations.delegates],
              home: Scaffold(body: ScheduleBody(slots: slots, onRefresh: () async {}, onAction: (_, _) {})),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
