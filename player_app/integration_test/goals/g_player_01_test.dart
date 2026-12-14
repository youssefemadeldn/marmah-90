// G-PLAYER-01: Open the app for the first time and land on sign-in.
//
// From tests/goals/player-app-goals.md (frozen, owner-approved 2026-12-07):
//   Roles: Player
//   Start: app freshly installed, no session stored, device online.
//   1. Player opens the app.
//   2. Player waits for the brand intro.
//   3. Player arrives at the sign-in screen.
//   End, on screen: the animated brand splash, then the sign-in screen with
//   email, password, "Forgot password", "Sign in" and "Create account".
//   End, in the data: no new rows.
//
// Driven only through the keys in lib/core/keys.dart, never through visible
// text. The start state is the harness's job: scripts/emulator-walk.sh
// uninstalls the app before the run, so nothing is stored on the device, and
// launchApp pre-seeds the analytics consent choice so the dialog that a fresh
// install shows a few seconds later never lands inside this goal (that dialog is
// G-PLAYER-31).
//
// This walk creates no data on staging and signs nobody in.
//
// Run it with:
//   scripts/emulator-walk.sh player_app \
//     integration_test/goals/g_player_01_test.dart player-G-PLAYER-01 \
//     com.marmah90.player.staging

import 'package:flutter/widgets.dart' show Key;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:player_app/core/keys.dart';

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-PLAYER-01 first launch lands on the sign-in screen', (
    tester,
  ) async {
    assertStagingBuild();
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-PLAYER-01');

    // No screenshot on this step: reading a picture back from the device takes
    // longer than the native launch window lives, so the shot would always be
    // the brand intro behind it. The launch window is in run.mp4, and the next
    // step's screenshot is the intro the goal names.
    // Whether the brand intro was on screen at launch. It is read in the launch step, not in the
    // step that asserts it: the intro hands over to sign-in on its own, and by the time the later
    // step runs the walk has already been through the marketplace and the intro is gone (run
    // 49247668288 waited five seconds for it and found the app already past it).
    var introSeen = false;

    await walk.step(
      tester,
      'launch',
      'Player opens the app',
      () async {
        await launchApp();
        introSeen = await pumpUntil(
          tester,
          () => onScreen(SplashKeys.screen),
          timeout: const Duration(seconds: 20),
        );
        await enterFirstClub(tester);
        await tester.pump();
      },
      shoot: false,
    );

    // The brand intro is the one screen here that is already leaving: it hands
    // over to sign-in on its own. Its picture is taken without pumping time onto
    // the app's clock, or the capture would land on the sign-in screen instead.
    await walk.step(
      tester,
      'splash',
      'Player waits for the brand intro',
      () async {
        // The intro is on screen from the app's first frame, which lands a
        // moment after main() returns, so this waits for it instead of reading
        // the tree once.
        expect(
          introSeen,
          isTrue,
          reason: 'the brand splash never came up after launch (waited 20s for '
              '${SplashKeys.screen}, read in the launch step)',
        );
      },
      settle: false,
    );

    await walk.step(
      tester,
      'sign-in',
      'Player arrives at the sign-in screen',
      () async {
        final arrived = await pumpUntil(
          tester,
          () => onScreen(LoginKeys.emailField),
        );
        expect(
          arrived,
          isTrue,
          reason: 'the app never reached the sign-in screen after the brand '
              'intro (waited 30s for ${LoginKeys.emailField})',
        );
        expect(
          onScreen(SplashKeys.screen),
          isFalse,
          reason: 'the brand splash is still on screen behind the sign-in screen',
        );

        // The end state the goals file asks for, element by element, by key.
        final endState = <Key, String>{
          LoginKeys.emailField: 'the email field',
          LoginKeys.passwordField: 'the password field',
          LoginKeys.forgotPasswordButton: 'the "Forgot password" button',
          LoginKeys.signInButton: 'the "Sign in" button',
          LoginKeys.createAccountButton: 'the "Create account" button',
        };
        for (final entry in endState.entries) {
          expect(
            onScreen(entry.key),
            isTrue,
            reason: 'the sign-in screen is missing ${entry.value} '
                '(${entry.key})',
          );
        }
      },
    );
  });
}
