// Shared helpers for the admin app's user-goal walks under
// integration_test/goals/.
//
// The same shape as player_app/integration_test/goals/lib.dart: the staging
// guard, the test accounts CI passes in as dart defines, `requireAccount`,
// `pumpUntil`, and `Walk`, which numbers the steps, keeps one screenshot per
// step and names the step in a failure message.
//
// One difference: the admin app has no analytics consent gate, so `launchApp`
// has nothing to pre-seed and simply starts the app.

import 'dart:ui' show PlatformDispatcher;

import 'package:admin_app/core/constants/api_constants.dart';
import 'package:admin_app/core/helpers/format_helper.dart';
import 'package:admin_app/core/keys.dart';
import 'package:admin_app/core/widgets/app_loading_indicator.dart';
import 'package:admin_app/features/schedule/presentation/pages/schedule_screen/schedule_date_bar.dart';
import 'package:admin_app/main.dart' as app;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show FocusManager;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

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
  static const String adminEmail = String.fromEnvironment('ADMIN_EMAIL');
  static const String adminPassword = String.fromEnvironment(
    'ADMIN_PASSWORD',
  );

  /// The player account, used by the goal that proves a player is refused here.
  static const String playerEmail = String.fromEnvironment('PLAYER_EMAIL');
  static const String playerPassword = String.fromEnvironment(
    'PLAYER_PASSWORD',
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

/// Launches the app the way a person does.
Future<void> launchApp() async {
  // main() installs Crashlytics as FlutterError.onError and as the platform
  // dispatcher's error handler. Under the integration_test binding that takes
  // every error away from the test: a failing step's reason never reaches
  // walk.log, the framework can only complain that it could not report the
  // error, and the walk then sits until the driver bound. That is why
  // G-ADMIN-02 was a silent red for two runs (48059954043, 48081713048). The
  // walk keeps the binding's own handlers; the app is unchanged.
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


/// Finds every widget whose key starts with [prefix].
///
/// Some keys carry an id the walk cannot know before it has read the board:
/// `schedule.dayTab.<yyyy-MM-dd>`, `schedule.slotMenu.<slot id>`,
/// `bookings.cancelButton.<booking id>`, `users.blockButton.<user id>`.
/// A walk reaches those by their prefix and then reads the id off the widget it
/// found. It never falls back to visible text, which changes with the language
/// and the copy.
Finder byKeyPrefix(String prefix) => find.byWidgetPredicate(
  (widget) =>
      widget.key is ValueKey<String> &&
      (widget.key! as ValueKey<String>).value.startsWith(prefix),
);

/// The key a widget carries, as text.
String keyText(WidgetTester tester, Finder finder) =>
    (tester.widget(finder).key! as ValueKey<String>).value;

/// Signs the staging admin account in and waits for the schedule board.
Future<void> signInAdmin(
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

/// Opens one of the five tabs by its key and waits for a key on that screen.
Future<void> openTab(WidgetTester tester, Key tab, Key landmark) async {
  await tester.tap(find.byKey(tab));
  final opened = await pumpUntil(tester, () => onScreen(landmark));
  expect(
    opened,
    isTrue,
    reason: 'the tab $tab never showed $landmark (waited 30s)',
  );
}

/// Closes the keyboard. A form whose last field was just typed into keeps the soft keyboard up,
/// which covers the bottom of the screen and pushes the submit button out of the viewport; the tap
/// that follows then lands on nothing.
Future<void> dismissKeyboard(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump(const Duration(milliseconds: 300));
}

/// Taps a control that may sit below the fold: a tap on a widget the list has not
/// built, or that sits off screen, does nothing at all.
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(finder);
  await tester.pump();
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
  /// step between them did not move the screen. See the player app's copy of
  /// this helper for why the walk never declares that itself.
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
  /// already on its way out, because the settle advances the app's own animation
  /// clock and the screen would be gone by the capture.
  Future<void> step(
    WidgetTester tester,
    String slug,
    String what,
    Future<void> Function() body, {
    bool settle = true,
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
      // threw.
      debugPrint('$goalId step $_step ($what) FAILED: $error');
      debugPrint('$goalId step $_step ($what) failed at:\n$stack');
      try {
        await _shoot(tester, '$name-failed', settle: settle);
      } catch (_) {
        // The step's own reason is what the log needs.
      }
      fail('$goalId step $_step ($what) failed: $error');
    }
    // A step that left the screen alone carries -still in its name, and only
    // such a picture may repeat the one before it. Any other step whose picture
    // repeats its predecessor's is red in the harness: the shot is then the
    // frame from before the step ran.
    final still = _screenFingerprint(tester) == screenBefore;
    try {
      await _shoot(tester, still ? '$name-still' : name, settle: settle);
    } catch (error) {
      // A picture that throws used to escape the step and reach the test
      // framework, which kept only "it could not report the error". The picture
      // is half the evidence, so losing it fails the step by name instead.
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

  /// Keeps the step's picture.
  ///
  /// Android captures the last frame handed to the image surface, which is the
  /// frame before the one the step just produced, so the shot is taken after the
  /// device has been given a real moment to present the current frame. With
  /// [settle] the frames carry time, which a screen that is animating away
  /// cannot take; see the player app's copy of this helper.
  Future<void> _shoot(
    WidgetTester tester,
    String name, {
    bool settle = true,
  }) async {
    if (settle) {
      // Two real waits: the frame that has to land is often a round trip's
      // worth of work after the step's last assertion.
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

/// Whether [finder] matches anything on screen right now.
bool onScreenFinder(Finder finder) => finder.evaluate().isNotEmpty;

/// Pumps a couple of frames so a tap's animation finishes.
///
/// Unlike `pumpAndSettle` it cannot hang: the schedule board polls on a timer
/// and shows a spinner while it loads, and a walk must fail with a reason, not
/// wait for a screen that never settles.
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

const String slotMenuPrefix = 'schedule.slotMenu.';
const String slotCardPrefix = 'schedule.slotCard.';

/// The ids of the slot cards the board has built, in board order.
///
/// Counts the cards, not their menus. A finished slot has no actions, so its
/// card carries no menu, and counting menus called a board full of finished
/// slots empty (run 48091770032, G-ADMIN-02: seven cards on screen, zero
/// menus, so the walk said the board had no slot card at all).
List<String> builtSlotIds(WidgetTester tester) => byKeyPrefix(slotCardPrefix)
    .evaluate()
    .map(
      (e) => (e.widget.key! as ValueKey<String>).value.substring(
        slotCardPrefix.length,
      ),
    )
    .toList();

/// Opens a slot's action menu, and does not give up when the board reloads
/// underneath the tap.
///
/// The board fetches its day again after every action, and the reload replaces
/// the cards. A menu finder that matched a moment earlier is empty when the
/// reload lands, and the tap then throws "Found 0 widgets": G-ADMIN-07 step 3 on
/// run 48105995677, where the reopen PUT returned 200, the reload arrived while
/// the walk was reaching for the menu, and the walk failed on a tap it had
/// already found once. So the menu is tapped only while it is on screen, and
/// the tap is repeated if a reload takes the card away, until the menu's own
/// items are there.
Future<void> openSlotMenu(WidgetTester tester, String slotId) async {
  final menu = find.byKey(ScheduleKeys.slotMenu(slotId));
  final items = byKeyPrefix('schedule.slotMenuItem.$slotId.');
  for (var attempt = 0; attempt < 5; attempt++) {
    final there = await pumpUntil(
      tester,
      () => menu.evaluate().isNotEmpty,
      timeout: const Duration(seconds: 25),
    );
    if (!there) {
      fail(
        'slot $slotId carries no action menu on the board. The board either '
        'dropped the card or the slot offers no actions at all.',
      );
    }
    await tester.ensureVisible(menu);
    await settle(tester);
    if (menu.evaluate().isEmpty) continue;
    try {
      await tester.tap(menu);
    } catch (_) {
      // A reload replaced the card between the check and the tap: look again.
      continue;
    }
    await settle(tester);
    final opened = await pumpUntil(
      tester,
      () => items.evaluate().isNotEmpty,
      timeout: const Duration(seconds: 10),
    );
    if (opened) return;
  }
  fail('the action menu on slot $slotId never opened');
}

/// Opens a slot's action menu and taps one item, and returns the slot id.
///
/// Which items a menu offers is the board's own statement about the slot: a
/// slot with no booking offers "book", a closed one offers "reopen", a booked
/// one offers "cancelBooking". So a walk asks for the action it needs and takes
/// the first built slot that offers it, rather than guessing at a slot id or
/// reading the status chip's copy.
/// The same search as [tapSlotAction], but a board with nothing in that state answers null instead of
/// failing. G-ADMIN-10 needs it because staging's board is shared: the walks that run before it leave
/// confirmed bookings behind, so the first day it looks at can have no Available slot left.
Future<String?> tryTapSlotAction(
  WidgetTester tester,
  String action, {
  String? onlySlotId,
}) async {
  final ids = onlySlotId != null ? [onlySlotId] : builtSlotIds(tester);
  for (final id in ids) {
    final menu = find.byKey(ScheduleKeys.slotMenu(id));
    if (menu.evaluate().isEmpty) continue;
    await openSlotMenu(tester, id);
    final item = find.byKey(ScheduleKeys.slotMenuItem(id, action));
    if (item.evaluate().isNotEmpty) {
      await tester.tap(item);
      await settle(tester);
      return id;
    }
    // Not this slot: close the menu and look at the next one.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
  }
  return null;
}

Future<String> tapSlotAction(
  WidgetTester tester,
  String action, {
  String? onlySlotId,
}) async {
  final ids = onlySlotId != null ? [onlySlotId] : builtSlotIds(tester);
  for (final id in ids) {
    final menu = find.byKey(ScheduleKeys.slotMenu(id));
    if (menu.evaluate().isEmpty) continue;
    await openSlotMenu(tester, id);
    final item = find.byKey(ScheduleKeys.slotMenuItem(id, action));
    if (item.evaluate().isNotEmpty) {
      await tester.tap(item);
      await settle(tester);
      return id;
    }
    // Not this slot: close the menu and look at the next one.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
  }
  fail(
    'no slot on this board offers "$action" (slots built: $ids). The board '
    'either had no slot in that state or the menu no longer carries the action.',
  );
}

/// Scrolls the date strip to [date], taps that day and waits for the board.
Future<void> openDay(WidgetTester tester, DateTime date) async {
  final day = find.byKey(ScheduleKeys.dayTab(date));
  final strip = find.descendant(
    of: find.byType(ScheduleDateBar),
    matching: find.byType(Scrollable),
  );
  if (day.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      day,
      200,
      scrollable: strip.first,
      maxScrolls: 200,
    );
    await settle(tester);
  }
  await tester.ensureVisible(day);
  await settle(tester);
  await tester.tap(day);
  await settle(tester);
  final loaded = await pumpUntil(
    tester,
    () => !onScreenFinder(find.byType(AppLoadingIndicator)),
    timeout: const Duration(seconds: 25),
  );
  expect(
    loaded,
    isTrue,
    reason: 'the board for ${isoDate(date)} never finished loading',
  );
  await settle(tester);
}

/// Sets one of the slot editor's time tiles through the material time picker.
///
/// The picker has no keys of its own, so the walk drives it the way a person
/// does: switch it to keyboard entry, type the hour and minute, pick AM or PM
/// when the device is on a 12-hour clock, and confirm. Nothing here reads the
/// picker's copy, which changes with the app's language.
Future<void> pickTime(
  WidgetTester tester,
  Key tile,
  int hour24,
  int minute,
) async {
  await tester.tap(find.byKey(tile));
  await settle(tester);
  final dialog = find.byType(TimePickerDialog);
  expect(
    dialog,
    findsOneWidget,
    reason: 'the time picker did not open for $tile',
  );
  final use24 = MediaQuery.of(tester.element(dialog)).alwaysUse24HourFormat;

  final keyboardToggle = find.descendant(
    of: dialog,
    matching: find.byWidgetPredicate(
      (w) =>
          w is IconButton &&
          w.icon is Icon &&
          ((w.icon as Icon).icon == Icons.keyboard_outlined ||
              (w.icon as Icon).icon == Icons.keyboard),
    ),
  );
  if (keyboardToggle.evaluate().isNotEmpty) {
    await tester.tap(keyboardToggle.first);
    await settle(tester);
  }

  final fields = find.descendant(of: dialog, matching: find.byType(TextField));
  expect(
    fields,
    findsWidgets,
    reason: 'the time picker offered no keyboard entry for $tile',
  );
  final hourText = use24
      ? hour24.toString()
      : (hour24 % 12 == 0 ? '12' : (hour24 % 12).toString());
  await tester.enterText(fields.at(0), hourText);
  await tester.enterText(fields.at(1), minute.toString().padLeft(2, '0'));
  await settle(tester);

  if (!use24) {
    final localizations = MaterialLocalizations.of(tester.element(dialog));
    final period = hour24 < 12
        ? localizations.anteMeridiemAbbreviation
        : localizations.postMeridiemAbbreviation;
    final periodButton = find.descendant(
      of: dialog,
      matching: find.text(period),
    );
    expect(
      periodButton,
      findsWidgets,
      reason: 'the time picker has no "$period" control on a 12-hour clock',
    );
    await tester.tap(periodButton.last);
    await settle(tester);
  }

  final buttons = find.descendant(
    of: dialog,
    matching: find.byType(TextButton),
  );
  expect(
    buttons,
    findsWidgets,
    reason: 'the time picker has no confirm button',
  );
  await tester.tap(buttons.last);
  await settle(tester);
  expect(
    dialog,
    findsNothing,
    reason: 'the time picker stayed open after it was confirmed',
  );
}

/// Opens the first day from [fromOffset] ahead that carries no slot at all, and
/// returns it.
///
/// The goal that adds a slot by hand starts from "a time on the board that has
/// no slot". Inside the generated window every start time in the pitch's hours
/// already has one, so the walk uses a day past the window, where nothing is
/// generated. The search is bounded and fails loudly rather than adding a slot
/// on top of an existing one.
Future<DateTime> openEmptyDay(
  WidgetTester tester, {
  int fromOffset = 80,
}) async {
  final today = FormatHelper.pitchNowDate();
  for (var offset = fromOffset; offset <= 89; offset++) {
    final day = today.add(Duration(days: offset));
    await openDay(tester, day);
    if (builtSlotIds(tester).isEmpty) return day;
  }
  fail(
    'every day from +$fromOffset to +89 ahead already has slots, so there is no '
    'empty day to add one to',
  );
}

/// Adds a slot on the day the board is showing, and returns its id.
Future<String> createSlot(
  WidgetTester tester, {
  required int startHour,
  required int startMinute,
  required int endHour,
  required int endMinute,
  required String price,
}) async {
  final before = builtSlotIds(tester).toSet();
  await tester.tap(find.byKey(ScheduleKeys.addSlotFab));
  await settle(tester);
  expect(
    onScreen(SlotEditorKeys.startTimeTile),
    isTrue,
    reason: 'the add-slot button did not open the slot editor',
  );
  await pickTime(tester, SlotEditorKeys.startTimeTile, startHour, startMinute);
  await pickTime(tester, SlotEditorKeys.endTimeTile, endHour, endMinute);
  await tester.enterText(find.byKey(SlotEditorKeys.priceField), price);
  await settle(tester);
  await tester.tap(find.byKey(SlotEditorKeys.saveButton));
  final closed = await pumpUntil(
    tester,
    () =>
        onScreen(ScheduleKeys.generateButton) &&
        !onScreen(SlotEditorKeys.startTimeTile),
    timeout: const Duration(seconds: 30),
  );
  expect(
    closed,
    isTrue,
    reason: 'the slot editor never closed after Save: the API refused the slot '
        'or the save never finished',
  );
  final appeared = await pumpUntil(
    tester,
    () => builtSlotIds(tester).any((id) => !before.contains(id)),
    timeout: const Duration(seconds: 25),
  );
  expect(appeared, isTrue, reason: 'the board never showed the new slot card');
  await settle(tester);
  final created = builtSlotIds(tester).firstWhere((id) => !before.contains(id));
  // Recorded in the walk log so the harness can delete the slot even when the
  // walk fails before its own cleanup step: a failed walk used to leave its slot
  // on staging, and those orphans narrow the days the walks can use.
  debugPrint('== harness: created slot $created');
  return created;
}

/// Deletes a slot the walk itself created: edit, Delete, confirm.
///
/// A slot can be deleted only while it has no booking at all, so this is for the
/// slots a walk adds and nothing else. Leaving one behind would put the next run
/// in conflict with it.
Future<void> deleteSlot(WidgetTester tester, String slotId) async {
  await tapSlotAction(tester, 'edit', onlySlotId: slotId);
  await settle(tester);
  expect(
    onScreen(SlotEditorKeys.deleteButton),
    isTrue,
    reason: 'the slot editor opened without a Delete button',
  );
  await tapVisible(tester, find.byKey(SlotEditorKeys.deleteButton));
  await settle(tester);
  expect(
    onScreen(DialogKeys.confirmButton),
    isTrue,
    reason: 'Delete deleted the slot without asking first',
  );
  await tester.tap(find.byKey(DialogKeys.confirmButton));
  final gone = await pumpUntil(
    tester,
    () => !builtSlotIds(tester).contains(slotId),
    timeout: const Duration(seconds: 25),
  );
  expect(gone, isTrue, reason: 'the slot $slotId is still on the board');
  await settle(tester);
}
