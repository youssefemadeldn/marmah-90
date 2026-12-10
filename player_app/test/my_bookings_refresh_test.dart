// The My bookings tab has to reload when the player comes back to it.
//
// The shell is a StatefulShellRoute.indexedStack, so the tab stays built while
// another tab is showing. It used to load its list once, when it was first built,
// and never again: a player confirmed a booking, was sent to My bookings, and read
// "no bookings yet" (G-PLAYER-07, run 48065302616). This holds the tab to reloading
// when it is shown again, which also covers a cancel and a resumed hold, since
// those change the same list from somewhere else in the app.
//
// The shell itself is not pumped here: it publishes the branch it is showing
// through ShellVisibility, and that is the whole of its part. What this file holds
// is the tab's half, which is where the bug was.
// ignore_for_file: depend_on_referenced_packages
import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import 'package:player_app/core/di/injection_container.dart';
import 'package:player_app/core/keys.dart';
import 'package:player_app/core/l10n/app_delegates.dart';
import 'package:player_app/core/network/api_envelope.dart';
import 'package:player_app/core/network/failure.dart';
import 'package:player_app/core/widgets/shell_visibility.dart';
import 'package:player_app/features/bookings/domain/entities/booking.dart';
import 'package:player_app/features/bookings/domain/repositories/bookings_repository.dart';
import 'package:player_app/features/bookings/presentation/pages/my_bookings_screen.dart';

class _FakeBookings implements BookingsRepository {
  int upcomingCalls = 0;
  List<Booking> upcoming = const [];

  @override
  Future<Either<Failure, PagedData<Booking>>> mine(BookingScope scope, int page) async {
    if (scope == BookingScope.past) {
      return const Right(PagedData(items: [], page: 1, pageSize: 20, total: 0));
    }
    upcomingCalls += 1;
    final items = List<Booking>.of(upcoming);
    return Right(PagedData(items: items, page: 1, pageSize: 20, total: items.length));
  }

  @override
  Future<Either<Failure, String?>> contactPhone() async => const Right(null);

  @override
  Future<Either<Failure, Booking>> details(String id) => throw UnimplementedError();

  @override
  Future<Either<Failure, Booking>> confirm(String id) => throw UnimplementedError();

  @override
  Future<Either<Failure, Unit>> cancel(String id) => throw UnimplementedError();
}

final _booking = Booking(
  id: 'b1',
  startsAt: DateTime.now().add(const Duration(hours: 5)),
  endsAt: DateTime.now().add(const Duration(hours: 6)),
  status: BookingStatus.confirmed,
  price: 200,
);

/// The screen inside the shell's statement of which tab is showing, so the test
/// can move the player between tabs the way the shell does.
Widget _app(int showing) => EasyLocalization(
      supportedLocales: const [Locale('en'), Locale('ar')],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'),
      startLocale: const Locale('en'),
      saveLocale: false,
      child: Builder(
        builder: (context) => ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            locale: const Locale('en'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: withMaterialDelegates(context.localizationDelegates),
            home: ShellVisibility(index: showing, child: const MyBookingsScreen()),
          ),
        ),
      ),
    );

/// Easy Localization loads the translation files with real async work, which the
/// test clock does not advance, so the tree stays empty until it is allowed to run.
Future<void> _show(WidgetTester tester, Widget app) async {
  await tester.pumpWidget(app);
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    await rootBundle.loadString('assets/translations/en.json');
    tzdata.initializeTimeZones();
    await initializeDateFormatting('en');
    await initializeDateFormatting('ar');
  });

  tearDown(() async => getIt.reset());

  testWidgets('the Upcoming list reloads when the tab is shown again', (tester) async {
    final repo = _FakeBookings();
    getIt.registerSingleton<BookingsRepository>(repo);

    await _show(tester, _app(myBookingsBranch));
    expect(repo.upcomingCalls, 1, reason: 'the tab loads once when it is first built');
    expect(find.byKey(MyBookingsKeys.card('b1')), findsNothing);

    // The player goes to another tab, and a booking is confirmed while this one is
    // hidden, which is what confirming does before it sends the player here.
    await _show(tester, _app(homeBranch));
    repo.upcoming = [_booking];

    await _show(tester, _app(myBookingsBranch));

    expect(repo.upcomingCalls, 2, reason: 'coming back to the tab must reload the list');
    expect(
      find.byKey(MyBookingsKeys.card('b1')),
      findsOneWidget,
      reason: 'the booking confirmed while the tab was hidden is in the list',
    );
  });

  testWidgets('the first show does not fetch twice', (tester) async {
    final repo = _FakeBookings();
    getIt.registerSingleton<BookingsRepository>(repo);

    await _show(tester, _app(myBookingsBranch));

    expect(
      repo.upcomingCalls,
      1,
      reason: 'the cubit already loads when it is created; showing the tab must not load it again',
    );
  });
}
