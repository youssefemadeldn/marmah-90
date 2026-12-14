// G-PLAYER-20: Turn push notifications on and send a test notification.
//
// From tests/goals/player-app-goals.md (frozen, owner-approved 2026-12-07):
//   Roles: Player; seen by: -
//   Start: fresh app state so the system permission dialog appears; signed in;
//   notifications not yet allowed.
//   1. Player: opens Profile, then Notifications.
//   2. Player: in the diagnostics card, taps "Enable" (or "Open settings" after
//      a denial) and answers the system dialog.
//   3. Player: taps "Send test".
//   End, on screen: the diagnostics line reads permission Allowed and registered
//   Yes; a notification arrives with "If you can read this, notifications work.";
//   the snackbar reports it was sent.
//   End, in the data: one DeviceTokens row for that user with the FCM token.
//   Note: FCM on an emulator needs Google Play services and the staging Firebase
//   project; if the token never arrives, this goal is a prerequisite gap, not an
//   app failure.
//
// THE HARNESS GRANTS THE PERMISSION, NOT THE USER. The system permission dialog
// is a native Android window, so a widget walk cannot answer it, and driving it
// blind is not evidence. scripts/emulator-walk.sh grants POST_NOTIFICATIONS with
// adb before this walk starts (GRANT_NOTIFICATIONS=1), and the goal's note says
// so. What this walk then proves is the part the app owns: with the permission
// held, the diagnostics card offers "Send test" (which the app only shows when
// the permission is granted), the app asks the backend to send, and the backend
// reports it sent to a registered device.
//
// The notification arriving on the device is checked outside the app, by the
// walk script, against the device's own notification list
// (CHECK_NOTIFICATION_TEXT), because a system notification is not in the widget
// tree.
//
// This walk signs the staging player account in and leaves a DeviceTokens row
// behind, which is what the goal says it does.
//
// Run it with:
//   GRANT_NOTIFICATIONS=1 \
//   CHECK_NOTIFICATION_TEXT='If you can read this' \
//   scripts/emulator-walk.sh player_app \
//     integration_test/goals/g_player_20_test.dart player-G-PLAYER-20 \
//     com.marmah90.player.staging

import 'package:flutter/widgets.dart' show Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart' show SnackBar;
import 'package:player_app/core/keys.dart';
import 'package:player_app/l10n/app_strings.dart';

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-PLAYER-20 sends a test notification', (tester) async {
    assertStagingBuild();
    final email = requireAccount('PLAYER_EMAIL', TestAccounts.playerEmail);
    final password = requireAccount(
      'PLAYER_PASSWORD',
      TestAccounts.playerPassword,
    );
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-PLAYER-20');
    const strings = AppStrings();

    await walk.step(
      tester,
      'signed-in',
      'Player is signed in and the shell is up',
      () async {
        await launchApp();
        await enterFirstClub(tester);
        final arrived = await pumpUntil(
          tester,
          () => onScreen(LoginKeys.emailField),
        );
        expect(arrived, isTrue, reason: 'the sign-in screen never came up');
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
          reason: 'the app never signed in (waited 45s for '
              '${ShellKeys.navBar}); the staging API refused the account or '
              'the sign-in did not complete',
        );
      },
    );

    await walk.step(
      tester,
      'notifications',
      'Player opens Profile, then Notifications',
      () async {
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
        await tester.tap(find.byKey(ProfileKeys.notificationsTile));
        final screen = await pumpUntil(
          tester,
          () => onScreen(NotificationsKeys.sendTestButton),
          timeout: const Duration(seconds: 45),
        );
        // The app shows "Send test" only when the permission is granted and
        // "Enable" otherwise, so this is the permission reading, by key.
        expect(
          screen,
          isTrue,
          reason: 'the diagnostics card does not offer "Send test" (waited 45s '
              'for ${NotificationsKeys.sendTestButton}), so the app does not '
              'see the notification permission as granted. The harness grants '
              'it with adb; if that did not happen the walk cannot say anything '
              'about push.',
        );
      },
    );

    await walk.step(
      tester,
      'test-sent',
      'Player taps "Send test" and the app reports it was sent',
      () async {
        await tester.tap(find.byKey(NotificationsKeys.sendTestButton));
        final snack = await pumpUntil(
          tester,
          () => find.byType(SnackBar).evaluate().isNotEmpty,
          timeout: const Duration(seconds: 45),
        );
        expect(
          snack,
          isTrue,
          reason: 'the app said nothing after "Send test" (waited 45s for a '
              'snack bar)',
        );
        final said = tester
            .widgetList<Text>(
              find.descendant(
                of: find.byType(SnackBar),
                matching: find.byType(Text),
              ),
            )
            .map((text) => text.data ?? '')
            .where((text) => text.isNotEmpty)
            .join(' ');
        // The app's own three outcomes: sent, no registered device, send failed.
        // Anything but "sent" is a finding about the token, not a pass.
        expect(
          said,
          strings.pushTestSent,
          reason: 'the app answered "$said" instead of "${strings.pushTestSent}", '
              'so the backend had no device token for this account or the send '
              'failed',
        );
      },
    );
  });
}
