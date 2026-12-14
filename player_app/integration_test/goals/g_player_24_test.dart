// G-PLAYER-24: Sign out.
//
// From tests/goals/player-app-goals.md (frozen, owner-approved 2026-12-07):
//   Roles: Player; seen by: -
//   Start: signed in, with a live hold maybe.
//   1. Player: opens Profile and taps "Log out".
//   2. Player: confirms.
//   End, on screen: the sign-in screen.
//   End, in the data: that refresh token revoked; the device token unregistered
//   from DeviceTokens.
//
// The app's own sign-in screen is the end state the walk can see. The refresh
// token being revoked and the device token being unregistered are server rows,
// and a walk asserts what is on screen and nothing beyond it, so those are not
// claimed here: the sign-out itself is what is walked.
//
// This walk leaves the device signed out, so it runs last in its job.
//
// Run it with:
//   scripts/emulator-walk.sh player_app \
//     integration_test/goals/g_player_24_test.dart player-G-PLAYER-24 \
//     com.marmah90.player.staging

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:player_app/core/keys.dart';

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-PLAYER-24 signs out', (tester) async {
    assertStagingBuild();
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-PLAYER-24');

    await walk.step(
      tester,
      'signed-in',
      'Player is signed in and the shell is up',
      () async {
        await launchApp();
        await enterFirstClub(tester);
        await registerWalkAccount(tester, 'G-PLAYER-24');
      },
    );

    await walk.step(
      tester,
      'profile',
      'Player opens Profile',
      () async {
        await openProfile(tester);
        // The log out button is the last row on Profile, and the list is lazy:
        // a row far below the fold is not in the tree at all, so the check only
        // means something once the list has been scrolled to it. The English
        // rows wrap where the Arabic ones do not, which put the row out of
        // reach on run 48264375466 and failed this step 30s after Profile
        // opened. Scroll first, then check.
        final button = find.byKey(ProfileKeys.logoutButton);
        final from =
            tester.getCenter(find.byKey(ProfileKeys.notificationsTile));
        for (var attempt = 0; attempt < 8; attempt++) {
          if (button.evaluate().isNotEmpty) break;
          await tester.dragFrom(from, const Offset(0, -240));
          await tester.pump(const Duration(milliseconds: 300));
        }
        final shown = await pumpUntil(
          tester,
          () => onScreen(ProfileKeys.logoutButton),
        );
        expect(
          shown,
          isTrue,
          reason: 'Profile shows no log out button (scrolled the profile list '
              'and waited 30s for ${ProfileKeys.logoutButton})',
        );
      },
    );

    await walk.step(
      tester,
      'asked',
      'Player taps "Log out" and the app asks before it signs out',
      () async {
        // The log out button is the last thing on Profile and sits below the
        // fold on this device, so the tap has to scroll it into view first: a
        // tap that misses does nothing and the confirmation never appears.
        await tapVisible(tester, find.byKey(ProfileKeys.logoutButton));
        final asked = await pumpUntil(
          tester,
          () => onScreen(DialogKeys.confirmButton),
        );
        expect(
          asked,
          isTrue,
          reason: 'tapping Log out did not ask for confirmation (waited 30s '
              'for ${DialogKeys.confirmButton})',
        );
        // Nothing has happened yet: the shell is still there behind the dialog.
        expect(
          onScreen(ShellKeys.navBar),
          isTrue,
          reason: 'the app left the shell before the confirmation was answered',
        );
      },
    );

    await walk.step(
      tester,
      'signed-out',
      'Player confirms, and the app lands on the sign-in screen',
      () async {
        await tester.tap(find.byKey(DialogKeys.confirmButton));
        final signedOut = await pumpUntil(
          tester,
          () => onScreen(LoginKeys.emailField),
          timeout: const Duration(seconds: 45),
        );
        expect(
          signedOut,
          isTrue,
          reason: 'the sign-in screen never came up after confirming log out '
              '(waited 45s for ${LoginKeys.emailField})',
        );
        expect(
          onScreen(ShellKeys.navBar),
          isFalse,
          reason: 'the shell is still on screen, so the app is still signed in',
        );
      },
    );
  });
}
