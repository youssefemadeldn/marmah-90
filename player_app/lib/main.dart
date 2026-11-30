import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import 'core/constants/app_constants.dart';
import 'core/di/injection_container.dart';
import 'core/l10n/app_delegates.dart';
import 'core/l10n/locale_cubit.dart';
import 'core/monitoring/analytics_consent_cubit.dart';
import 'core/monitoring/analytics_consent_gate.dart';
import 'core/monitoring/monitoring_service.dart';
import 'core/push/push_service.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EasyLocalization.ensureInitialized();
  tzdata.initializeTimeZones();
  await initializeDateFormatting('en');
  await initializeDateFormatting('ar');
  await configureDependencies();
  final monitoring = getIt<MonitoringService>();
  AppAnalytics.register(monitoring);
  AppCrash.register(monitoring);
  await monitoring.init();
  await getIt<AnalyticsConsentCubit>().load();
  await getIt<LocaleCubit>().load();
  await getIt<PushService>().init();
  runApp(EasyLocalization(
    supportedLocales: const [Locale('en'), Locale('ar')],
    path: 'assets/translations',
    fallbackLocale: const Locale('en'),
    startLocale: getIt<LocaleCubit>().state,
    saveLocale: false,
    child: const MyApp(),
  ));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: getIt<LocaleCubit>(),
      child: BlocConsumer<LocaleCubit, Locale>(
        listener: (context, locale) => context.setLocale(locale),
        builder: (context, locale) => ScreenUtilInit(
          designSize: const Size(kDesignWidth, kDesignHeight),
          builder: (context, child) => MaterialApp.router(
            routerConfig: getIt<GoRouter>(),
            builder: (context, child) => AnalyticsConsentGate(child: child),
            debugShowCheckedModeBanner: false,
            theme: AppTheme.darkTheme,
            themeMode: ThemeMode.dark,
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: appDelegates(context),
          ),
        ),
      ),
    );
  }
}
