// G-PLAYER-21: Choose which announcement types may push.
//
// From tests/goals/player-app-goals.md (frozen, owner-approved 2026-12-07):
//   Roles: Player; seen by: Admin
//   Start: signed in, all three switches on.
//   1. Player: opens Notifications.
//   2. Player: turns Offers off.
//   3. Player: reopens the screen.
//   End, on screen: the switch stays off.
//   End, in the data: AspNetUsers.NotifyOffers=false; an Offer announcement to
//   all players still lands in this player's inbox but sends no push (see
//   G-ADMIN-17).
//
// The switch is read and driven by its key and its value, never by its label,
// so a copy change cannot pass for a state change. The start state is restored
// if a previous run left Offers off: the goal begins with the switches on, and
// that is a harness step, not a goal step.
//
// This walk signs the staging player account in and leaves NotifyOffers=false
// behind on staging, which is what the goal says it does. It does not send an
// announcement, so the push half of the end state (no push for an Offer) needs
// the admin walk G-ADMIN-17 and is not claimed here.
//
// Run it with:
//   scripts/emulator-walk.sh player_app \
//     integration_test/goals/g_player_21_test.dart player-G-PLAYER-21 \
//     com.marmah90.player.staging

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart' show SwitchListTile;
import 'package:player_app/core/keys.dart';

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-PLAYER-21 turns Offers off and keeps it off', (tester) async {
    assertStagingBuild();
    final email = requireAccount('PLAYER_EMAIL', TestAccounts.playerEmail);
    final password = requireAccount(
      'PLAYER_PASSWORD',
      TestAccounts.playerPassword,
    );
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-PLAYER-21');

    bool offersOn() => tester
        .widget<SwitchListTile>(find.byKey(NotificationsKeys.offersSwitch))
        .value;

    await walk.step(
      tester,
      'signed-in',
      'Player is signed in and the shell is up',
      () async {
        await launchApp();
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
          () => onScreen(NotificationsKeys.offersSwitch),
        );
        expect(
          screen,
          isTrue,
          reason: 'the Notifications screen never showed its switches (waited '
              '30s for ${NotificationsKeys.offersSwitch})',
        );
      },
    );

    await walk.step(
      tester,
      'start-state',
      "The goal's start state: Offers is on",
      () async {
        if (!offersOn()) {
          // A previous run left it off. The goal starts with the switches on,
          // so the walk puts it back before it turns it off again.
          await tester.tap(find.byKey(NotificationsKeys.offersSwitch));
          final on = await pumpUntil(tester, offersOn);
          expect(
            on,
            isTrue,
            reason: 'Offers could not be turned back on to restore the start '
                'state the goal describes',
          );
        }
        expect(
          offersOn(),
          isTrue,
          reason: "the goal's start state is all three switches on",
        );
      },
    );

    await walk.step(
      tester,
      'offers-off',
      'Player turns Offers off',
      () async {
        await tester.tap(find.byKey(NotificationsKeys.offersSwitch));
        final off = await pumpUntil(tester, () => !offersOn());
        expect(
          off,
          isTrue,
          reason: 'the Offers switch did not go off',
        );
      },
    );

    await walk.step(
      tester,
      'reopened',
      'Player reopens the screen and the switch is still off',
      () async {
        await tester.pageBack();
        final backOnProfile = await pumpUntil(
          tester,
          () => onScreen(ProfileKeys.notificationsTile),
        );
        expect(
          backOnProfile,
          isTrue,
          reason: 'back did not return to Profile',
        );
        await tester.tap(find.byKey(ProfileKeys.notificationsTile));
        final screen = await pumpUntil(
          tester,
          () => onScreen(NotificationsKeys.offersSwitch),
        );
        expect(screen, isTrue, reason: 'the Notifications screen did not reopen');
        // The save is a round trip to the API, so the switch is read after the
        // screen has loaded its settings again, not from the old state.
        await tester.pump(const Duration(milliseconds: 600));
        expect(
          offersOn(),
          isFalse,
          reason: 'Offers came back on after leaving and reopening the screen, '
              'so the choice was not saved',
        );
      },
    );
  });
}
