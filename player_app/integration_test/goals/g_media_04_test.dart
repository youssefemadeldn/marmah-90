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

    // The day the held slot belongs to, so the second account can be put on the same board. The board
    // always opens on today and availableSlotCard moves forward when today has nothing bookable, which is
    // what put the held slot on another day in run 50061351797.
    DateTime? heldDay;

    await walk.step(tester, 'hold', 'The first player holds a slot and confirms it', () async {
      // The photo step left the player on Profile; the board is where a slot can be held.
      await tester.tap(find.byKey(ShellKeys.homeTab));
      await tester.pump(const Duration(milliseconds: 600));
      await enterFirstClub(tester);
      slotId = await holdSlot(tester, await availableSlotCard(tester, onDay: (day) => heldDay = day));
      // The hold screen cannot be left with Back - the app blocks a root pop - and releasing the hold
      // would take the booking away, which is the one thing this walk needs to keep. So the booking is
      // confirmed, which is also the state a player would actually leave on the board.
      await confirmHold(tester);
    });

    await walk.step(tester, 'sign-out', 'The first player signs out', () async {
      // Confirming lands the player somewhere past the hold screen; the shell may or may not be on
      // screen yet, so the walk opens the club again until it is, and fails on that condition rather
      // than on the Profile tab it would have tapped (runs 49856440149, 49870194048, 49879746092).
      for (var attempt = 0; attempt < 3 && !onScreen(ShellKeys.navBar); attempt++) {
        await enterFirstClub(tester);
        await pumpUntil(tester, () => onScreen(ShellKeys.navBar), timeout: const Duration(seconds: 15));
      }
      expect(
        onScreen(ShellKeys.navBar),
        isTrue,
        reason: 'the shell never came back after confirming the booking, so there was no Profile tab to open',
      );
      await openProfile(tester);
      // The log out row is the last one on Profile and the list is lazy, so it is not in the tree until
      // the list has been scrolled to it. Tapping a row the list has not built does nothing, and
      // ensureVisible on an empty finder throws "Bad state: No element" (run 49888794865).
      final logout = find.byKey(ProfileKeys.logoutButton);
      final from = tester.getCenter(find.byKey(ProfileKeys.notificationsTile));
      for (var attempt = 0; attempt < 8 && logout.evaluate().isEmpty; attempt++) {
        await tester.dragFrom(from, const Offset(0, -240));
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(logout, findsOneWidget, reason: 'Profile shows no log out row after scrolling to it');
      await tapVisible(tester, logout);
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
      // The second account's board opens on today, and the slot was held on whatever day the first
      // account's strip had moved to. Put this board on that day before looking for the card.
      if (heldDay != null) {
        final sameDay = await selectDay(tester, heldDay!);
        expect(sameDay, isTrue,
            reason: 'the board could not be put back on ${isoDate(heldDay!)}, the day the held slot belongs to');
      }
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
