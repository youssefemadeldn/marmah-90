// Widget-key guard for the player app.
//
// Pumps each screen's widget tree and asserts the keys declared for that screen
// in lib/core/keys.dart exist on it. Deleting a key from a screen (or renaming
// it without updating the keys file) fails here, instead of surfacing as a
// prerequisite gap in a later user-goal walk.
//
// No network, no backend, no Firebase: every repository and service a screen
// reaches for in initState is a hand-written fake, registered in getIt per test.
// ignore_for_file: depend_on_referenced_packages
import 'package:easy_localization/easy_localization.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import 'package:player_app/core/di/injection_container.dart';
import 'package:player_app/core/helpers/dialog_helper.dart';
import 'package:player_app/core/keys.dart';
import 'package:player_app/core/l10n/app_delegates.dart';
import 'package:player_app/core/l10n/locale_cubit.dart';
import 'package:player_app/core/live/live_slots_service.dart';
import 'package:player_app/core/monitoring/analytics_consent_cubit.dart';
import 'package:player_app/core/monitoring/monitoring_service.dart';
import 'package:player_app/core/network/api_envelope.dart';
import 'package:player_app/core/network/api_manager.dart';
import 'package:player_app/core/network/failure.dart';
import 'package:player_app/core/push/push_service.dart';
import 'package:player_app/core/router/args/hold_args.dart';
import 'package:player_app/core/storage/secure_storage_helper.dart';
import 'package:player_app/core/widgets/main_shell.dart';
import 'package:player_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:player_app/features/auth/presentation/cubit/forgot_cubit/forgot_cubit.dart';
import 'package:player_app/features/auth/presentation/cubit/login_cubit/login_cubit.dart';
import 'package:player_app/features/auth/presentation/cubit/register_cubit/register_cubit.dart';
import 'package:player_app/features/auth/presentation/cubit/splash_cubit/splash_cubit.dart';
import 'package:player_app/features/auth/presentation/pages/forgot_password_screen.dart';
import 'package:player_app/features/auth/presentation/pages/login_screen.dart';
import 'package:player_app/features/auth/presentation/pages/register_screen.dart';
import 'package:player_app/features/auth/presentation/pages/splash_screen.dart';
import 'package:player_app/features/bookings/domain/entities/booking.dart';
import 'package:player_app/features/bookings/domain/repositories/bookings_repository.dart';
import 'package:player_app/features/bookings/presentation/cubit/booking_details/booking_details_cubit.dart';
import 'package:player_app/features/bookings/presentation/pages/booking_details_screen.dart';
import 'package:player_app/features/bookings/presentation/pages/hold_screen.dart';
import 'package:player_app/features/bookings/presentation/pages/my_bookings_screen.dart';
import 'package:player_app/features/notifications/data/notifications_repository.dart';
import 'package:player_app/features/notifications/domain/notification_models.dart';
import 'package:player_app/features/notifications/presentation/cubit/notifications_cubit.dart';
import 'package:player_app/features/notifications/presentation/pages/notifications_screen.dart';
import 'package:player_app/features/profile/domain/entities/profile.dart';
import 'package:player_app/features/profile/domain/repositories/profile_repository.dart';
import 'package:player_app/features/profile/presentation/cubit/profile_cubit/profile_cubit.dart';
import 'package:player_app/features/profile/presentation/pages/privacy_screen.dart';
import 'package:player_app/features/profile/presentation/pages/profile_screen.dart';
import 'package:player_app/features/slots/domain/entities/held_booking.dart';
import 'package:player_app/features/slots/domain/entities/pitch_calendar.dart';
import 'package:player_app/features/slots/domain/entities/slot.dart';
import 'package:player_app/features/slots/domain/repositories/slots_repository.dart';
import 'package:player_app/features/slots/presentation/cubit/hold_cubit/hold_cubit.dart';
import 'package:player_app/features/slots/presentation/cubit/slots_cubit/slots_cubit.dart';
import 'package:player_app/features/slots/presentation/pages/home_screen/home_screen.dart';
import 'package:player_app/features/slots/presentation/pages/home_screen/slot_details_sheet.dart';

final _now = DateTime.now();
final _today = DateTime(_now.year, _now.month, _now.day);
// Tomorrow, so a booking on it is still upcoming whatever time the guard runs.
final _start = DateTime(_now.year, _now.month, _now.day + 1, 15);
final _end = DateTime(_now.year, _now.month, _now.day + 1, 16, 30);

final _slot = Slot(id: 's1', startsAt: _start, endsAt: _end, price: 200, status: SlotStatus.available);

final _inboxItem = InboxItem(
  id: 'n1',
  type: 'Offer',
  title: 'Offer tonight',
  body: 'Half price after 10',
  createdAt: _now,
  isRead: false,
);

/// A live hold: resumable, so the home banner and My bookings both show Resume.
final _hold = Booking(
  id: 'b-hold',
  startsAt: _start,
  endsAt: _end,
  status: BookingStatus.held,
  price: 200,
  holdExpiresAt: _now.add(const Duration(minutes: 5)),
);

/// Confirmed, cancel window still open: Cancel with a countdown.
final _cancellable = Booking(
  id: 'b-cancel',
  startsAt: _start,
  endsAt: _end,
  status: BookingStatus.confirmed,
  price: 200,
  confirmedAt: _now,
  canCancelUntil: _now.add(const Duration(minutes: 5)),
);

/// Confirmed, cancel window closed: contact the admin instead.
final _late = Booking(
  id: 'b-late',
  startsAt: _start,
  endsAt: _end,
  status: BookingStatus.confirmed,
  price: 200,
  confirmedAt: _now.subtract(const Duration(hours: 2)),
  canCancelUntil: _now.subtract(const Duration(hours: 1)),
);

class _FakeStorage extends SecureStorageHelper {
  _FakeStorage() : super(const FlutterSecureStorage());

  @override
  Future<String?> getString(String key) async => '1';

  @override
  Future<void> saveString(String key, String value) async {}

  @override
  Future<String?> getToken() async => null;
}

class _FakePush extends PushService {
  _FakePush({this.state = PushPermission.unavailable}) : super(ApiManager(Dio()), _FakeStorage());

  /// The permission the diagnostics card sees, so the guard can show either of
  /// its two buttons.
  final PushPermission state;

  @override
  Stream<String> get slotsChanged => const Stream<String>.empty();

  @override
  Future<PushPermission> permission() async => state;

  @override
  Future<bool> wasPrompted() async => true;

  @override
  Future<void> markPrompted() async {}

  @override
  Future<void> subscribeToSlotDays(String clubId, List<DateTime> dates) async {}

  @override
  Future<void> syncIfGranted() async {}
}

class _FakeLive extends LiveSlotsService {
  _FakeLive() : super(_FakeStorage());

  @override
  Stream<String> get slotsChanged => const Stream<String>.empty();

  @override
  bool get isConnected => false;

  @override
  bool get isWatching => false;

  @override
  Future<void> ensureStarted() async {}

  @override
  Future<void> syncDay(String clubId, String date) async {}
}

class _FakeAuth implements AuthRepository {
  @override
  Future<Either<Failure, Unit>> login(String email, String password) async => Right(unit);

  @override
  Future<Either<Failure, Unit>> register({
    required String fullName,
    required String nickname,
    required String phone,
    required String email,
    required String password,
    required String language,
  }) async =>
      Right(unit);

  @override
  Future<Either<Failure, Unit>> forgotPassword(String email) async => Right(unit);

  @override
  Future<void> logout() async {}

  @override
  Future<bool> hasSession() async => true;
}

class _FakeSlots implements SlotsRepository {
  @override
  Future<Either<Failure, PitchCalendar>> getCalendar() async => Right(PitchCalendar(today: _today, windowDays: 3));

  @override
  Future<Either<Failure, List<DayAvailability>>> getDays(DateTime from, DateTime to, {String? clubId}) async =>
      Right([for (var i = 0; i < 3; i++) DayAvailability(DateTime(from.year, from.month, from.day + i), i == 0 ? 1 : 0)]);

  @override
  Future<Either<Failure, List<Slot>>> getSlots(DateTime date, {String? clubId}) async => Right([_slot]);

  @override
  Future<Either<Failure, HeldBooking>> hold(String slotId) async =>
      Right(HeldBooking(id: 'b-hold', holdExpiresAt: _now.add(const Duration(minutes: 5)), startsAt: _start, endsAt: _end, price: 200));
}

class _FakeBookings implements BookingsRepository {
  @override
  Future<Either<Failure, PagedData<Booking>>> mine(BookingScope scope, int page) async => Right(
        PagedData(
          items: scope == BookingScope.upcoming ? [_hold, _cancellable, _late] : const [],
          page: 1,
          pageSize: 10,
          total: 3,
        ),
      );

  @override
  Future<Either<Failure, Booking>> details(String id) async => Right(_late);

  @override
  Future<Either<Failure, Booking>> confirm(String id) async => Right(_cancellable);

  @override
  Future<Either<Failure, Unit>> cancel(String id) async => Right(unit);

  @override
  Future<Either<Failure, String?>> contactPhone() async => const Right<Failure, String?>('01000000000');
}

class _FakeProfile implements ProfileRepository {
  @override
  Future<Either<Failure, Profile>> get() async =>
      Right(const Profile(fullName: 'Emad', phone: '01000000000', email: 'player@example.test', nickname: 'emad', preferredLanguage: 'en'));

  @override
  Future<Either<Failure, Profile>> update({
    required String fullName,
    required String phone,
    String? nickname,
    required String language,
  }) async =>
      Right(Profile(fullName: fullName, phone: phone, email: 'player@example.test', nickname: nickname, preferredLanguage: language));

  @override
  Future<void> logout() async {}

  @override
  Future<Either<Failure, bool>> deleteAccount() async => const Right(true);
}

class _FakeNotifications extends NotificationsRepository {
  _FakeNotifications() : super(ApiManager(Dio()));

  @override
  Future<Either<Failure, int>> unreadCount() async => const Right<Failure, int>(1);

  @override
  Future<Either<Failure, PagedData<InboxItem>>> list(int page) async =>
      Right(PagedData(items: [_inboxItem], page: 1, pageSize: 10, total: 1));

  @override
  Future<Either<Failure, NotificationSettings>> settings() async =>
      const Right(NotificationSettings(announcements: true, offers: true, scheduleChanges: false));

  @override
  Future<Either<Failure, NotificationSettings>> saveSettings(NotificationSettings s) async => Right(s);

  @override
  Future<Either<Failure, Unit>> markRead(String id) async => Right(unit);

  @override
  Future<Either<Failure, Unit>> markAllRead() async => Right(unit);

  @override
  Future<Either<Failure, (int, int, int)>> sendTest() async => const Right((1, 1, 0));
}

/// 390 wide at 1x, the design size the app is laid out for. A taller viewport
/// builds list children that sit below the fold on a phone.
void _sizeUp(WidgetTester tester, {double height = 844}) {
  tester.view.physicalSize = Size(390, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _pump(WidgetTester tester, Widget child, {GlobalKey<NavigatorState>? navigatorKey}) async {
  await tester.pumpWidget(_localized(
    navigatorKey: navigatorKey,
    child: child,
  ));
  await tester.pump();
  // Loading the translations is real async work, so let it finish off the fake clock.
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

/// The app's own localization setup, so screens show real copy and not raw keys.
Widget _localized({GlobalKey<NavigatorState>? navigatorKey, required Widget child}) => EasyLocalization(
      supportedLocales: const [Locale('en'), Locale('ar')],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'),
      startLocale: const Locale('en'),
      saveLocale: false,
      child: Builder(
        builder: (context) => ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            navigatorKey: navigatorKey,
            locale: const Locale('en'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: withMaterialDelegates(context.localizationDelegates),
            home: child,
          ),
        ),
      ),
    );

/// Tears the tree down so the screens' periodic timers are cancelled.
Future<void> _tearDown(WidgetTester tester) => tester.pumpWidget(const SizedBox());

void _expectAll(List<Key> keys, String screen) {
  for (final key in keys) {
    expect(find.byKey(key), findsOneWidget, reason: '$screen is missing the key ${(key as ValueKey<String>).value}');
  }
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

  testWidgets('login screen', (tester) async {
    _sizeUp(tester);
    await _pump(tester, BlocProvider(create: (_) => LoginCubit(_FakeAuth()), child: const LoginScreen()));
    _expectAll(LoginKeys.all, 'login');
  });

  testWidgets('register screen', (tester) async {
    _sizeUp(tester);
    await _pump(tester, BlocProvider(create: (_) => RegisterCubit(_FakeAuth()), child: const RegisterScreen()));
    _expectAll(RegisterKeys.all, 'register');
  });

  testWidgets('home screen', (tester) async {
    _sizeUp(tester);
    getIt.registerSingleton<SecureStorageHelper>(_FakeStorage());
    getIt.registerSingleton<PushService>(_FakePush());
    getIt.registerSingleton<LiveSlotsService>(_FakeLive());
    getIt.registerSingleton<ProfileRepository>(_FakeProfile());
    getIt.registerSingleton<BookingsRepository>(_FakeBookings());
    final slots = _FakeSlots();

    await _pump(
      tester,
      MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => SlotsCubit(slots)),
          BlocProvider(create: (_) => HoldCubit(slots)),
        ],
        child: const HomeScreen(),
      ),
    );
    // The hold banner fetches the upcoming list on its own tick.
    await tester.pump(const Duration(milliseconds: 100));

    _expectAll(HomeKeys.all, 'home');
    expect(find.byKey(HomeKeys.dayTab(_today)), findsOneWidget, reason: 'home is missing the key for today\'s date card');
    expect(find.byKey(HomeKeys.slotCard('s1')), findsOneWidget, reason: 'home is missing the key for the slot card');

    await _tearDown(tester);
  });

  testWidgets('bottom navigation shell', (tester) async {
    _sizeUp(tester);
    final router = GoRouter(
      initialLocation: '/a',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => MainShell(shell: shell),
          branches: [
            for (final path in ['/a', '/b', '/c'])
              StatefulShellBranch(routes: [GoRoute(path: path, builder: (_, _) => const Scaffold(body: SizedBox()))]),
          ],
        ),
      ],
    );
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, _) => MaterialApp.router(routerConfig: router),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    _expectAll(ShellKeys.all, 'shell');
    await _tearDown(tester);
  });

  testWidgets('slot details sheet', (tester) async {
    _sizeUp(tester);
    await _pump(
      tester,
      Scaffold(
        body: BlocProvider(
          create: (_) => HoldCubit(_FakeSlots()),
          child: SlotDetailsSheet(slot: _slot, date: _today),
        ),
      ),
    );
    _expectAll(SlotSheetKeys.all, 'slotSheet');
  });

  testWidgets('hold screen', (tester) async {
    _sizeUp(tester);
    getIt.registerSingleton<BookingsRepository>(_FakeBookings());
    await _pump(
      tester,
      HoldScreen(
        args: HoldArgs(bookingId: 'b-hold', holdExpiresAt: _now.add(const Duration(minutes: 5)), startsAt: _start, endsAt: _end, price: 200),
      ),
    );
    _expectAll(HoldKeys.all, 'hold');
    await _tearDown(tester);
  });

  testWidgets('my bookings screen', (tester) async {
    _sizeUp(tester);
    getIt.registerSingleton<BookingsRepository>(_FakeBookings());
    await _pump(tester, const MyBookingsScreen());
    await tester.pump(const Duration(milliseconds: 100));

    _expectAll(MyBookingsKeys.all, 'myBookings');
    expect(find.byKey(MyBookingsKeys.card('b-hold')), findsOneWidget, reason: 'myBookings is missing the key for a booking card');
    // The cancel block is the same widget on both booking screens.
    _expectAll(BookingKeys.all, 'booking');
    await _tearDown(tester);
  });

  testWidgets('booking details screen', (tester) async {
    _sizeUp(tester);
    getIt.registerSingleton<BookingsRepository>(_FakeBookings());
    getIt.registerFactory<BookingDetailsCubit>(() => BookingDetailsCubit(_FakeBookings()));
    await _pump(tester, const BookingDetailsScreen(bookingId: 'b-late'));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(BookingKeys.callAdminButton), findsOneWidget, reason: 'booking details is missing the key for Call admin');
    await _tearDown(tester);
  });

  testWidgets('profile screen', (tester) async {
    // Tall enough for the whole list: the account deletion row sits at the bottom, and a
    // ListView only builds what fits, so a short surface would hide a missing key instead
    // of failing on it.
    _sizeUp(tester, height: 1600);
    final storage = _FakeStorage();
    getIt.registerSingleton<AnalyticsConsentCubit>(AnalyticsConsentCubit(MonitoringService(storage)));
    getIt.registerSingleton<LocaleCubit>(LocaleCubit(storage));
    getIt.registerSingleton<NotificationsRepository>(_FakeNotifications());

    await _pump(
      tester,
      BlocProvider(
        create: (_) => ProfileCubit(_FakeProfile()),
        child: BlocProvider.value(value: getIt<LocaleCubit>(), child: const ProfileScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    _expectAll(ProfileKeys.all, 'profile');
    // The player's own photo button lives on this screen.
    _expectAll(const [ProfileKeys.avatarButton], 'profile');
  });

  testWidgets('notifications screen', (tester) async {
    _sizeUp(tester, height: 1600);
    getIt.registerSingleton<PushService>(_FakePush(state: PushPermission.denied));
    getIt.registerSingleton<NotificationsRepository>(_FakeNotifications());

    await _pump(
      tester,
      BlocProvider(
        create: (_) => NotificationsCubit(getIt<NotificationsRepository>()),
        child: const NotificationsScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    _expectAll(NotificationsKeys.all, 'notifications');
    expect(find.byKey(NotificationsKeys.tile('n1')), findsOneWidget, reason: 'notifications is missing the key for a notification in the list');
    expect(
      find.byKey(NotificationsKeys.enablePushButton),
      findsOneWidget,
      reason: 'notifications is missing the key for the enable-push button while the permission is blocked',
    );

    await _tearDown(tester);
  });

  testWidgets('notifications screen, push granted', (tester) async {
    _sizeUp(tester, height: 1600);
    getIt.registerSingleton<PushService>(_FakePush(state: PushPermission.granted));
    getIt.registerSingleton<NotificationsRepository>(_FakeNotifications());

    await _pump(
      tester,
      BlocProvider(
        create: (_) => NotificationsCubit(getIt<NotificationsRepository>()),
        child: const NotificationsScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.byKey(NotificationsKeys.sendTestButton),
      findsOneWidget,
      reason: 'notifications is missing the key for the send-test button while push is granted',
    );

    await _tearDown(tester);
  });

  testWidgets('forgot password screen', (tester) async {
    _sizeUp(tester);
    await _pump(
      tester,
      BlocProvider(create: (_) => ForgotCubit(_FakeAuth()), child: const ForgotPasswordScreen()),
    );
    _expectAll(ForgotPasswordKeys.all, 'forgotPassword');
  });

  testWidgets('privacy screen', (tester) async {
    _sizeUp(tester);
    await _pump(tester, const PrivacyScreen());
    _expectAll(PrivacyKeys.all, 'privacy');
  });

  testWidgets('splash screen', (tester) async {
    _sizeUp(tester);
    await _pump(
      tester,
      BlocProvider(create: (_) => SplashCubit(_FakeAuth()), child: const SplashScreen()),
    );
    _expectAll(SplashKeys.all, 'splash');
    // The intro is still animating, so it has not navigated away yet.
    await _tearDown(tester);
  });

  testWidgets('shared dialogs', (tester) async {
    _sizeUp(tester);
    final navigatorKey = GlobalKey<NavigatorState>();
    final helper = DialogHelper(navigatorKey);
    Future<bool>? confirm;

    await tester.pumpWidget(_localized(
      navigatorKey: navigatorKey,
      child: Builder(
          builder: (context) => Column(
            children: [
              TextButton(
                onPressed: () => confirm = helper.showConfirmDialog(title: 't', message: 'm', confirmLabel: 'Yes', cancelLabel: 'No'),
                child: const Text('confirm'),
              ),
              TextButton(
                onPressed: () => helper.showAppDialog(title: 't', message: 'm', okLabel: 'OK'),
                child: const Text('notice'),
              ),
            ],
          ),
        ),
      ));

    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();

    await tester.tap(find.text('confirm'));
    await tester.pumpAndSettle();
    expect(find.byKey(DialogKeys.confirmButton), findsOneWidget, reason: 'the confirm dialog is missing its confirm key');
    expect(find.byKey(DialogKeys.cancelButton), findsOneWidget, reason: 'the confirm dialog is missing its cancel key');
    await tester.tap(find.byKey(DialogKeys.confirmButton));
    await tester.pumpAndSettle();
    expect(await confirm, isTrue);

    await tester.tap(find.text('notice'));
    await tester.pumpAndSettle();
    expect(find.byKey(DialogKeys.okButton), findsOneWidget, reason: 'the notice dialog is missing its OK key');
    await tester.tap(find.byKey(DialogKeys.okButton));
    await tester.pumpAndSettle();
  });
}
