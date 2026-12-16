// G-MEDIA-04 (board layer): another player sees the photo on the booked slot.
//
// From docs/phases/PHASE-E-GOALS.md (accepted 2026-12-16), the second half of G-MEDIA-03:
//   "a second player looking at the same club's board sees the photo on the booked slot."
//
// This is the layer no single-account walk can prove, so it takes two accounts on one board in one run:
//   - the first account sets its own photo and holds a slot;
//   - the walk signs out, registers a second account, and looks at the same board;
//   - the card for that slot has to draw the first account's picture.
//
// It is a seam build walk: the photo goes up through WALK_PICKER_ASSET, which proves the plumbing and the
// board card, and proves nothing about the system picker.
//
// Cleanup: the hold is left to expire on its own. Cancelling it would need the first account's session
// back, and a hold that expires costs the club nothing.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:player_app/core/keys.dart';

import 'lib.dart';

const bool _seamBuilt = bool.hasEnvironment('WALK_PICKER_ASSET');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-MEDIA-04 a second player sees the photo on the booked slot', (tester) async {
    assertStagingBuild();
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-MEDIA-04');
    late String slotId;

    await walk.step(tester, 'first-account', 'The first player is signed in', () async {
      await launchApp();
      await enterFirstClub(tester);
      await registerWalkAccount(tester, 'G-MEDIA-04a');
    });

    if (!_seamBuilt) {
      await walk.step(tester, 'no-seam', 'This build has no picker seam, so the photo is not walked', () async {
        expect(_seamBuilt, isFalse);
      });
      return;
    }

    await walk.step(tester, 'first-photo', 'The first player sets a photo', () async {
      await openProfile(tester);
      final block = find.ancestor(
        of: find.byKey(ProfileKeys.avatarButton),
        matching: find.byType(Stack),
      );
      expect(
        find.descendant(of: block, matching: find.byType(Image)),
        findsNothing,
        reason: 'the new account already draws a picture, so this account did not start with no photo',
      );
      await tester.tap(find.byKey(ProfileKeys.avatarButton));
      final drawn = await pumpUntil(
        tester,
        () => find.descendant(of: block, matching: find.byType(Image)).evaluate().isNotEmpty,
        timeout: const Duration(seconds: 120),
      );
      expect(drawn, isTrue, reason: 'the first account never drew its own photo');
    });

    await walk.step(tester, 'hold', 'The first player holds a slot', () async {
      // The photo step left the player on Profile; the board is where a slot can be held.
      await tester.tap(find.byKey(ShellKeys.homeTab));
      await tester.pump(const Duration(milliseconds: 600));
      await enterFirstClub(tester);
      slotId = await holdSlot(tester, await availableSlotCard(tester));
    });

    await walk.step(tester, 'sign-out', 'The first player signs out', () async {
      // The hold leaves the player on the hold screen, which has no shell, and leaving it lands on the
      // marketplace rather than the board - the board was pushed from the club list and the pop takes it
      // with it. Two runs failed here on a missing profile tab (49856440149, 49870194048) because the
      // walk went on to tap Profile whether or not the shell had come back. So: leave the hold screen,
      // open the club again until the shell is actually on screen, and fail on the shell rather than on
      // the tab it would have tapped.
      await goBack(tester);
      for (var attempt = 0; attempt < 3 && !onScreen(ShellKeys.navBar); attempt++) {
        await enterFirstClub(tester);
        await pumpUntil(tester, () => onScreen(ShellKeys.navBar), timeout: const Duration(seconds: 15));
      }
      expect(
        onScreen(ShellKeys.navBar),
        isTrue,
        reason: 'the shell never came back after the hold, so there was no Profile tab to open',
      );
      await openProfile(tester);
      await tapVisible(tester, find.byKey(ProfileKeys.logoutButton));
      final asked = await pumpUntil(tester, () => onScreen(DialogKeys.confirmButton));
      expect(asked, isTrue, reason: 'signing out did not ask for confirmation');
      await tester.tap(find.byKey(DialogKeys.confirmButton));
      final out = await pumpUntil(tester, () => onScreen(LoginKeys.emailField));
      expect(out, isTrue, reason: 'the app did not come back to the sign-in screen');
    });

    await walk.step(tester, 'second-account', 'A second player signs in', () async {
      await registerWalkAccount(tester, 'G-MEDIA-04b');
    });

    await walk.step(tester, 'board-card', "The slot draws the first player's photo", () async {
      await enterFirstClub(tester);
      await scrollBoardToSlot(tester, slotId);
      final card = find.byKey(HomeKeys.slotCard(slotId));
      expect(card, findsOneWidget, reason: 'the board does not show the slot the first player held');
      final photo = await pumpUntil(
        tester,
        () => find.descendant(of: card, matching: find.byKey(BoardKeys.playerAvatar)).evaluate().isNotEmpty,
        timeout: const Duration(seconds: 60),
      );
      expect(
        photo,
        isTrue,
        reason: 'the booked slot draws no photo for the second player: bookedByAvatarUrl did not reach the card',
      );
    });
  });
}
