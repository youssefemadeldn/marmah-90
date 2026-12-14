// G-PLAYER-33: Delete my own account.
//
// From tests/goals/player-app-goals.md (frozen; the goal was added on the
// owner's approval of 2026-12-08, recorded in tests/goals/README.md):
//   Start: signed in, on Profile, an account whose only bookings are its own.
//   1. Player: taps "Delete my account" at the bottom of Profile.
//   2. Player: reads what will be removed and confirms.
//   End, on screen: the sign-in screen; the account no longer signs in.
//   End, in the data: the AspNetUsers row and its UserNotifications, Bookings,
//   RefreshTokens, PasswordResetTokens and DeviceTokens rows are gone.
//
// The account is the walk's own, thrown away at the end of it. The goal's note
// asks for an account of its own per run rather than the shared staging player;
// this walk makes that account through the app's own registration screen instead
// of a seed step, so no throwaway credential has to be passed in or stored. The
// email and phone carry the run's own stamp, so two runs can never collide.
//
// What this walk cannot see: the rows in the database. The end-in-the-data half
// is covered by AccountDeletionTests in the API, not here; this walk asserts what
// a person sees, including that the account cannot sign in afterwards.

import 'package:flutter/widgets.dart' show Offset, Scrollable;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:player_app/core/keys.dart';

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-PLAYER-33 deletes the account it signs in with', (tester) async {
    assertStagingBuild();
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-PLAYER-33');

    final stamp = DateTime.now().millisecondsSinceEpoch.toString();
    final email = 'walk-g-player-33-$stamp@example.test';
    final phone = '+2010${stamp.substring(stamp.length - 8)}';
    const password = 'Walk-Passw0rd!';

    await walk.step(
      tester,
      'signed-out',
      'The app opens signed out, with no account of this run yet',
      () async {
        await launchApp();
        await enterFirstClub(tester);
        final arrived = await pumpUntil(
          tester,
          () => onScreen(LoginKeys.emailField),
        );
        expect(
          arrived,
          isTrue,
          reason: 'the sign-in screen never came up on a fresh install',
        );
        expect(
          onScreen(ShellKeys.navBar),
          isFalse,
          reason: 'a session was already stored, so this is not a signed-out '
              'start',
        );
      },
    );

    await walk.step(
      tester,
      'register-opened',
      'Player opens "Create account"',
      () async {
        await tester.tap(find.byKey(LoginKeys.createAccountButton));
        final opened = await pumpUntil(
          tester,
          () => onScreen(RegisterKeys.fullNameField),
        );
        expect(
          opened,
          isTrue,
          reason: 'the "Create account" button did not open the registration '
              'form',
        );
      },
    );

    await walk.step(
      tester,
      'typed',
      "Player fills the registration form for this run's own account",
      () async {
        await tester.enterText(
          find.byKey(RegisterKeys.fullNameField),
          'Walk Goal 33',
        );
        await tester.enterText(find.byKey(RegisterKeys.nicknameField), 'goal33');
        await tester.enterText(find.byKey(RegisterKeys.phoneField), phone);
        await tester.enterText(find.byKey(RegisterKeys.emailField), email);
        await tester.enterText(
          find.byKey(RegisterKeys.passwordField),
          password,
        );
        await tester.pump();
        expect(
          onScreen(RegisterKeys.submitButton),
          isTrue,
          reason: 'the submit button left the form while it was being filled',
        );
      },
    );

    await walk.step(
      tester,
      'signed-in',
      'Player creates the account and lands signed in',
      () async {
        // The form is filled, so the keyboard is up, and its insets push the
        // submit button out of the form's built range: the finder then finds
        // nothing at all and the tap throws (run 48081713048, this step). The
        // form scrolls, so scroll it until the button is built, then tap the
        // button that was found.
        final submit = find.byKey(RegisterKeys.submitButton);
        if (submit.evaluate().isEmpty) {
          await tester.dragUntilVisible(
            submit,
            find.byType(Scrollable).first,
            const Offset(0, -200),
          );
        }
        expect(
          onScreen(RegisterKeys.submitButton),
          isTrue,
          reason: 'the submit button is not on the form after scrolling to it',
        );
        await tester.tap(find.byKey(RegisterKeys.submitButton));
        final signedIn = await pumpUntil(
          tester,
          () => onScreen(ShellKeys.navBar),
          timeout: const Duration(seconds: 45),
        );
        expect(
          signedIn,
          isTrue,
          reason: 'the app never signed the new account in: the staging API '
              'refused the registration or it never finished',
        );
      },
    );

    await walk.step(
      tester,
      'delete-asked',
      'Player opens Profile and taps "Delete my account"',
      () async {
        await tester.tap(find.byKey(ShellKeys.profileTab));
        final onProfile = await pumpUntil(
          tester,
          () => onScreen(ProfileKeys.notificationsTile),
        );
        expect(
          onProfile,
          isTrue,
          reason: 'the Profile tab never came up',
        );
        // The delete row is the last thing on Profile, under the logout button,
        // and Profile is a lazy ListView: off the screen it is not built at all,
        // so finding it means scrolling to it the way a person does (run
        // 48091770032, this step: "the Profile screen never showed the delete
        // row").
        final deleteTile = find.byKey(ProfileKeys.deleteAccountTile);
        if (deleteTile.evaluate().isEmpty) {
          await tester.dragUntilVisible(
            deleteTile,
            find.byType(Scrollable).first,
            const Offset(0, -250),
          );
        }
        expect(
          onScreen(ProfileKeys.deleteAccountTile),
          isTrue,
          reason: 'the Profile screen never showed the delete row, even after '
              'scrolling to the bottom of it',
        );
        await tester.ensureVisible(find.byKey(ProfileKeys.deleteAccountTile));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.byKey(ProfileKeys.deleteAccountTile));
        final asked = await pumpUntil(
          tester,
          () => onScreen(DialogKeys.confirmButton),
        );
        expect(
          asked,
          isTrue,
          reason: 'deleting the account asked nothing before it deleted it',
        );
      },
    );

    await walk.step(
      tester,
      'deleted',
      'Player confirms, and the app is back at the sign-in screen',
      () async {
        await tester.tap(find.byKey(DialogKeys.confirmButton));
        final back = await pumpUntil(
          tester,
          () => onScreen(LoginKeys.emailField),
          timeout: const Duration(seconds: 45),
        );
        expect(
          back,
          isTrue,
          reason: 'the app did not return to the sign-in screen after the '
              'account was deleted',
        );
        expect(
          onScreen(ShellKeys.navBar),
          isFalse,
          reason: 'the signed-in shell is still up after the account was deleted',
        );
      },
    );

    await walk.step(
      tester,
      'refused',
      'The deleted account cannot sign in any more',
      () async {
        await tester.enterText(find.byKey(LoginKeys.emailField), email);
        await tester.enterText(find.byKey(LoginKeys.passwordField), password);
        await tester.pump();
        await tester.tap(find.byKey(LoginKeys.signInButton));
        await tester.pump();
        // The refusal comes back from the API; give it the time a request needs
        // rather than reading the screen the instant after the tap.
        await Future<void>.delayed(const Duration(seconds: 12));
        await tester.pump();
        expect(
          onScreen(LoginKeys.emailField),
          isTrue,
          reason: 'the app left the sign-in screen for an account that no '
              'longer exists',
        );
        expect(
          onScreen(ShellKeys.navBar),
          isFalse,
          reason: 'the deleted account was signed in again',
        );
      },
    );
  });
}
