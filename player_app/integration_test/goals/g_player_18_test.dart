// G-PLAYER-18: Turn analytics on or off.
//
// From tests/goals/player-app-goals.md (frozen, owner-approved 2026-12-07):
//   Roles: Player; seen by: -
//   Start: signed in, on Profile.
//   1. Player: flips the analytics switch.
//   2. Player: leaves Profile and returns.
//   End, on screen: the switch keeps the new state.
//   End, in the data: the consent is stored on the device (no server row).
//
// The switch is read and driven by its key and its value, never by its label,
// so a copy change cannot pass for a state change. The goal starts with the
// consent accepted (the harness stores that before the app starts), so the walk
// turns it off, leaves Profile, comes back and reads it again. It turns the
// switch back on at the end, which is a harness courtesy and not a goal step:
// the other walks run with analytics accepted, as they found it.
//
// Run it with:
//   scripts/emulator-walk.sh player_app \
//     integration_test/goals/g_player_18_test.dart player-G-PLAYER-18 \
//     com.marmah90.player.staging

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart' show SwitchListTile;
import 'package:player_app/core/keys.dart';

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-PLAYER-18 turns analytics off and it stays off', (
    tester,
  ) async {
    assertStagingBuild();
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-PLAYER-18');

    bool analyticsOn() => tester
        .widget<SwitchListTile>(find.byKey(ProfileKeys.analyticsSwitch))
        .value;

    await walk.step(
      tester,
      'signed-in',
      'Player is signed in and the shell is up',
      () async {
        await launchApp();
        await enterFirstClub(tester);
        await registerWalkAccount(tester, 'G-PLAYER-18');
      },
    );

    await walk.step(
      tester,
      'profile',
      'Player opens Profile',
      () async {
        await openProfile(tester);
        final switchThere = await pumpUntil(
          tester,
          () => onScreen(ProfileKeys.analyticsSwitch),
        );
        expect(
          switchThere,
          isTrue,
          reason: 'Profile shows no analytics switch (waited 30s for '
              '${ProfileKeys.analyticsSwitch})',
        );
      },
    );

    await walk.step(
      tester,
      'start-state',
      "The goal's start state: the analytics switch is on",
      () async {
        if (!analyticsOn()) {
          // A previous run left it off. The goal starts with analytics on, so
          // the walk restores that before it turns it off.
          await tester.tap(find.byKey(ProfileKeys.analyticsSwitch));
          final on = await pumpUntil(tester, analyticsOn);
          expect(
            on,
            isTrue,
            reason: 'analytics could not be turned back on to restore the '
                "start state the goal describes",
          );
        }
        expect(
          analyticsOn(),
          isTrue,
          reason: "the goal's start state is analytics on",
        );
      },
    );

    await walk.step(
      tester,
      'off',
      'Player flips the analytics switch off',
      () async {
        await tester.tap(find.byKey(ProfileKeys.analyticsSwitch));
        final off = await pumpUntil(tester, () => !analyticsOn());
        expect(off, isTrue, reason: 'the analytics switch did not go off');
      },
    );

    await walk.step(
      tester,
      'kept',
      'Player leaves Profile and returns, and the switch is still off',
      () async {
        await tester.tap(find.byKey(ShellKeys.homeTab));
        // Home is the marketplace since phase C, and the board only comes up after a club is
        // opened, so "home came up" is the club list or a board - not the board alone.
        final home = await pumpUntil(
          tester,
          () => onScreen(HomeKeys.slotList) || onScreen(ClubsKeys.list),
        );
        expect(home, isTrue, reason: 'the home tab did not come up');
        await openProfile(tester);
        await pumpUntil(tester, () => onScreen(ProfileKeys.analyticsSwitch));
        // The choice is stored on the device, so it is read from the rebuilt
        // switch, not from the state the walk left behind.
        await tester.pump(const Duration(milliseconds: 400));
        expect(
          analyticsOn(),
          isFalse,
          reason: 'analytics came back on after leaving and returning to '
              'Profile, so the choice was not stored',
        );
        // Harness courtesy, not a goal step: put the switch back on so the
        // other walks run with the consent accepted.
        await tester.tap(find.byKey(ProfileKeys.analyticsSwitch));
        await pumpUntil(tester, analyticsOn);
      },
    );
  });
}
