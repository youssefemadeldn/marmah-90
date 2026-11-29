// ignore_for_file: depend_on_referenced_packages
import 'package:admin_app/core/helpers/format_helper.dart';
import 'package:admin_app/core/l10n/app_delegates.dart';
import 'package:admin_app/core/network/locale_holder.dart';
import 'package:admin_app/features/schedule/presentation/pages/schedule_screen/schedule_date_bar.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest.dart' as tzdata;

void main() {
  setUpAll(() async {
    tzdata.initializeTimeZones();
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  for (final code in ['ar', 'en']) {
    testWidgets('date cards render and select a day in $code', (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      LocaleHolder.code = code;
      final selected = FormatHelper.pitchNowDate().add(const Duration(days: 2));
      DateTime? tapped;
      await t.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, _) => MaterialApp(
          locale: Locale(code),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: withMaterialDelegates(const []),
          home: Scaffold(body: ScheduleDateBar(date: selected, onChanged: (d) => tapped = d)),
        ),
      ));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text(FormatHelper.dayNumber(selected)), findsWidgets);
      final next = selected.add(const Duration(days: 1));
      await t.tap(find.text(FormatHelper.dayNumber(next)).first);
      expect(tapped, isNotNull);
    });
  }
}
