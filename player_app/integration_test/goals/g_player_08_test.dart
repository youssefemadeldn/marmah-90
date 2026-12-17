// G-PLAYER-08: Release a hold instead of confirming it.
//
// From tests/goals/player-app-goals.md (frozen, owner-approved 2026-12-07):
//   Roles: Player; seen by: Admin
//   Start: signed in; a live hold created in the previous step's screen.
//   1. Player: on the hold screen, taps "Release slot".
//   End, on screen: back on home, a "Hold cancelled" message, the slot Available
//   again.
//   End, in the data: the booking Status=Cancelled, CancelledBy=Player; the slot
//   free for others.
//
// The walk makes its own hold, because the goal's start is a live hold on the
// hold screen and a hold only exists inside a hold window. It then reads the
// same slot card again on the board: Available is the end state the goal names,
// and it is the one thing the walk can see that proves the release landed.
//
// Run it with:
//   scripts/emulator-walk.sh player_app \
//     integration_test/goals/g_player_08_test.dart player-G-PLAYER-08 \
//     com.marmah90.player.staging

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:player_app/core/keys.dart';
import 'package:player_app/features/slots/domain/entities/slot.dart'
    show SlotStatus;

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-PLAYER-08 releases a hold', (tester) async {
    assertStagingBuild();
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-PLAYER-08');
    var slotId = '';

    await walk.step(
      tester,
      'signed-in',
      'Player is signed in and the board is up',
      () async {
        await launchApp();
        await enterFirstClub(tester);
        await registerWalkAccount(tester, 'G-PLAYER-08');
      },
    );

    // The day the held slot belongs to. availableSlotCard moves the strip forward when today has nothing
    // bookable, and every fresh board opens on today, so a slot held on another day is not on the board
    // the release lands on (run 50077637294: the walk held on 2026-12-18, the board came back on
    // 2026-12-17 and the card read null).
    DateTime? heldDay;

    await walk.step(
      tester,
      'hold',
      'Player holds a slot and sits on the hold screen',
      () async {
        slotId = await holdSlot(tester, await availableSlotCard(tester, onDay: (day) => heldDay = day));
      },
    );

    await walk.step(
      tester,
      'released',
      'Player taps "Release slot" and lands back on home',
      () async {
        await tester.tap(find.byKey(HoldKeys.releaseButton));
        final home = await pumpUntil(
          tester,
          () => onScreen(HomeKeys.slotList),
          timeout: const Duration(seconds: 45),
        );
        expect(
          home,
          isTrue,
          reason: 'releasing the hold did not land back on home (waited 45s '
              'for ${HomeKeys.slotList})',
        );
      },
    );

    await walk.step(
      tester,
      'available-again',
      'The slot the hold was on reads Available again',
      () async {
        // Releasing the hold lands the player back on the marketplace, not on the board: the board
        // was pushed from the club list and the release pops it. Run 49306446749 read this step on
        // the club list and found no card at all, so the club is opened again first. enterFirstClub
        // returns immediately when a board is already up.
        await enterFirstClub(tester);
        // A fresh board opens on today; put it back on the day the hold was made on before looking.
        if (heldDay != null) {
          final sameDay = await selectDay(tester, heldDay!);
          expect(sameDay, isTrue,
              reason: 'the board could not be put back on ${isoDate(heldDay!)}, the day the held slot belongs to');
        }
        // The board comes back at the top of the day and the card may be below the fold, so the
        // walk scrolls to it before it reads a status the tree cannot see.
        await scrollBoardToSlot(tester, slotId);
        final free = await pumpUntil(tester, () {
          return slotStatusOnBoard(tester, slotId) == SlotStatus.available;
        }, timeout: const Duration(seconds: 45));
        expect(
          free,
          isTrue,
          reason: 'the slot $slotId does not read Available after the release '
              '(it reads ${slotStatusOnBoard(tester, slotId)}), so the slot was '
              'not freed',
        );
      },
    );
  });
}
