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

import 'package:admin_app/core/constants/api_constants.dart';
import 'package:admin_app/core/keys.dart';
import 'package:admin_app/main.dart' as app;
import 'package:flutter/widgets.dart' show Key, ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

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
  await app.main();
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
    try {
      await body();
    } catch (error) {
      await _shoot(tester, '$name-failed', settle: settle);
      fail('$goalId step $_step ($what) failed: $error');
    }
    await _shoot(tester, name, settle: settle);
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
      await tester.pump(const Duration(milliseconds: 120));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 120));
    } else {
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    await binding.takeScreenshot(name);
  }
}
