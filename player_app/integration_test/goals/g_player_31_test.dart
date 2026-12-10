// G-PLAYER-31: Accept the analytics consent on first launch.
//
// From tests/goals/player-app-goals.md (frozen; G-PLAYER-31 added on the
// owner's word 2026-12-07):
//   Roles: Player
//   Start: app freshly installed, no session stored, no consent choice stored,
//   device online.
//   1. Player opens the app and lands on the sign-in screen.
//   2. A few seconds later the analytics consent dialog appears over it.
//   3. Player taps "Allow".
//   End, on screen: the dialog is gone and the sign-in screen is still there;
//   the choice is stored, so the dialog does not come back.
//   End, in the data: the choice is stored on the device; no server row.
//
// This is the one goal that owns the consent dialog, so it launches the app
// without the harness pre-seeding the choice (launchApp with
// acceptAnalyticsConsent: false). Every other goal gets the seeded choice and
// never sees the dialog.
//
// The start state is the harness's job: scripts/emulator-walk.sh uninstalls the
// app before the run, so nothing is stored on the device.
//
// Run it with:
//   scripts/emulator-walk.sh player_app \
//     integration_test/goals/g_player_31_test.dart player-G-PLAYER-31 \
//     com.marmah90.player.staging

import 'package:flutter/widgets.dart' show Key;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:player_app/core/keys.dart';

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-PLAYER-31 first launch asks for analytics consent', (
    tester,
  ) async {
    assertStagingBuild();
    await binding.convertFlutterSurfaceToImage();

    final walk = Walk(binding, 'G-PLAYER-31');

    await walk.step(
      tester,
      'launch',
      'Player opens the app for the first time',
      () async {
        // No consent choice seeded: this goal owns the dialog.
        await launchApp(acceptAnalyticsConsent: false);
        await tester.pump();
      },
    );

    await walk.step(
      tester,
      'sign-in',
      'Player lands on the sign-in screen',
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
      },
    );

    await walk.step(
      tester,
      'consent-dialog',
      'the analytics consent dialog appears over the sign-in screen',
      () async {
        final appeared = await pumpUntil(
          tester,
          () => onScreen(DialogKeys.confirmButton) &&
              onScreen(DialogKeys.cancelButton),
          timeout: const Duration(seconds: 20),
        );
        expect(
          appeared,
          isTrue,
          reason: 'the analytics consent dialog never appeared within 20s of '
              'the first frame on a fresh install with no stored choice '
              '(${DialogKeys.confirmButton}, ${DialogKeys.cancelButton})',
        );
        expect(
          onScreen(LoginKeys.emailField),
          isTrue,
          reason: 'the consent dialog did not appear over the sign-in screen: '
              'the sign-in screen is no longer behind it',
        );
      },
    );

    await walk.step(
      tester,
      'allow',
      'Player taps Allow and the app carries on',
      () async {
        await tester.tap(find.byKey(DialogKeys.confirmButton));
        final dismissed = await pumpUntil(
          tester,
          () => !onScreen(DialogKeys.confirmButton) &&
              !onScreen(DialogKeys.cancelButton),
          timeout: const Duration(seconds: 10),
        );
        expect(
          dismissed,
          isTrue,
          reason: 'the consent dialog is still on screen after tapping Allow',
        );

        // The sign-in screen the goal ends on, element by element, by key.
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
            reason: 'after accepting the consent the sign-in screen is missing '
                '${entry.value} (${entry.key})',
          );
        }
      },
    );
  });
}
