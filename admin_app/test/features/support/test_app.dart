// ignore_for_file: depend_on_referenced_packages
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;

/// The setup every widget test here needs: translations, the design size the
/// app is laid out for, and the timezone data the pitch clock uses.
Future<void> setUpApp() async {
  SharedPreferences.setMockInitialValues({});
  await EasyLocalization.ensureInitialized();
  tzdata.initializeTimeZones();
}

/// EasyLocalization reads its JSON off the asset bundle on the real event loop,
/// which pumpAndSettle alone does not wait for.
Future<void> settleTranslations(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await tester.pumpAndSettle();
}

Widget testApp(Widget child, {String locale = 'en'}) => EasyLocalization(
      supportedLocales: const [Locale('en'), Locale('ar')],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'),
      startLocale: Locale(locale),
      saveLocale: false,
      child: Builder(
        builder: (context) => ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: [...context.localizationDelegates, ...GlobalMaterialLocalizations.delegates],
            home: child,
          ),
        ),
      ),
    );
