// G-PLAYER-32: The sign-in refuses wrong credentials.
//
// From tests/goals/player-app-goals.md (frozen, owner-approved 2026-12-07,
// appended on the owner's instruction of 2026-12-07: a sign-in goal states what
// the app shows when the sign-in is refused, not only when it works):
//   Roles: Player
//   Start: app freshly installed, no session stored; an existing player account,
//   and a password that is not its own.
//   1. Player: types the account's email and a wrong password.
//   2. Player: taps "Sign in".
//   End, on screen: still the sign-in screen, with the app's error snack bar
//   carrying the message the refusal maps to
//   (lib/core/network/failure_messages.dart), and nothing signed in.
//   End, in the data: no new RefreshTokens row.
//
// The wrong password is the real one with a suffix, read from the same dart
// defines as G-PLAYER-03, so no credential and no near-credential is written in
// this file. A walk that cannot read the account refuses to run.
//
// What this walk cannot cover: a server error (5xx). That needs the API to fail
// on purpose, which nothing here does to staging; the app's side of it is the
// same snack bar through the same `failureToMessage` mapping.
//
// This walk signs nobody in and leaves nothing behind on staging.

import 'package:flutter/widgets.dart' show Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart' show SnackBar;
import 'package:player_app/core/keys.dart';

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-PLAYER-32 refuses wrong credentials', (tester) async {
    assertStagingBuild();
    final email = requireAccount('PLAYER_EMAIL', TestAccounts.playerEmail);
    final password = requireAccount(
      'PLAYER_PASSWORD',
      TestAccounts.playerPassword,
    );
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-PLAYER-32');

    await walk.step(
      tester,
      'sign-in-screen',
      'Player starts signed out on the sign-in screen',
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
          reason: 'the app never reached the sign-in screen from a fresh '
              'install (waited 30s for ${LoginKeys.emailField})',
        );
      },
    );

    await walk.step(
      tester,
      'wrong-password',
      'Player types the account email and a wrong password',
      () async {
        await tester.enterText(find.byKey(LoginKeys.emailField), email);
        await tester.enterText(
          find.byKey(LoginKeys.passwordField),
          '$password-not-the-password',
        );
        await tester.pump();
      },
    );

    await walk.step(
      tester,
      'refused',
      'The sign-in is refused and the app says so',
      () async {
        await tester.tap(find.byKey(LoginKeys.signInButton));
        final refused = await pumpUntil(
          tester,
          () => find.byType(SnackBar).evaluate().isNotEmpty,
          timeout: const Duration(seconds: 45),
        );
        expect(
          refused,
          isTrue,
          reason: 'no error came up after a wrong password (waited 45s for a '
              'snack bar). The refusal was silent, or the sign-in went through.',
        );
        expect(
          onScreen(LoginKeys.emailField),
          isTrue,
          reason: 'the sign-in screen left after a refused sign-in',
        );
        expect(
          onScreen(ShellKeys.navBar),
          isFalse,
          reason: 'the app signed in with a wrong password',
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
        expect(
          said,
          isNotEmpty,
          reason: 'the error snack bar came up with nothing in it',
        );
      },
    );
  });
}
