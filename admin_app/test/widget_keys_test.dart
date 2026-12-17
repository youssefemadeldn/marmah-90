// Widget-key guard for the admin app.
//
// Pumps each screen's widget tree and asserts the keys declared for that screen
// in lib/core/keys.dart exist on it. Deleting a key from a screen (or renaming
// it without updating the keys file) fails here, instead of surfacing as a
// prerequisite gap in a later user-goal walk.
//
// No network, no backend, no Firebase: every repository and service a screen
// reaches for in initState is a hand-written fake, registered in getIt per test.
// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import 'package:admin_app/core/di/injection_container.dart';
import 'package:admin_app/core/helpers/dialog_helper.dart';
import 'package:admin_app/core/helpers/format_helper.dart';
import 'package:admin_app/core/keys.dart';
import 'package:admin_app/core/l10n/app_delegates.dart';
import 'package:admin_app/core/l10n/locale_cubit.dart';
import 'package:admin_app/core/live/live_slots_service.dart';
import 'package:admin_app/core/network/failure.dart';
import 'package:admin_app/core/router/args/add_booking_args.dart';
import 'package:admin_app/core/router/args/cancel_booking_args.dart';
import 'package:admin_app/core/router/args/slot_editor_args.dart';
import 'package:admin_app/core/storage/secure_storage_helper.dart';
import 'package:admin_app/features/announcements/domain/entities/announcement.dart';
import 'package:admin_app/features/announcements/domain/repositories/announcements_repository.dart';
import 'package:admin_app/features/announcements/presentation/cubit/announcements_list_cubit/announcements_list_cubit.dart';
import 'package:admin_app/features/announcements/presentation/cubit/compose_cubit/compose_cubit.dart';
import 'package:admin_app/features/announcements/presentation/pages/announcements_screen/announcements_screen.dart';
import 'package:admin_app/features/announcements/presentation/pages/compose_screen/compose_screen.dart';
import 'package:admin_app/features/auth/domain/entities/admin_user.dart';
import 'package:admin_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:admin_app/features/auth/presentation/cubit/login_cubit/login_cubit.dart';
import 'package:admin_app/features/auth/presentation/cubit/session_cubit/session_cubit.dart';
import 'package:admin_app/features/auth/presentation/pages/account_screen.dart';
import 'package:admin_app/features/auth/presentation/pages/login_screen.dart';
import 'package:admin_app/features/bookings/domain/entities/admin_booking.dart';
import 'package:admin_app/features/bookings/domain/repositories/bookings_repository.dart';
import 'package:admin_app/features/bookings/presentation/cubit/booking_action_cubit/booking_action_cubit.dart';
import 'package:admin_app/features/bookings/presentation/cubit/bookings_list_cubit/bookings_list_cubit.dart';
import 'package:admin_app/features/bookings/presentation/pages/add_booking_screen/add_booking_screen.dart';
import 'package:admin_app/features/bookings/presentation/pages/bookings_screen/bookings_screen.dart';
import 'package:admin_app/features/bookings/presentation/pages/cancel_booking_screen/cancel_booking_screen.dart';
import 'package:admin_app/features/schedule/domain/entities/schedule_slot.dart';
import 'package:admin_app/features/schedule/domain/entities/slot_batch_result.dart';
import 'package:admin_app/features/schedule/domain/repositories/schedule_repository.dart';
import 'package:admin_app/features/schedule/presentation/cubit/schedule_action_cubit/schedule_action_cubit.dart';
import 'package:admin_app/features/schedule/presentation/cubit/schedule_list_cubit/schedule_list_cubit.dart';
import 'package:admin_app/features/schedule/presentation/pages/generate_prices_screen/generate_prices_screen.dart';
import 'package:admin_app/features/schedule/presentation/pages/schedule_screen/price_sheet.dart';
import 'package:admin_app/features/schedule/presentation/pages/schedule_screen/schedule_screen.dart';
import 'package:admin_app/features/schedule/presentation/pages/slot_editor_screen/slot_editor_screen.dart';
import 'package:admin_app/features/settings/domain/entities/pitch_settings.dart';
import 'package:admin_app/features/settings/domain/repositories/settings_repository.dart';
import 'package:admin_app/features/settings/presentation/pages/settings_screen/settings_form.dart';
import 'package:admin_app/features/users/domain/entities/app_user.dart';
import 'package:admin_app/features/users/domain/repositories/users_repository.dart';
import 'package:admin_app/features/users/presentation/cubit/block_user_cubit/block_user_cubit.dart';
import 'package:admin_app/features/users/presentation/cubit/users_list_cubit/users_list_cubit.dart';
import 'package:admin_app/features/users/presentation/pages/users_screen.dart';

final _now = DateTime.now();

/// The app's English copy, so the guard can tap a framework control that cannot
/// carry a key (the SegmentedButton's segments) without hard-coding a string.
late Map<String, String> _en;
final _today = DateTime(_now.year, _now.month, _now.day);
final _start = DateTime(_now.year, _now.month, _now.day, 15);
final _end = DateTime(_now.year, _now.month, _now.day, 16, 30);

const _settings = PitchSettings(
  openTime: '15:00:00',
  closeTime: '02:00:00',
  slotMinutes: 90,
  defaultPrice: 200,
  holdMinutes: 10,
  contactPhone: '01000000000',
  reminderMinutesBefore: 60,
  playerCancelMinutes: 10,
  bookingWindowDays: 14,
  maxActiveHolds: 1,
  maxUpcoming: 3,
);

final _scheduleSlot = ScheduleSlot(
  id: 'slot-1',
  businessDate: _today,
  startsAt: _start,
  endsAt: _end,
  price: 200,
  isClosed: false,
  status: SlotStatus.available,
);

final _adminBooking = AdminBooking(
  id: 'bk-1',
  startsAt: _start,
  endsAt: _end,
  customerName: 'Ahmed',
  customerPhone: '01',
  status: 'Confirmed',
  price: 200,
);

const _user = AppUser(id: 'u1', fullName: 'Ahmed', phone: '0100', email: 'ahmed@example.test', isBlocked: false, bookingsCount: 2);

/// The same list with one member who has a picture, so the guard can hold both states of the card: the photo
/// where there is one and the initials where there is not, which is exactly what G-MEDIA-04 asks for.
const _userWithPhoto = AppUser(
  id: 'u2',
  fullName: 'Mona Ali',
  phone: '0101',
  email: 'mona@example.test',
  isBlocked: false,
  bookingsCount: 1,
  avatarUrl: 'https://pub-test.r2.dev/users/u2-avatar.webp',
);

final _scheduledAnnouncement = Announcement(
  id: 'a-sched',
  title: 'Closed tonight',
  body: 'The pitch is closed tonight.',
  titleAr: 'مغلق الليلة',
  bodyAr: 'الملعب مغلق الليلة.',
  type: 'Announcement',
  audience: 'AllPlayers',
  status: 'Scheduled',
  scheduledFor: _now.add(const Duration(hours: 2)),
  sentAt: null,
  recipientCount: 0,
  deliveredCount: 0,
  failedCount: 0,
);

final _sentAnnouncement = Announcement(
  id: 'a-sent',
  title: 'Offer tonight',
  body: 'Half price after 10.',
  titleAr: 'عرض الليلة',
  bodyAr: 'نصف السعر بعد العاشرة.',
  type: 'Offer',
  audience: 'AllPlayers',
  status: 'Sent',
  scheduledFor: _now.subtract(const Duration(days: 1)),
  sentAt: _now.subtract(const Duration(days: 1)),
  recipientCount: 10,
  deliveredCount: 9,
  failedCount: 1,
);

class _FakeStorage extends SecureStorageHelper {
  _FakeStorage() : super(const FlutterSecureStorage());

  @override
  Future<String?> getToken() async => null;

  @override
  Future<String?> getString(String key) async => null;

  @override
  Future<void> saveString(String key, String value) async {}
}

class _FakeLive extends LiveSlotsService {
  _FakeLive() : super(_FakeStorage());

  @override
  Stream<String> get slotsChanged => const Stream<String>.empty();

  @override
  bool get isConnected => false;

  @override
  Future<void> ensureStarted() async {}

  @override
  Future<void> watchDay(DateTime date) async {}

  @override
  Future<void> unwatchDay(DateTime date) async {}
}

/// Nothing in the guard signs in, so login itself is never reached.
class _FakeAuth implements AuthRepository {
  @override
  Future<Either<Failure, AdminUser>> login(String email, String password) => throw UnimplementedError();

  @override
  Future<void> logout() async {}

  @override
  Future<bool> hasSession() async => true;
}

class _FakeSchedule implements ScheduleRepository {
  @override
  Future<Either<Failure, List<ScheduleSlot>>> getSchedule(DateTime date) async => Right([_scheduleSlot]);

  @override
  Future<Either<Failure, ScheduleSlot>> createSlot({required DateTime startsAt, required DateTime endsAt, required double price}) =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, ScheduleSlot>> updateSlot(String id, {DateTime? startsAt, DateTime? endsAt, double? price, bool? isClosed}) =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, Unit>> deleteSlot(String id) => throw UnimplementedError();

  @override
  Future<Either<Failure, SlotBatchResult>> generate(DateTime from, DateTime to) => throw UnimplementedError();

  @override
  Future<Either<Failure, SlotBatchResult>> setPrices({
    required DateTime from,
    required DateTime to,
    required double price,
    List<int>? weekdays,
    String? fromTime,
    String? toTime,
  }) =>
      throw UnimplementedError();
}

class _FakeBookings implements BookingsRepository {
  @override
  Future<Either<Failure, BookingsPage>> list({DateTime? date, String? status, String? query, required int page}) async =>
      Right(BookingsPage([_adminBooking], hasMore: false));

  @override
  Future<Either<Failure, Unit>> create({required String slotId, required String customerName, required String customerPhone}) async => Right(unit);

  @override
  Future<Either<Failure, Unit>> cancel(String bookingId, {String? reason}) async => Right(unit);
}

class _FakeUsers implements UsersRepository {
  @override
  Future<Either<Failure, UsersPage>> list({String? query, required int page}) async => Right(UsersPage([_user, _userWithPhoto], hasMore: false));

  @override
  Future<Either<Failure, AppUser>> setBlocked(String id, bool isBlocked) async => Right(_user);
}

class _FakeSettings implements SettingsRepository {
  @override
  Future<Either<Failure, PitchSettings>> get() async => const Right(_settings);

  @override
  Future<Either<Failure, PitchSettings>> save(PitchSettings settings) async => Right(settings);
}

class _FakeAnnouncements implements AnnouncementsRepository {
  _FakeAnnouncements({this.items = const []});

  final List<Announcement> items;

  @override
  Future<Either<Failure, AnnouncementsPage>> list({required int page}) async => Right(AnnouncementsPage(items, hasMore: false));

  @override
  Future<Either<Failure, AudiencePreview>> preview(String audience) => throw UnimplementedError();

  @override
  Future<Either<Failure, Announcement>> create(AnnouncementDraft draft) => throw UnimplementedError();

  @override
  Future<Either<Failure, Announcement>> cancel(String id) async => Right(_scheduledAnnouncement);
}

/// 390 wide at 1x, tall enough that a whole screen (a long ListView form, a
/// list plus its filters) is built without scrolling: lazy list children below
/// the fold are not in the tree, so a short viewport would hide their keys.
/// A wider viewport is only used where the app's own layout cannot fit a phone
/// width (see the generate-prices test).
void _sizeUp(WidgetTester tester, {double width = 390, double height = 3000}) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _pump(WidgetTester tester, Widget child, {GlobalKey<NavigatorState>? navigatorKey}) async {
  await tester.pumpWidget(_localized(navigatorKey: navigatorKey, child: child));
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
    _en = (jsonDecode(await rootBundle.loadString('assets/translations/en.json')) as Map<String, dynamic>).cast<String, String>();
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

  testWidgets('schedule screen', (tester) async {
    _sizeUp(tester);
    getIt.registerSingleton<LiveSlotsService>(_FakeLive());
    final repo = _FakeSchedule();

    await _pump(
      tester,
      MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => ScheduleListCubit(repo)),
          BlocProvider(create: (_) => ScheduleActionCubit(repo)),
        ],
        child: const ScheduleScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    _expectAll(ScheduleKeys.all, 'schedule');
    expect(find.byKey(ScheduleKeys.dayTab(FormatHelper.pitchNowDate())), findsOneWidget, reason: 'schedule is missing the key for today\'s date card');
    expect(find.byKey(ScheduleKeys.slotMenu('slot-1')), findsOneWidget, reason: 'schedule is missing the key for the per-slot action menu');

    // The two menu items the slot flows walk through: Edit and Edit price.
    await tester.tap(find.byKey(ScheduleKeys.slotMenu('slot-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(ScheduleKeys.slotMenuItem('slot-1', 'edit')),
      findsOneWidget,
      reason: 'schedule is missing the key for the Edit item in a slot\'s menu',
    );
    expect(
      find.byKey(ScheduleKeys.slotMenuItem('slot-1', 'editPrice')),
      findsOneWidget,
      reason: 'schedule is missing the key for the Edit price item in a slot\'s menu',
    );
    await tester.tapAt(const Offset(5, 5));
    await tester.pump(const Duration(milliseconds: 300));

    await _tearDown(tester);
  });

  testWidgets('add booking screen', (tester) async {
    _sizeUp(tester);
    await _pump(
      tester,
      BlocProvider(
        create: (_) => BookingActionCubit(_FakeBookings()),
        child: AddBookingScreen(args: AddBookingArgs(slotId: 'slot-1', startsAt: _start, endsAt: _end, price: 200)),
      ),
    );
    _expectAll(AddBookingKeys.all, 'addBooking');
  });

  testWidgets('cancel booking screen', (tester) async {
    _sizeUp(tester);
    await _pump(
      tester,
      BlocProvider(
        create: (_) => BookingActionCubit(_FakeBookings()),
        child: CancelBookingScreen(
          args: CancelBookingArgs(
            bookingId: 'bk-1',
            customerName: 'Ahmed',
            customerPhone: '01',
            startsAt: _start,
            endsAt: _end,
            price: 200,
          ),
        ),
      ),
    );
    _expectAll(CancelBookingKeys.all, 'cancelBooking');
  });

  testWidgets('bookings screen', (tester) async {
    _sizeUp(tester);
    getIt.registerSingleton<LiveSlotsService>(_FakeLive());
    await _pump(
      tester,
      BlocProvider(create: (_) => BookingsListCubit(_FakeBookings()), child: const BookingsScreen()),
    );
    await tester.pump(const Duration(milliseconds: 100));

    _expectAll(BookingsKeys.all, 'bookings');
    for (final status in ['all', 'Confirmed', 'Held', 'Cancelled', 'Expired']) {
      expect(find.byKey(BookingsKeys.statusChip(status)), findsOneWidget, reason: 'bookings is missing the key for the $status status chip');
    }
    expect(find.byKey(BookingsKeys.cancelButton('bk-1')), findsOneWidget, reason: 'bookings is missing the key for a booking\'s cancel button');

    await _tearDown(tester);
  });

  testWidgets('users screen', (tester) async {
    _sizeUp(tester);
    final repo = _FakeUsers();
    await _pump(
      tester,
      MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => UsersListCubit(repo)),
          BlocProvider(create: (_) => BlockUserCubit(repo)),
        ],
        child: const UsersScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    _expectAll(UsersKeys.all, 'users');
    expect(find.byKey(UsersKeys.callButton('u1')), findsOneWidget, reason: 'users is missing the key for a user\'s call button');
    expect(find.byKey(UsersKeys.blockButton('u1')), findsOneWidget, reason: 'users is missing the key for a user\'s block button');
    // The card draws the member's picture, or their initials where there is none: one of the two, never both,
    // and the walk that proves G-MEDIA-04 says which one it found.
    expect(find.byKey(UsersKeys.avatarInitials('u1')), findsOneWidget, reason: 'a member with no picture does not draw initials');
    expect(find.byKey(UsersKeys.avatarPhoto('u1')), findsNothing, reason: 'a member with no picture draws a photo');
    expect(find.byKey(UsersKeys.avatarPhoto('u2')), findsOneWidget, reason: 'a member with a picture does not draw it');
    // The initials under u2 are NOT asserted absent here, and the reason is the host: a widget test has no
    // network, so Image.network fails and the card draws its initials fallback. That fallback is the behaviour
    // we want on a phone with no connection, and it is why "the photo is drawn and the initials are gone" is
    // asserted by the device walk (admin-G-MEDIA-04) instead of here. What this guard holds is that a member
    // without a picture draws initials and no photo widget, and a member with one draws the photo widget.
  });

  testWidgets('settings form', (tester) async {
    _sizeUp(tester);
    await _pump(tester, Scaffold(body: SettingsForm(settings: _settings, onSave: (_) {})));
    _expectAll(SettingsKeys.all, 'settings');
  });

  testWidgets('account screen', (tester) async {
    _sizeUp(tester);
    final storage = _FakeStorage();
    getIt.registerSingleton<SecureStorageHelper>(storage);
    getIt.registerSingleton<LocaleCubit>(LocaleCubit(storage));
    getIt.registerSingleton<SettingsRepository>(_FakeSettings());
    getIt.registerSingleton<BookingsRepository>(_FakeBookings());
    getIt.registerSingleton<UsersRepository>(_FakeUsers());

    await _pump(
      tester,
      BlocProvider(
        create: (_) => SessionCubit(_FakeAuth()),
        child: BlocProvider.value(value: getIt<LocaleCubit>(), child: const AccountScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    _expectAll(AccountKeys.all, 'account');
    // The club's pictures live on this screen: the upload button, and the two pick sources, which
    // appear in the sheet it opens. A key declared without its widget fails here.
    _expectAll(const [ClubMediaKeys.logoUploadButton], 'account');
    // The staff account's own photo: the button that changes it.
    _expectAll(const [AccountKeys.avatarUploadButton], 'account');
    // The circle's two states: an account with no photo draws its initials.
    _expectAll(const [AccountKeys.avatarInitials], 'account');
  });

  testWidgets('announcement composer', (tester) async {
    _sizeUp(tester);
    await _pump(
      tester,
      BlocProvider(create: (_) => ComposeCubit(_FakeAnnouncements()), child: const ComposeScreen()),
    );

    _expectAll(ComposeKeys.all, 'compose');
    for (final type in ['Announcement', 'Offer', 'ScheduleChange']) {
      expect(find.byKey(ComposeKeys.typeChip(type)), findsOneWidget, reason: 'compose is missing the key for the $type chip');
    }
    expect(find.byKey(ComposeKeys.audienceChip('AllPlayers')), findsOneWidget, reason: 'compose is missing the key for the AllPlayers chip');
    expect(find.byKey(ComposeKeys.audienceChip('BookedThisWeek')), findsOneWidget, reason: 'compose is missing the key for the BookedThisWeek chip');
  });

  testWidgets('slot editor, create', (tester) async {
    _sizeUp(tester);
    await _pump(
      tester,
      BlocProvider(
        create: (_) => ScheduleActionCubit(_FakeSchedule()),
        child: SlotEditorScreen(args: SlotEditorArgs(date: _today)),
      ),
    );

    _expectAll(SlotEditorKeys.all, 'slotEditor');
  });

  testWidgets('slot editor, edit', (tester) async {
    _sizeUp(tester);
    await _pump(
      tester,
      BlocProvider(
        create: (_) => ScheduleActionCubit(_FakeSchedule()),
        child: SlotEditorScreen(
          args: SlotEditorArgs(
            date: _today,
            slotId: 'slot-1',
            startsAt: _start,
            endsAt: _end,
            price: 200,
            isClosed: false,
          ),
        ),
      ),
    );

    _expectAll([...SlotEditorKeys.all, ...SlotEditorKeys.editOnly], 'slotEditor');
  });

  testWidgets('generate prices screen', (tester) async {
    // Wider than a phone on purpose: the From/To date tiles put a full date in
    // the ListTile trailing slot, which trips ListTile's layout assertion at
    // 390 wide. That is a pre-existing layout bug in the screen, not something
    // this change touches, so the guard renders it wide enough to reach the keys.
    _sizeUp(tester, width: 900);
    await _pump(
      tester,
      BlocProvider(
        create: (_) => ScheduleActionCubit(_FakeSchedule()),
        child: GeneratePricesScreen(initialDate: _today),
      ),
    );

    _expectAll(GeneratePricesKeys.all, 'generatePrices');

    // The SegmentedButton's segments cannot carry a key, so bulk-price mode is
    // reached by its label; everything inside that mode is keyed.
    await tester.tap(find.text(_en['bulkPrice']!));
    await tester.pump();

    _expectAll(GeneratePricesKeys.priceModeOnly, 'generatePrices');
    for (var weekday = 1; weekday <= 7; weekday++) {
      expect(
        find.byKey(GeneratePricesKeys.weekdayChip(weekday)),
        findsOneWidget,
        reason: 'generatePrices is missing the key for the weekday $weekday chip',
      );
    }
  });

  testWidgets('price sheet', (tester) async {
    _sizeUp(tester);
    await _pump(tester, const Scaffold(body: PriceSheet(initial: 200)));

    _expectAll(PriceSheetKeys.all, 'priceSheet');
  });

  testWidgets('announcements screen', (tester) async {
    _sizeUp(tester);
    await _pump(
      tester,
      BlocProvider(
        create: (_) => AnnouncementsListCubit(
          _FakeAnnouncements(items: [_scheduledAnnouncement, _sentAnnouncement]),
        ),
        child: const AnnouncementsScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    _expectAll(AnnouncementsKeys.all, 'announcements');
    expect(
      find.byKey(AnnouncementsKeys.cancelButton('a-sched')),
      findsOneWidget,
      reason: 'announcements is missing the key for the cancel action on a scheduled announcement',
    );

    await _tearDown(tester);
  });

  testWidgets('announcements screen, empty', (tester) async {
    _sizeUp(tester);
    await _pump(
      tester,
      BlocProvider(
        create: (_) => AnnouncementsListCubit(_FakeAnnouncements()),
        child: const AnnouncementsScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    _expectAll(AnnouncementsKeys.emptyOnly, 'announcements');
    expect(
      find.byKey(AnnouncementsKeys.templateCard(0)),
      findsOneWidget,
      reason: 'announcements is missing the key for the first template card',
    );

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
