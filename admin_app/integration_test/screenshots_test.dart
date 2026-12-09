// Automated App Store screenshot capture for the Marmah 90 admin app.
//
// Do not run this directly: tool/capture-screenshots.sh drives it once per
// language and writes the PNGs to ~/Desktop/marmah-screenshots-admin/<locale>/.
//
// Values arrive as --dart-define:
//   SHOT_LOCALE    ar | en
//   SHOT_EMAIL     admin account email
//   SHOT_PASSWORD  admin account password
//
// Five screens, the ones a store listing needs: schedule, bookings, users,
// settings, account.

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/di/injection_container.dart';
import 'package:admin_app/core/l10n/locale_cubit.dart';
import 'package:admin_app/core/router/app_routes.dart';
import 'package:admin_app/core/widgets/app_loading_indicator.dart';
import 'package:admin_app/core/widgets/loading_button.dart';
import 'package:admin_app/features/auth/presentation/pages/account_screen.dart';
import 'package:admin_app/features/auth/presentation/pages/login_screen.dart';
import 'package:admin_app/features/bookings/presentation/pages/bookings_screen/bookings_screen.dart';
import 'package:admin_app/features/schedule/presentation/pages/schedule_screen/schedule_screen.dart';
import 'package:admin_app/features/settings/presentation/pages/settings_screen/settings_screen.dart';
import 'package:admin_app/features/users/presentation/pages/users_screen.dart';
import 'package:admin_app/main.dart' as app;

const String _locale = String.fromEnvironment('SHOT_LOCALE', defaultValue: 'ar');
const String _email = String.fromEnvironment('SHOT_EMAIL');
const String _password = String.fromEnvironment('SHOT_PASSWORD');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('capture admin $_locale screenshots', (tester) async {
    final problems = <String>[];
    final taken = <String>[];

    await app.main();
    await tester.pump();
    await getIt<LocaleCubit>().change(_locale);

    final router = getIt<GoRouter>();

    // Splash ends on login, or straight on the schedule when a session survived.
    await _untilAny(tester, [find.byType(LoginScreen), find.byType(ScheduleScreen)],
        timeout: const Duration(seconds: 90));

    if (find.byType(LoginScreen).evaluate().isNotEmpty) {
      await _step('log in', () async {
        final fields = find.byType(TextFormField);
        await tester.enterText(fields.at(0), _email);
        await tester.enterText(fields.at(1), _password);
        await _settle(tester, const Duration(milliseconds: 400));
        await _tap(tester, find.byType(LoadingButton).first);
        if (!await _signInFinished(tester)) {
          throw 'the app did not reach the schedule screen. Check the admin account and that the backend is reachable.';
        }
      }, problems);
    }

    await _step('01 schedule', () async {
      await _open(tester, router, AppRoutes.schedule, ScheduleScreen, '01-schedule', taken);
    }, problems);

    await _step('02 bookings', () async {
      await _open(tester, router, AppRoutes.bookings, BookingsScreen, '02-bookings', taken);
    }, problems);

    await _step('03 users', () async {
      await _open(tester, router, AppRoutes.users, UsersScreen, '03-users', taken);
    }, problems);

    await _step('04 settings', () async {
      await _open(tester, router, AppRoutes.settings, SettingsScreen, '04-settings', taken);
    }, problems);

    await _step('05 account', () async {
      await _open(tester, router, AppRoutes.account, AccountScreen, '05-account', taken);
    }, problems);

    // ignore: avoid_print
    print('SHOT_SUMMARY $_locale: ${taken.length} screenshots -> ${taken.join(', ')}');
    if (problems.isNotEmpty) {
      fail('Screens that could not be captured ($_locale):\n${problems.join('\n')}');
    }
  });
}

// --- helpers ---------------------------------------------------------------

Future<void> _open(
  WidgetTester tester,
  GoRouter router,
  String route,
  Type screen,
  String name,
  List<String> taken,
) async {
  router.go(route);
  await _until(tester, find.byType(screen), timeout: const Duration(seconds: 40));
  // Let the screen's first load finish so the shot is not a spinner.
  await _untilGone(tester, find.byType(AppLoadingIndicator), timeout: const Duration(seconds: 30));
  await _settle(tester, const Duration(milliseconds: 1500));
  await _shot(tester, name, taken);
}

Future<void> _step(String label, Future<void> Function() body, List<String> problems) async {
  try {
    await body();
  } catch (e) {
    problems.add('$label: $e');
    // ignore: avoid_print
    print('SHOT_STEP_FAILED $label: $e');
  }
}

Future<void> _shot(WidgetTester tester, String name, List<String> taken) async {
  await _settle(tester, const Duration(milliseconds: 500));
  await tester.pump();
  await IntegrationTestWidgetsFlutterBinding.instance.takeScreenshot(name);
  taken.add(name);
  // ignore: avoid_print
  print('SHOT_SAVED $name');
}

Future<void> _settle(WidgetTester tester, [Duration span = const Duration(milliseconds: 600)]) async {
  final end = DateTime.now().add(span);
  while (DateTime.now().isBefore(end)) {
    await tester.pump();
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

Future<bool> _until(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 30),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump();
    if (finder.evaluate().isNotEmpty) return true;
    await Future<void>.delayed(const Duration(milliseconds: 120));
  }
  return finder.evaluate().isNotEmpty;
}

Future<bool> _untilGone(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 30),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump();
    if (finder.evaluate().isEmpty) return true;
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }
  return finder.evaluate().isEmpty;
}

Future<bool> _untilAny(WidgetTester tester, List<Finder> finders, {Duration timeout = const Duration(seconds: 30)}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump();
    for (final f in finders) {
      if (f.evaluate().isNotEmpty) return true;
    }
    await Future<void>.delayed(const Duration(milliseconds: 120));
  }
  return finders.any((f) => f.evaluate().isNotEmpty);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.pump();
  if (finder.evaluate().isEmpty) throw 'nothing to tap: $finder';
  await tester.tap(finder.first, warnIfMissed: false);
  await tester.pump();
  await Future<void>.delayed(const Duration(milliseconds: 250));
}

/// True when the schedule screen arrives, false when the app answers with an error.
Future<bool> _signInFinished(WidgetTester tester) async {
  final end = DateTime.now().add(const Duration(seconds: 45));
  while (DateTime.now().isBefore(end)) {
    await tester.pump();
    if (find.byType(ScheduleScreen).evaluate().isNotEmpty) return true;
    if (find.byType(SnackBar).evaluate().isNotEmpty) return false;
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }
  return find.byType(ScheduleScreen).evaluate().isNotEmpty;
}
