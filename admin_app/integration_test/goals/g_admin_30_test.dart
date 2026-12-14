// G-ADMIN-30: An account that is not a club admin is refused, and a club can apply.
//
// From tests/goals/admin-app-goals.md (G-ADMIN-30, added with phase C):
//   Roles: Player, then a club applicant with no account
//   1. Player: signs in with the player account.
//   2. Player: reads the refusal.
//   3. Applicant: taps "Register your club" on the sign-in screen.
//   4. Applicant: fills the form and submits.
//   5. Applicant: reads the confirmation and goes back to sign-in.
//   End, in the data: no session for the player; one PENDING club with the
//   applicant's details, and one audit row for the submission.
//
// The player account is the staging player account CI hands in as dart defines
// (PLAYER_EMAIL, PLAYER_PASSWORD). Nothing is written in this file or printed.
//
// This walk signs nobody in successfully. It leaves one PENDING club on staging,
// named with the run's own timestamp so two runs cannot collide.
//
// Run it with:
//   scripts/emulator-walk.sh admin_app \
//     integration_test/goals/g_admin_30_test.dart admin-G-ADMIN-30 \
//     com.marmah90.admin.staging

import 'package:admin_app/core/keys.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-ADMIN-30 refuses a player and lets a club apply', (
    tester,
  ) async {
    assertStagingBuild();
    final email = requireAccount('PLAYER_EMAIL', TestAccounts.playerEmail);
    final password = requireAccount(
      'PLAYER_PASSWORD',
      TestAccounts.playerPassword,
    );
    await binding.convertFlutterSurfaceToImage();

    final walk = Walk(binding, 'G-ADMIN-30');
    final stamp = DateTime.now().millisecondsSinceEpoch;

    await walk.step(
      tester,
      'sign-in-screen',
      'The app opens on the sign-in screen with the way in to apply',
      () async {
        await launchApp();
        final arrived = await pumpUntil(
          tester,
          () => onScreen(LoginKeys.emailField),
        );
        expect(
          arrived,
          isTrue,
          reason: 'the app never reached the sign-in screen (waited 30s for '
              '${LoginKeys.emailField})',
        );
        expect(
          onScreen(LoginKeys.registerClub),
          isTrue,
          reason: 'the sign-in screen carries no way to register a club, so an '
              'applicant with no account has nowhere to go',
        );
      },
    );

    await walk.step(
      tester,
      'player-refused',
      "A player's credentials are refused with the reason",
      () async {
        await tester.enterText(find.byKey(LoginKeys.emailField), email);
        await tester.enterText(find.byKey(LoginKeys.passwordField), password);
        await tester.pump();
        await tester.tap(find.byKey(LoginKeys.signInButton));
        final refused = await pumpUntil(
          tester,
          () => onScreen(ScheduleKeys.generateButton),
          timeout: const Duration(seconds: 20),
        );
        expect(
          refused,
          isFalse,
          reason: 'a player signed in to the admin app: the role gate let a '
              'PLAYER through',
        );
        expect(
          onScreen(LoginKeys.emailField),
          isTrue,
          reason: 'the sign-in screen went away after a refusal, which leaves '
              'the person with no message and no way back',
        );
      },
    );

    await walk.step(
      tester,
      'register-open',
      'The applicant opens Register Your Club',
      () async {
        await tester.tap(find.byKey(LoginKeys.registerClub));
        final opened = await pumpUntil(
          tester,
          () => onScreen(RegisterClubKeys.clubName),
          timeout: const Duration(seconds: 20),
        );
        expect(
          opened,
          isTrue,
          reason: 'the register screen never opened (waited 20s for '
              '${RegisterClubKeys.clubName})',
        );
      },
    );

    await walk.step(
      tester,
      'register-filled',
      'The applicant fills the form',
      () async {
        await tester.enterText(
          find.byKey(RegisterClubKeys.clubName),
          'Walk Club $stamp',
        );
        await tester.enterText(
          find.byKey(RegisterClubKeys.phone),
          '01000000000',
        );
        await tester.enterText(
          find.byKey(RegisterClubKeys.address),
          '12 Walk Street',
        );
        await tester.enterText(find.byKey(RegisterClubKeys.city), 'Cairo');
        await tester.enterText(
          find.byKey(RegisterClubKeys.contactName),
          'Walk Applicant',
        );
        await tester.enterText(
          find.byKey(RegisterClubKeys.contactEmail),
          'walk$stamp@example.test',
        );
        await tester.enterText(
          find.byKey(RegisterClubKeys.note),
          'G-ADMIN-30 walk',
        );
        await dismissKeyboard(tester);
        await tester.pump();
        expect(
          onScreen(RegisterClubKeys.submit),
          isTrue,
          reason: 'the submit button left the screen while the form was filled',
        );
      },
    );

    await walk.step(
      tester,
      'submitted',
      'The applicant submits and reads the confirmation',
      () async {
        // The submit button sits below the fold on a phone once the keyboard has
        // been up, and a tap on a widget that is off screen does nothing at all:
        // the first run of this goal tapped empty space and then waited thirty
        // seconds for a confirmation that was never asked for (run 49244202010).
        await dismissKeyboard(tester);
        await tapVisible(tester, find.byKey(RegisterClubKeys.submit));
        final confirmed = await pumpUntil(
          tester,
          () => onScreen(RegisterClubKeys.backToSignIn),
          timeout: const Duration(seconds: 30),
        );
        expect(
          confirmed,
          isTrue,
          reason: 'the confirmation never appeared after submitting (waited 30s '
              'for ${RegisterClubKeys.backToSignIn}). The staging API refused '
              'the application or the screen stayed on the form.',
        );
      },
    );

    await walk.step(
      tester,
      'back-to-sign-in',
      'The applicant goes back to sign in',
      () async {
        await tapVisible(tester, find.byKey(RegisterClubKeys.backToSignIn));
        final back = await pumpUntil(
          tester,
          () => onScreen(LoginKeys.emailField),
          timeout: const Duration(seconds: 20),
        );
        expect(
          back,
          isTrue,
          reason: 'going back from the confirmation did not return to sign-in '
              '(waited 20s for ${LoginKeys.emailField})',
        );
      },
    );
  });
}
