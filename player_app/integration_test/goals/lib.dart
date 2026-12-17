// Shared helpers for the user-goal walks under integration_test/goals/.
//
// Every walk:
//   - runs against staging only, and says so loudly before its first step;
//   - reaches every element through the keys in lib/core/keys.dart, never
//     through visible text (text changes with language, copy edits and layout);
//   - keeps one screenshot per step, named <goal id>-<step>-<slug>, which
//     test_driver/integration_test.dart writes to SCREENSHOT_DIR on the runner;
//   - names the step in the failure message, so a red run says where it stopped.
//
// The goals themselves live in tests/goals/, which is frozen: a walk compares
// against it and never edits it.

import 'dart:io' show Platform;
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart' show FlutterError, debugPrint;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/widgets.dart' show FocusManager, Key, Scrollable, ScrollableState, ValueKey;
import 'package:material_ui/material_ui.dart' show BackButton;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:player_app/core/constants/api_constants.dart';
import 'package:player_app/core/keys.dart';
import 'package:player_app/features/slots/domain/entities/slot.dart'
    show SlotStatus;
import 'package:player_app/features/bookings/presentation/pages/hold_screen.dart' show HoldScreen;
import 'package:player_app/features/bookings/presentation/widgets/booking_card.dart'
    show BookingCard;
import 'package:player_app/features/slots/presentation/cubit/slots_cubit/slots_cubit.dart';
import 'package:player_app/features/slots/presentation/cubit/slots_cubit/slots_state.dart';
import 'package:player_app/features/slots/presentation/pages/home_screen/slot_card.dart'
    show SlotCard;
import 'package:player_app/core/monitoring/monitoring_service.dart'
    show kAnalyticsConsentKey;
import 'package:player_app/main.dart' as app;

/// The staging API every walk must talk to. api_constants.dart carries the same
/// URL; the guard below fails when the build under test resolves anywhere else.
const String stagingApiUrl =
    'https://marmah-staging-api.169.58.64.110.sslip.io/api/v1';

/// The production API. A build that resolves to this URL is never walked.
const String productionApiUrl =
    'https://marmah-api.169.58.64.110.sslip.io/api/v1';

/// The environment this build was compiled for.
const String buildEnvironment =
    String.fromEnvironment('ENVIRONMENT', defaultValue: 'dev');

/// Prepares the screenshot pipeline, once, before the first capture.
///
/// Android captures screenshots from an image surface, which has to be
/// converted first. iOS captures the live view and has nothing to convert, and
/// the Android-only call throws there, so the platform decides.
Future<void> prepareScreenshots(
  IntegrationTestWidgetsFlutterBinding binding,
) async {
  if (Platform.isAndroid) await binding.convertFlutterSurfaceToImage();
}

/// Fails the walk before its first step unless the app under test is the
/// staging build pointed at the staging API.
void assertStagingBuild() {
  if (buildEnvironment != 'staging') {
    fail(
      'REFUSING TO WALK: this build has ENVIRONMENT=$buildEnvironment. '
      'Walks run on the staging build only.',
    );
  }
  final baseUrl = ApiConstants.baseUrl;
  if (baseUrl == productionApiUrl || baseUrl.contains('//marmah-api.')) {
    fail('REFUSING TO WALK: the app points at production ($baseUrl).');
  }
  if (baseUrl != stagingApiUrl) {
    fail('REFUSING TO WALK: the app points at $baseUrl, not the staging API.');
  }
}

/// Test accounts on staging, handed to the walk by CI as dart defines from
/// repository secrets. The values are never written in a file in this repo.
class TestAccounts {
  static const String playerEmail = String.fromEnvironment('PLAYER_EMAIL');
  static const String playerPassword = String.fromEnvironment(
    'PLAYER_PASSWORD',
  );
  static const String adminEmail = String.fromEnvironment('ADMIN_EMAIL');
  static const String adminPassword = String.fromEnvironment('ADMIN_PASSWORD');

  /// The account the seed registered for this run, for a goal whose start state
  /// the app cannot make by itself. The seed makes it over the API and hands it in
  /// as a define, so the goal signs in as an account only this run has ever used.
  static const String seededPlayerEmail = String.fromEnvironment(
    'SEEDED_PLAYER_EMAIL',
  );
  static const String seededPlayerPassword = String.fromEnvironment(
    'SEEDED_PLAYER_PASSWORD',
  );
}

/// Fails the walk before its first step unless the account CI hands in is
/// there. A goal that signs in is never walked half-way and never skipped: a
/// missing dart define is a broken harness, and it says so.
String requireAccount(String name, String value) {
  if (value.isEmpty) {
    fail(
      'REFUSING TO WALK: $name is empty. CI passes the test accounts in as '
      'dart defines from repository secrets; without it this goal cannot be '
      'walked, and it is not skipped.',
    );
  }
  return value;
}

/// Storage key the home screen uses to remember that the first-launch push
/// explainer was already answered (`push_service.dart`, `_kPushPromptedKey`).
const String kPushPromptedKey = 'push_prompted';

/// Launches the app the way a person does.
///
/// A fresh install asks two things before it lets a goal start: the analytics
/// consent dialog (a few seconds after the first frame) and, once the player is
/// signed in and the board is up, the push explainer. Neither belongs inside a
/// goal that is not about it, and both are stored choices, so this is the one
/// place that answers them: the consent is stored as 'yes' and the push
/// explainer is stored as already answered (what tapping "Later" does).
///
/// Storing "already asked" for push is not a grant: the notification permission
/// itself is left exactly as the device has it, so nothing about push delivery
/// is faked. A goal that owns one of these dialogs passes the matching flag as
/// false and drives the dialog itself (G-PLAYER-31 owns the consent dialog).
Future<void> launchApp({
  bool acceptAnalyticsConsent = true,
  bool answerPushPrompt = true,
}) async {
  const storage = FlutterSecureStorage();
  if (acceptAnalyticsConsent) {
    await storage.write(key: kAnalyticsConsentKey, value: 'yes');
  }
  if (answerPushPrompt) {
    await storage.write(key: kPushPromptedKey, value: '1');
  }
  // main() installs Crashlytics as FlutterError.onError and as the platform
  // dispatcher's error handler. Under the integration_test binding that takes
  // every error away from the test: a failing step's reason never reaches
  // walk.log, the framework can only complain that it could not report the
  // error, and the walk then sits until the driver bound (run 48081713048,
  // admin-G-ADMIN-02 and player-G-PLAYER-33). The walk keeps the binding's own
  // handlers, so a failure is reported where the run is read. The app is
  // unchanged; the harness is the only thing that stops overriding.
  final bindingOnError = FlutterError.onError;
  final bindingOnPlatformError = PlatformDispatcher.instance.onError;
  await app.main();
  FlutterError.onError = bindingOnError;
  PlatformDispatcher.instance.onError = bindingOnPlatformError;
}

/// Pumps frames until [condition] holds. Bounded on purpose: a screen that never
/// arrives is a finding, not a reason to wait forever.
Future<bool> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 30),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 100));
    if (condition()) return true;
  }
  return false;
}

/// Whether [key] is on screen right now.
bool onScreen(Key key) => find.byKey(key).evaluate().isNotEmpty;

/// The marketplace is the front door since phase C: a signed-in player lands on the club list and
/// picks a club before the board. Every goal that expects the board taps through here first, so a
/// goal never has to know a club's id. Silent when the marketplace is not on screen, which keeps
/// the goals that stop at sign-in unchanged.
Future<void> enterFirstClub(WidgetTester tester) async {
  // A cold start on the emulator paints the club list after the first frame or two, and five
  // seconds was not enough: on run 49247668288 G-PLAYER-08, 12 and 15 all gave up here quietly and
  // then waited 45s for a board on the club list itself (12 and 15 produced byte-identical
  // screenshots of it). The wait is long enough for a cold start now, and a goal that needs the
  // board says so instead of standing on the list.
  final marketplace = await pumpUntil(
    tester,
    () => onScreen(ClubsKeys.list) || onScreen(HomeKeys.slotList),
    timeout: const Duration(seconds: 25),
  );
  if (!marketplace) return;
  if (onScreen(HomeKeys.slotList)) return; // already on a board
  final cards = find.byWidgetPredicate((widget) {
    final key = widget.key;
    return key is ValueKey<String> && key.value.startsWith('clubs.clubCard.');
  });
  expect(
    cards,
    findsWidgets,
    reason: 'the marketplace is on screen but lists no club, so there is no '
        'board to open',
  );
  await tester.tap(cards.first);
  final board = await pumpUntil(
    tester,
    () => onScreen(HomeKeys.slotList),
    timeout: const Duration(seconds: 30),
  );
  expect(
    board,
    isTrue,
    reason: 'tapping a club in the marketplace did not open its board '
        '(waited 30s for ${HomeKeys.slotList})',
  );
}

/// Leaves the screen the way a person does: the back arrow in the app bar, and
/// the platform's back gesture when a screen has no arrow.
///
/// `tester.pageBack()` cannot be used here. It looks for a button by the English
/// tooltip "Back", and this app runs in Arabic, so it finds nothing and throws
/// (run 47858202885: G-PLAYER-21 step 5 died on it). Finding the button by its
/// type is language-independent, which is the same rule the keys follow.
Future<void> goBack(WidgetTester tester) async {
  final backButton = find.byType(BackButton);
  if (backButton.evaluate().isNotEmpty) {
    await tester.tap(backButton.first);
    await tester.pump();
    return;
  }
  await tester.binding.handlePopRoute();
  await tester.pump();
}


/// Finds every widget whose key starts with [prefix].
///
/// Some keys carry an id the walk cannot know before it has read the board:
/// `home.dayTab.<yyyy-MM-dd>`, `home.slotCard.<slot id>`,
/// `myBookings.card.<booking id>`, `notifications.tile.<notification id>`.
/// A walk reaches those cards by their prefix and then reads the id off the
/// widget it found. It never falls back to visible text, which changes with the
/// language and the copy.
Finder byKeyPrefix(String prefix) => find.byWidgetPredicate(
  (widget) =>
      widget.key is ValueKey<String> &&
      (widget.key! as ValueKey<String>).value.startsWith(prefix),
);

/// The key a widget carries, as text, for failure messages and for the id a
/// per-item key holds.
String keyText(WidgetTester tester, Finder finder) =>
    (tester.widget(finder).key! as ValueKey<String>).value;

/// Signs the staging player account in and waits for the shell.
///
/// Every goal that starts signed in does this the same way, so it lives here
/// once: type the email and password CI hands in, tap "Sign in", wait for the
/// bottom navigation shell. A refusal from staging fails the walk and says what
/// it waited for; nothing is skipped and nothing is retried into a pass.
Future<void> signInPlayer(
  WidgetTester tester, {
  required String email,
  required String password,
}) async {
  final arrived = await pumpUntil(tester, () => onScreen(LoginKeys.emailField));
  expect(
    arrived,
    isTrue,
    reason: 'the sign-in screen never came up (waited 30s for '
        '${LoginKeys.emailField})',
  );
  await tester.enterText(find.byKey(LoginKeys.emailField), email);
  await tester.enterText(find.byKey(LoginKeys.passwordField), password);
  await tester.pump();
  await tester.tap(find.byKey(LoginKeys.signInButton));
  final signedIn = await pumpUntil(
    tester,
    () => onScreen(ShellKeys.navBar),
    timeout: const Duration(seconds: 45),
  );
  expect(
    signedIn,
    isTrue,
    reason: 'the app never signed in (waited 45s for ${ShellKeys.navBar}); the '
        'staging API refused the account or the sign-in did not complete',
  );
}

/// The account a walk registered for itself.
class WalkAccount {
  const WalkAccount({required this.email, required this.password});
  final String email;
  final String password;
}

/// Signs the current account out and lands on the sign-in screen.
///
/// Lifted out of G-MEDIA-04 when G-MEDIA-10 needed the same move twice. The log out row is the last one
/// on Profile and the list is lazy, so it is not in the tree until the list has been scrolled to it;
/// tapping a row the list has not built does nothing, and ensureVisible on an empty finder throws
/// "Bad state: No element" (run 49888794865).
Future<void> signOutPlayer(WidgetTester tester) async {
  await openProfile(tester);
  final logout = find.byKey(ProfileKeys.logoutButton);
  final from = tester.getCenter(find.byKey(ProfileKeys.notificationsTile));
  for (var attempt = 0; attempt < 8 && logout.evaluate().isEmpty; attempt++) {
    await tester.dragFrom(from, const Offset(0, -240));
    await tester.pump(const Duration(milliseconds: 300));
  }
  expect(logout, findsOneWidget, reason: 'Profile shows no log out row after scrolling to it');
  await tapVisible(tester, logout);
  final asked = await pumpUntil(tester, () => onScreen(DialogKeys.confirmButton));
  expect(asked, isTrue, reason: 'signing out did not ask for confirmation');
  await tester.tap(find.byKey(DialogKeys.confirmButton));
  final out = await pumpUntil(tester, () => onScreen(LoginKeys.emailField));
  expect(out, isTrue, reason: 'the app did not come back to the sign-in screen');
}

/// Closes the soft keyboard.
///
/// The sign-in and register screens open with the keyboard up, and it covers the
/// lower half of the form: a control under it is either covered, so the tap lands
/// on the keyboard, or, inside a ListView, not built at all.
Future<void> dismissKeyboard(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump(const Duration(milliseconds: 300));
}

/// Types into a form field that a lazy list may not have built yet.
///
/// The register form is a ListView, so a field below the fold is not in the tree
/// at all, and enterText then throws "Bad state: No element" instead of failing
/// with a reason: G-PLAYER-15 on run 48115216040 filled in the full name,
/// nickname, phone and email, and the password field under the keyboard was not
/// there to type into. Scroll the field into view first.
Future<void> enterWalkText(WidgetTester tester, Key key, String text) async {
  final field = find.byKey(key);
  for (var attempt = 0; attempt < 5; attempt++) {
    // The keyboard covers the lower half of the form, and scrolling a field up
    // while it is up can leave the field outside the list's cache extent, which
    // disposes it again. Put the keyboard down, then bring the field up.
    await dismissKeyboard(tester);
    if (field.evaluate().isEmpty) {
      try {
        await tester.scrollUntilVisible(
          field,
          120,
          scrollable: find.byType(Scrollable).first,
          maxScrolls: 40,
        );
      } catch (_) {
        // Nothing to scroll yet; the check below decides whether to give up.
      }
      await tester.pump();
    }
    if (field.evaluate().isEmpty) continue;
    await tester.ensureVisible(field);
    await tester.pump(const Duration(milliseconds: 200));
    if (field.evaluate().isEmpty) continue;
    try {
      await tester.enterText(field, text);
      await tester.pump();
      return;
    } catch (_) {
      // The list rebuilt between the check and the keyboard: look again.
    }
  }
  fail('could not type into $key: the field kept leaving the register form');
}

/// Registers an account for this walk through the app's own registration screen,
/// and leaves the app signed in as it.
///
/// The staging player account used to be shared by every walk, and that does not
/// work: three upcoming bookings is its limit, a walk that fails before its cleanup
/// leaves a booking behind, and two runs at once fight over the same rows and the
/// same settings. A walk that books or changes state now arrives the way a real
/// player does, with an account of its own, stamped so two runs cannot collide.
/// Nothing else ever signs in as it, so no walk can be blocked by another one's
/// leftovers.
///
/// The account is not deleted at the end: deleting an account is its own goal, and
/// until that flow is on staging an account with no bookings behind it is harmless.
Future<WalkAccount> registerWalkAccount(
  WidgetTester tester,
  String goalId,
) async {
  final stamp = DateTime.now().millisecondsSinceEpoch.toString();
  final slug = goalId.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
  final account = WalkAccount(
    email: 'walk-$slug-$stamp@example.test',
    password: 'Walk-Passw0rd!',
  );

  final arrived = await pumpUntil(tester, () => onScreen(LoginKeys.emailField));
  expect(
    arrived,
    isTrue,
    reason: 'the sign-in screen never came up (waited 30s for '
        '${LoginKeys.emailField}), so this walk cannot make its own account',
  );
  // The sign-in screen comes up with the keyboard open and the "Create account"
  // button under it: G-PLAYER-12 tapped it there, the tap went to the keyboard,
  // and the walk reported "the button did not open the form" when the button had
  // in fact been covered (run 48115216040).
  await dismissKeyboard(tester);
  final createAccount = find.byKey(LoginKeys.createAccountButton);
  final button = await pumpUntil(
    tester,
    () => createAccount.evaluate().isNotEmpty,
  );
  expect(
    button,
    isTrue,
    reason: 'the sign-in screen never built its "Create account" button',
  );
  await tapVisible(tester, createAccount);
  final form = await pumpUntil(
    tester,
    () => onScreen(RegisterKeys.fullNameField),
  );
  expect(
    form,
    isTrue,
    reason: 'the "Create account" button did not open the registration form',
  );
  await enterWalkText(tester, RegisterKeys.fullNameField, 'Walk $goalId');
  await enterWalkText(
    tester,
    RegisterKeys.nicknameField,
    'walk${stamp.substring(stamp.length - 6)}',
  );
  await enterWalkText(
    tester,
    RegisterKeys.phoneField,
    '+2010${stamp.substring(stamp.length - 8)}',
  );
  await enterWalkText(tester, RegisterKeys.emailField, account.email);
  await enterWalkText(tester, RegisterKeys.passwordField, account.password);
  await dismissKeyboard(tester);
  final submit = find.byKey(RegisterKeys.submitButton);
  final submitReady = await pumpUntil(
    tester,
    () => submit.evaluate().isNotEmpty,
  );
  expect(
    submitReady,
    isTrue,
    reason: 'the register form never built its submit button',
  );
  await tapVisible(tester, submit);
  final signedIn = await pumpUntil(
    tester,
    () => onScreen(ShellKeys.navBar),
    timeout: const Duration(seconds: 60),
  );
  expect(
    signedIn,
    isTrue,
    reason: 'registering ${account.email} did not land on the board: the API '
        'refused the registration or it never finished',
  );
  // Registering lands on the marketplace, not on a board: phase C made the club list the front
  // door. Every goal that registers expects the board next, so it is opened here, once, rather
  // than in each of them (run 49274851887: G-PLAYER-06 waited 30s for a board it never opened).
  await enterFirstClub(tester);
  debugPrint('== harness: registered walk account ${account.email}');
  return account;
}

/// Opens the Profile tab and waits for its rows.
Future<void> openProfile(WidgetTester tester) async {
  await tester.tap(find.byKey(ShellKeys.profileTab));
  final profile = await pumpUntil(
    tester,
    () => onScreen(ProfileKeys.notificationsTile),
  );
  expect(
    profile,
    isTrue,
    reason: 'the Profile tab never showed its rows (waited 30s for '
        '${ProfileKeys.notificationsTile})',
  );
}


/// Taps a control that may sit below the fold.
///
/// A tap on a control the list has not built, or that sits off screen, does
/// nothing at all, and the walk then waits for a screen that never comes (run
/// 48010604397: G-PLAYER-24's log out button was below the fold on Profile, the
/// tap never reached it, and the confirmation the goal expects never appeared).
/// This scrolls the control into view first, then taps it.
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  // A control the list has not built cannot be scrolled to, and ensureVisible throws on an empty
  // finder, so the wait comes first.
  final arrived = await pumpUntil(tester, () => finder.evaluate().isNotEmpty, timeout: const Duration(seconds: 10));
  expect(arrived, isTrue, reason: 'the control never came into the tree, so there was nothing to tap');
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 200));
  // Scrolling a lazy list disposes what it scrolls past, so the control can be out of the tree for a
  // frame or two after the scroll. Tapping then fails on an empty finder even though the control is on
  // screen - run 50041987291, G-MEDIA-04's second account: the screenshot at the failure shows the
  // register button drawn and the tap found no widget with its key.
  final rebuilt = await pumpUntil(tester, () => finder.evaluate().isNotEmpty, timeout: const Duration(seconds: 10));
  expect(rebuilt, isTrue, reason: 'the control was scrolled to and then left the tree');
  await tester.tap(finder);
  await tester.pump();
}


/// The booking cards on screen, as their ids.
Set<String> bookingCardKeys(WidgetTester tester) => byKeyPrefix(
  'myBookings.card.',
).evaluate().map((e) => (e.widget.key! as ValueKey<String>).value).toSet();

const Duration cancelWindowLead = Duration(hours: 3);

/// A slot card on the board that reads Available, as a Finder.
///
/// A walk cannot know a slot id before it has read the board, so it reads the
/// cards' own statuses. A board with no free slot is not the Start the booking
/// goals describe, so the walk says so and stops rather than booking something
/// else.
///
/// The card it picks is the first one starting more than [cancelWindowLead]
/// ahead, because the walks that book also cancel their booking afterwards and
/// the app only offers the cancel block while the booking is still inside the
/// player's cancel window (C-02). Picking the first free slot on a late-morning
/// board picks one that is inside that window, which leaves the booking behind
/// when the walk ends. When no card is that far ahead, the latest-starting
/// Available card is the next best, since it is the one furthest from the
/// window.
///
/// The board is a lazy list, so it builds only the cards near the screen. A day
/// whose free slots sit below the fold has no Available card in the tree at all,
/// and reading the tree alone reports an empty board that is not empty: on
/// 2026-12-08 the 14:45 board showed six ended slots and one booked, and the
/// five Available slots below them were not built yet. So the walk scrolls the
/// board the way a person does, and stops as soon as a card beyond the cancel
/// lead is built.
/// [onDay] is told which day the card it returns belongs to. The walk that holds a slot and then reads it
/// from another account needs that day: the board always opens on today, and this helper moves the strip
/// forward when today has nothing bookable, so a card found on the 18th is not on the board the next
/// account lands on (run 50061351797: G-MEDIA-04 held a slot on the 18th and asserted it on today's board).
Future<Finder> availableSlotCard(WidgetTester tester, {void Function(DateTime day)? onDay}) async {
  // The marketplace is the front door, and a walk can arrive here still standing on it. Open a
  // club before asking for the board rather than reporting an empty day that was never opened.
  if (onScreen(ClubsKeys.list)) {
    await enterFirstClub(tester);
  }

  // The board paints its empty state until the day's slots arrive, and the empty
  // state has no list to scroll, so a walk that asks for a free card the instant
  // it lands on the board is told the day is full when it is not: G-PLAYER-08
  // failed that way on run 48074217580. Wait for the board itself first.
  final boardUp = await pumpUntil(
    tester,
    () =>
        byKeyPrefix('home.slotCard.').evaluate().isNotEmpty ||
        onScreen(HomeKeys.slotList),
    timeout: const Duration(seconds: 45),
  );
  if (!boardUp) {
    fail(
      'the board never showed a single slot for this day, so a booking goal '
      'cannot start; waited 45s for the board to load',
    );
  }

  // A day whose remaining slots are all past, running or taken leaves a booking goal with nothing to
  // book. The strip carries the days ahead, so the walk moves on rather than stopping: run 49362403507
  // ended that way at 21:07, with the second club's day six of seven slots booked and the free one
  // already past. Nothing here changes what a day with a bookable slot does.
  final today = DateTime.now();
  final tried = <String>[];
  for (var offset = 0; offset <= 2; offset++) {
    final day = today.add(Duration(days: offset));
    if (offset > 0) {
      final tab = find.byKey(HomeKeys.dayTab(day));
      if (tab.evaluate().isEmpty) break;
      // The day being left keeps its cards on screen while the new day is fetched - the cubit emits the
      // old list with refreshingSlots set - so "a card is on the board" is true immediately and means
      // nothing. Reading the cards then reads yesterday's list, and the walk ends up holding a slot from
      // one day while telling itself it is on another: G-MEDIA-04 asked for the 19th and booked a slot
      // from the 18th, and G-MEDIA-10 tapped a card that had gone (run 50097512503). Wait until the
      // board's cards are a different set from the ones it showed before the tap.
      final before = byKeyPrefix('home.slotCard.')
          .evaluate()
          .map((e) => (e.widget.key as ValueKey<String>).value)
          .toSet();
      await tester.tap(tab);
      await tester.pump();
      final arrived = await pumpUntil(
        tester,
        () {
          final now = byKeyPrefix('home.slotCard.')
              .evaluate()
              .map((e) => (e.widget.key as ValueKey<String>).value)
              .toSet();
          return now.isNotEmpty && now.intersection(before).isEmpty;
        },
        timeout: const Duration(seconds: 30),
      );
      if (!arrived) {
        tried.add('${isoDate(day)}: the day never built a card');
        continue;
      }
    }
    final card = await availableCardOnThisBoard(tester);
    if (card != null) {
      onDay?.call(DateTime(day.year, day.month, day.day));
      return card;
    }
    tried.add('${isoDate(day)}: no bookable card');
  }
  fail(
    'the board shows no Available slot card on any of the days tried '
    '(${tried.join('; ')}), so a booking goal cannot start; every slot on '
    'those days is taken, running, closed or past',
  );
}

/// Puts the board back on [day] and waits for that day's response, not the
/// previous day's cards, which stay mounted while the request is in flight.
Future<bool> selectDay(WidgetTester tester, DateTime day) async {
  final tab = find.byKey(HomeKeys.dayTab(day));
  if (tab.evaluate().isEmpty) return false;
  final cubit = tester.element(tab).read<SlotsCubit>();
  await tester.ensureVisible(tab);
  await tester.tap(tab);
  await tester.pump();
  return pumpUntil(tester, () {
    final state = cubit.state;
    return state is SlotsLoaded &&
        !state.refreshingSlots &&
        isoDate(state.selected) == isoDate(day);
  }, timeout: const Duration(seconds: 30));
}

/// The bookable card on the board that is showing right now, or null when there is none.
Future<Finder?> availableCardOnThisBoard(WidgetTester tester) async {
  final lead = DateTime.now().add(cancelWindowLead);
  String? bestId;
  DateTime? bestStart;

  void readBuiltCards() {
    for (final element in byKeyPrefix('home.slotCard.').evaluate()) {
      final card = element.widget as SlotCard;
      if (card.slot.displayStatus(DateTime.now()) != SlotStatus.available) {
        continue;
      }
      if (card.slot.startsAt.isAfter(lead)) {
        bestId = card.slot.id;
        bestStart = card.slot.startsAt;
        return;
      }
      if (bestStart == null || card.slot.startsAt.isAfter(bestStart!)) {
        bestStart = card.slot.startsAt;
        bestId = card.slot.id;
      }
    }
  }

  bool haveCardBeyondLead() => bestStart != null && bestStart!.isAfter(lead);

  readBuiltCards();
  var built = byKeyPrefix('home.slotCard.').evaluate().length;
  for (var scrolls = 0; scrolls < 12 && !haveCardBeyondLead(); scrolls++) {
    final list = find.byKey(HomeKeys.slotList);
    if (list.evaluate().isEmpty) break;
    await tester.drag(list, const Offset(0, -420));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final builtNow = byKeyPrefix('home.slotCard.').evaluate().length;
    readBuiltCards();
    if (builtNow == built && !haveCardBeyondLead()) break;
    built = builtNow;
  }

  if (bestId == null) return null;
  // A card found earlier may be outside the built range by the time the loop ends, and a finder for
  // a card that is no longer in the tree fails later with a message about a missing widget rather
  // than about the board. Look for it again by id and scroll back up to it if it went above the fold.
  final card = find.byKey(HomeKeys.slotCard(bestId!));
  for (var back = 0; back < 12 && card.evaluate().isEmpty; back++) {
    final list = find.byKey(HomeKeys.slotList);
    if (list.evaluate().isEmpty) break;
    await tester.drag(list, const Offset(0, 420));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }
  return card.evaluate().isNotEmpty ? card : null;
}

/// The status a slot card is showing right now, or null when that card is not on
/// the board.
/// Scrolls the board until the card for [slotId] is built, the way a person scrolls to find their
/// own slot again.
///
/// The board is a lazy list, so a card below the fold is not in the tree at all, and reading the
/// tree alone reports a slot that is not there: on run 49284336243 G-PLAYER-08 read null for the
/// slot it had just released, because the board came back at the top of the day.
Future<void> scrollBoardToSlot(WidgetTester tester, String slotId) async {
  final card = find.byKey(HomeKeys.slotCard(slotId));
  final list = find.byKey(HomeKeys.slotList);
  final scrollable = find.descendant(of: list, matching: find.byType(Scrollable));
  if (scrollable.evaluate().isEmpty) return;
  if (card.evaluate().isEmpty) {
    // A retained offset can put the target above the viewport. In run 50120865123
    // the booked card was in the early morning, but the first screenshot after
    // looking for it showed only afternoon and evening slots on the correct day.
    final position = tester.state<ScrollableState>(scrollable.first).position;
    position.jumpTo(position.minScrollExtent);
    await tester.pump();
    for (var scrolls = 0; scrolls < 16 && card.evaluate().isEmpty; scrolls++) {
      await tester.drag(list, const Offset(0, -280));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }
  }
  if (card.evaluate().isNotEmpty) {
    await tester.ensureVisible(card);
    await tester.pump();
  }
}

SlotStatus? slotStatusOnBoard(WidgetTester tester, String slotId) {
  final finder = find.byKey(HomeKeys.slotCard(slotId));
  if (finder.evaluate().isEmpty) return null;
  return tester.widget<SlotCard>(finder).slot.displayStatus(DateTime.now());
}

/// Opens a slot's sheet, takes the hold, and lands on the hold screen.
///
/// Returns the slot's id, so the walk can read the same card again later.
Future<String> holdSlot(WidgetTester tester, Finder card) async {
  final slotId = tester.widget<SlotCard>(card).slot.id;
  // A tap on a board that is still settling is swallowed, and the walk then reports that the sheet
  // never opened when nothing was ever asked for. G-PLAYER-34 failed exactly that way at the second
  // club on run 49319374416, with the board still on screen at the failure. Tapping again is what a
  // person does, so the walk does it too, three times, before it says the sheet did not open.
  var sheet = false;
  for (var attempt = 0; attempt < 3 && !sheet; attempt++) {
    await tester.ensureVisible(card);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(card);
    sheet = await pumpUntil(
      tester,
      () => onScreen(SlotSheetKeys.bookButton),
      timeout: const Duration(seconds: 10),
    );
  }
  expect(
    sheet,
    isTrue,
    reason: 'the slot sheet never opened (waited 30s for '
        '${SlotSheetKeys.bookButton})',
  );
  await tester.tap(find.byKey(SlotSheetKeys.bookButton));
  final held = await pumpUntil(
    tester,
    () => onScreen(HoldKeys.countdown),
    timeout: const Duration(seconds: 45),
  );
  expect(
    held,
    isTrue,
    reason: 'the hold screen never came up after Book (waited 45s for '
        '${HoldKeys.countdown}); the hold was refused or did not complete',
  );
  return slotId;
}

/// Confirms the hold and waits for My bookings, which is where a confirmed
/// booking lands.
Future<void> confirmHold(WidgetTester tester) async {
  final ready = await pumpUntil(
    tester,
    () => onScreen(HoldKeys.confirmButton),
  );
  expect(
    ready,
    isTrue,
    reason: 'the hold screen shows no confirm button (waited 30s for '
        '${HoldKeys.confirmButton})',
  );
  // Read the exact booking from the hold screen before confirming. The first card on
  // My bookings may belong to another slot, or may not have loaded yet.
  final bookingId = tester.widget<HoldScreen>(find.byType(HoldScreen)).args.bookingId;
  debugPrint('== harness: created booking $bookingId');
  await tester.tap(find.byKey(HoldKeys.confirmButton));
  final landed = await pumpUntil(
    tester,
    () => onScreen(MyBookingsKeys.upcomingTab),
    timeout: const Duration(seconds: 45),
  );
  expect(
    landed,
    isTrue,
    reason: 'confirming did not land on My bookings (waited 45s for '
        '${MyBookingsKeys.upcomingTab})',
  );
}

/// Cancels the booking this walk just made, through the app.
///
/// This is cleanup, not a goal step. A player may hold at most 3 future
/// bookings (C-04), so a walk that books one cancels it again when it is done,
/// or the next run starts against a full account. The booking is found by the
/// card that was not there before the walk booked, never by position in a list
/// whose order the walk does not own.
/// The key of the card for the booking this walk just made, or null while there is
/// none.
///
/// Not simply the first new card. The staging account can carry a booking an
/// earlier run left behind, a `Set` has no order, and a booking made minutes ago by
/// something else has no cancel window left - so the card is the one whose own
/// booking the app would still offer to cancel (C-02), which is also the state a
/// walk that cancels needs.
String? newCancelableCardKey(WidgetTester tester, Set<String> before) {
  final now = DateTime.now();
  for (final key in bookingCardKeys(tester).difference(before)) {
    final finder = find.byKey(ValueKey<String>(key));
    if (finder.evaluate().isEmpty) continue;
    final card = tester.widget<BookingCard>(finder);
    if (card.booking.canCancel(now)) return key;
  }
  return null;
}

/// Waits for [newCancelableCardKey], and returns the key it found.
Future<String?> waitForNewCancelableCard(
  WidgetTester tester,
  Set<String> before,
) async {
  String? key;
  await pumpUntil(tester, () {
    key = newCancelableCardKey(tester, before);
    return key != null;
  });
  return key;
}

Future<void> cancelBookingMadeByWalk(
  WidgetTester tester,
  Set<String> before,
) async {
  await tester.tap(find.byKey(ShellKeys.myBookingsTab));
  await pumpUntil(tester, () => onScreen(MyBookingsKeys.upcomingTab));
  final appeared = await pumpUntil(tester, () {
    return bookingCardKeys(tester).difference(before).isNotEmpty;
  });
  expect(
    appeared,
    isTrue,
    reason: 'the booking this walk made is not in My bookings, so it cannot be '
        'cleaned up (C-04 keeps the account under 3 future bookings)',
  );
  final newKey = await waitForNewCancelableCard(tester, before);
  expect(
    newKey,
    isNotNull,
    reason: 'the new booking shows no cancel button inside its window (C-02), so '
        'the cleanup could not run and the booking stays on staging',
  );
  final card = find.byKey(ValueKey<String>(newKey!));
  final cancel = find.descendant(
    of: card,
    matching: find.byKey(BookingKeys.cancelButton),
  );
  await tapVisible(tester, cancel);
  final asked = await pumpUntil(tester, () => onScreen(DialogKeys.confirmButton));
  expect(asked, isTrue, reason: 'cancelling did not ask for confirmation');
  await tester.tap(find.byKey(DialogKeys.confirmButton));
  final gone = await pumpUntil(
    tester,
    () => cancel.evaluate().isEmpty,
    timeout: const Duration(seconds: 45),
  );
  expect(
    gone,
    isTrue,
    reason: 'the cleanup cancel did not take: $newKey still shows its cancel '
        'button',
  );
}

/// One user-goal walk: numbered steps, a screenshot after each one, and a
/// failure that names the step it happened in.
class Walk {
  Walk(this.binding, this.goalId);

  final IntegrationTestWidgetsFlutterBinding binding;
  final String goalId;

  int _step = 0;

  /// A cheap fingerprint of the screen the walk is looking at: every
  /// `ValueKey<String>` in the tree, in order. Two reads of it are equal when the
  /// step between them did not move the screen: no navigation, no list change,
  /// no dialog.
  ///
  /// This is what decides whether a step may keep the same picture as the one
  /// before it. The walk never declares it, because a declaration is only as
  /// good as the next edit: a step whose body changes the tree loses the
  /// exemption by itself (run 48081713048 had a green whose pictures were
  /// identical across a change the step claimed to prove).
  String _screenFingerprint(WidgetTester tester) {
    final keys = <String>[];
    for (final element in find
        .byWidgetPredicate((widget) => widget.key is ValueKey<String>)
        .evaluate()) {
      keys.add((element.widget.key! as ValueKey<String>).value);
    }
    return '${keys.length}|${keys.join(',')}';
  }

  /// Runs one step of the goal and keeps its screenshot.
  ///
  /// [what] is the step in a person's words, straight from the goals file; it is
  /// what the failure message and the artifact name carry.
  ///
  /// [settle] is for screens that stay put. Pass false for a screen that is
  /// already on its way out (the brand splash), because the settle advances the
  /// app's own animation clock and the screen would be gone by the capture.
  ///
  /// [shoot] is for a step whose screen the capture cannot reach: reading a
  /// screenshot back from the device costs more than a second on the emulator,
  /// which is longer than the native launch window lives, so a picture of it is
  /// always the next screen. Such a step keeps its assertion and its name in the
  /// failure message, and the screen itself is in `run.mp4`.
  Future<void> step(
    WidgetTester tester,
    String slug,
    String what,
    Future<void> Function() body, {
    bool settle = true,
    bool shoot = true,
  }) async {
    _step += 1;
    final name = '$goalId-${_step.toString().padLeft(2, '0')}-$slug';
    // Printed before the step runs: when a failure reaches the test framework
    // instead of the step, the log keeps only "it could not report the error" and
    // the step that died is lost (G-ADMIN-02, runs 48059954043 and 48074217580).
    // The last line of this shape names it.
    debugPrint('== $goalId step $_step ($what) starting');
    final screenBefore = _screenFingerprint(tester);
    try {
      await body();
    } catch (error, stack) {
      // Printed as well as thrown: when the binding reports a pending error of
      // its own, the thrown reason is not what reaches walk.log, and the step
      // that stopped the walk has to be readable there. The stack goes with it:
      // "Bad state: No element" reads the same whether a field was missing or a
      // list was empty, and without the stack the log does not say which line
      // threw (run 48115216040, G-PLAYER-15).
      debugPrint('$goalId step $_step ($what) FAILED: $error');
      debugPrint('$goalId step $_step ($what) failed at:\n$stack');
      if (shoot) {
        try {
          await _shoot(tester, '$name-failed', settle: settle);
        } catch (_) {
          // The step's own reason is what the log needs; a picture that cannot
          // be read must not replace it.
        }
      }
      fail('$goalId step $_step ($what) failed: $error');
    }
    if (shoot) {
      // A picture that throws used to escape the step and reach the test
      // framework, which kept only "it could not report the error" (run
      // 48081713048: G-PLAYER-01 finished its steps and left no picture at
      // all). The picture is half the evidence, so losing it fails the step
      // by name instead.
      //
      // A step that left the screen alone carries -still in its name, and only
      // such a picture may repeat the one before it: a read-only step's picture
      // is the same as the step that opened the screen, and that sameness is the
      // proof. Any other step whose picture repeats its predecessor's is red in
      // the harness, because then the shot is the frame from before the step ran.
      final still = _screenFingerprint(tester) == screenBefore;
      try {
        await _shoot(tester, still ? '$name-still' : name, settle: settle);
      } catch (error) {
        debugPrint(
          '$goalId step $_step ($what) FAILED: its screenshot could not be '
          'taken: $error',
        );
        fail(
          '$goalId step $_step ($what) failed: its screenshot could not be '
          'taken: $error',
        );
      }
    }
  }

  /// Keeps the step's picture.
  ///
  /// Android captures the last frame handed to the image surface, which is the
  /// frame before the one the step just produced, so the shot is taken after the
  /// device has been given a real moment to present the current frame.
  ///
  /// With [settle] the frames are pumped with time on them, which is what a
  /// stable screen needs and what a screen that is animating away cannot take:
  /// those pumps move the app's clock forward, so a splash that lives a second
  /// has left by the time the picture is read. A short-lived screen therefore
  /// pumps with no duration and waits in real time only.
  Future<void> _shoot(
    WidgetTester tester,
    String name, {
    bool settle = true,
  }) async {
    if (settle) {
      // Two real waits, not one: the frame that has to land here is often a
      // round trip's worth of work after the step's last assertion (G-PLAYER-18
      // returned to Profile, asserted the switch off, and its picture was the
      // screen from before the reload).
      await tester.pump(const Duration(milliseconds: 120));
      await Future<void>.delayed(const Duration(milliseconds: 450));
      await tester.pump(const Duration(milliseconds: 120));
      await Future<void>.delayed(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 120));
    } else {
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    await binding.takeScreenshot(name);
  }
}
