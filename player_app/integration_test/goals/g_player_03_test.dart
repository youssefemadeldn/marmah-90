// G-PLAYER-03: Sign in with email and password.
//
// From tests/goals/player-app-goals.md (frozen, owner-approved 2026-12-07):
//   Roles: Player
//   Start: not signed in; an existing player account.
//   1. Player: types email and password.
//   2. Player: taps "Sign in".
//   End, on screen: home screen with slots for today.
//   End, in the data: a new RefreshTokens row for that user; access token
//   accepted by GET /me.
//
// The account is the staging player account CI hands in as dart defines from
// repository secrets (PLAYER_EMAIL, PLAYER_PASSWORD). No credential is written
// in this file, printed in a log or kept in an artifact; a walk that cannot read
// them refuses to run instead of skipping the goal.
//
// This walk signs one player in on staging and leaves one refresh token behind.
//
// Run it with:
//   scripts/emulator-walk.sh player_app \
//     integration_test/goals/g_player_03_test.dart player-G-PLAYER-03 \
//     com.marmah90.player.staging

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:player_app/core/keys.dart';

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-PLAYER-03 signs in with email and password', (tester) async {
    assertStagingBuild();
    final email = requireAccount('PLAYER_EMAIL', TestAccounts.playerEmail);
    final password = requireAccount(
      'PLAYER_PASSWORD',
      TestAccounts.playerPassword,
    );
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-PLAYER-03');

    // The goal's start state: not signed in, so the app opens on sign-in. The
    // harness uninstalls the app first, so no session is stored.
    await walk.step(
      tester,
      'sign-in-screen',
      'Player starts signed out on the sign-in screen',
      () async {
        await launchApp();
        final arrived = await pumpUntil(
          tester,
          () => onScreen(LoginKeys.emailField),
        );
        expect(
          arrived,
          isTrue,
          reason: 'the app never reached the sign-in screen from a fresh '
              'install (waited 30s for ${LoginKeys.emailField})',
        );
        expect(
          onScreen(ShellKeys.navBar),
          isFalse,
          reason: 'the app is already inside the signed-in shell, so this is '
              'not a signed-out start',
        );
      },
    );

    await walk.step(
      tester,
      'typed',
      'Player types email and password',
      () async {
        await tester.enterText(find.byKey(LoginKeys.emailField), email);
        await tester.enterText(find.byKey(LoginKeys.passwordField), password);
        await tester.pump();
        expect(
          onScreen(LoginKeys.signInButton),
          isTrue,
          reason: 'the "Sign in" button left the screen while the credentials '
              'were being typed',
        );
      },
    );

    await walk.step(
      tester,
      'signed-in',
      'Player taps "Sign in" and lands on the home board',
      () async {
        await tester.tap(find.byKey(LoginKeys.signInButton));
        final signedIn = await pumpUntil(
          tester,
          () => onScreen(ShellKeys.navBar),
          timeout: const Duration(seconds: 45),
        );
        expect(
          signedIn,
          isTrue,
          reason: 'the app stayed on the sign-in screen after "Sign in" '
              '(waited 45s for ${ShellKeys.navBar}). The staging API refused '
              'this account or the sign-in never completed.',
        );
        expect(
          onScreen(LoginKeys.emailField),
          isFalse,
          reason: 'the sign-in screen is still on screen next to the shell',
        );

        // Phase C makes the marketplace the front door: sign-in lands on the club list, and the
        // board is one tap in.
        await enterFirstClub(tester);

        // The end state the goals file asks for: the home board, for today.
        final board = await pumpUntil(
          tester,
          () => onScreen(HomeKeys.dateStrip),
        );
        expect(
          board,
          isTrue,
          reason: 'the home board never loaded after signing in (waited 30s '
              'for ${HomeKeys.dateStrip})',
        );
        expect(
          onScreen(HomeKeys.slotList),
          isTrue,
          reason: "the goal's end state is the home screen with slots for "
              'today, and the board for today came back with no slots',
        );
      },
    );
  });
}
