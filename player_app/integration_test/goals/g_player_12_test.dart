// G-PLAYER-12: Cancel a confirmed booking inside the cancel window.
//
// From tests/goals/player-app-goals.md (frozen, owner-approved 2026-12-07):
//   Roles: Player; seen by: Admin
//   Start: a confirmed booking created less than PlayerCancelMinutes ago.
//   1. Player: opens My bookings, Upcoming, and the booking's card.
//   2. Player: taps "Cancel booking  <countdown>", then confirms "Yes".
//   End, on screen: a "Booking cancelled" message; the card shows Cancelled; the
//   slot is Available again on home.
//   Money: C-02, C-03
//
// The walk makes the confirmed booking it cancels, because the goal's start is a
// booking inside a window that is ten minutes long on staging. It reads the
// cancel button on the card (the countdown is in its label), confirms, and then
// reads the same slot on the board: Available again is the end state the goal
// names that the walk can see.
//
// Run it with:
//   scripts/emulator-walk.sh player_app \
//     integration_test/goals/g_player_12_test.dart player-G-PLAYER-12 \
//     com.marmah90.player.staging

import 'package:flutter/widgets.dart' show ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:player_app/core/keys.dart';
import 'package:player_app/features/slots/domain/entities/slot.dart'
    show SlotStatus;

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-PLAYER-12 cancels a confirmed booking', (tester) async {
    assertStagingBuild();
    final email = requireAccount('PLAYER_EMAIL', TestAccounts.playerEmail);
    final password = requireAccount(
      'PLAYER_PASSWORD',
      TestAccounts.playerPassword,
    );
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-PLAYER-12');
    final before = <String>{};
    var slotId = '';
    var newKey = '';

    await walk.step(
      tester,
      'signed-in',
      'Player is signed in and the board is up',
      () async {
        await launchApp();
        await signInPlayer(tester, email: email, password: password);
      },
    );

    await walk.step(
      tester,
      'start-state',
      "The goal's start state: a confirmed booking inside the cancel window",
      () async {
        // Harness, not a goal step: snapshot the booking cards, then make the
        // booking the goal cancels.
        await tester.tap(find.byKey(ShellKeys.myBookingsTab));
        await pumpUntil(tester, () => onScreen(MyBookingsKeys.upcomingTab));
        before.addAll(bookingCardKeys(tester));
        await tester.tap(find.byKey(ShellKeys.homeTab));
        await pumpUntil(tester, () => onScreen(HomeKeys.slotList));
        slotId = await holdSlot(tester, availableSlotCard(tester));
        await confirmHold(tester);
        final appeared = await pumpUntil(tester, () {
          return bookingCardKeys(tester).difference(before).isNotEmpty;
        });
        expect(
          appeared,
          isTrue,
          reason: 'no new booking appeared, so the goal has nothing to cancel',
        );
        final made = await waitForNewCancelableCard(tester, before);
        expect(
          made,
          isNotNull,
          reason: 'the booking this walk made has no cancel window open (C-02), so '
              'there is nothing to cancel: another card in the list is not it',
        );
        newKey = made!;
      },
    );

    await walk.step(
      tester,
      'cancel-asked',
      'Player opens the card and taps the cancel button',
      () async {
        await tester.tap(find.byKey(ShellKeys.myBookingsTab));
        await pumpUntil(tester, () => onScreen(MyBookingsKeys.upcomingTab));
        final card = find.byKey(ValueKey<String>(newKey));
        final onList = await pumpUntil(tester, () => card.evaluate().isNotEmpty);
        expect(onList, isTrue, reason: 'the booking $newKey is not in the list');
        final cancel = find.descendant(
          of: card,
          matching: find.byKey(BookingKeys.cancelButton),
        );
        final hasCancel = await pumpUntil(
          tester,
          () => cancel.evaluate().isNotEmpty,
        );
        expect(
          hasCancel,
          isTrue,
          reason: 'the booking shows no cancel button, so the cancel window '
              '(C-02) is not open on this booking',
        );
        await tester.tap(cancel);
        final asked = await pumpUntil(
          tester,
          () => onScreen(DialogKeys.confirmButton),
        );
        expect(
          asked,
          isTrue,
          reason: 'cancelling did not ask for confirmation',
        );
      },
    );

    await walk.step(
      tester,
      'cancelled',
      'Player confirms "Yes" and the booking is cancelled',
      () async {
        await tester.tap(find.byKey(DialogKeys.confirmButton));
        final cancel = find.descendant(
          of: find.byKey(ValueKey<String>(newKey)),
          matching: find.byKey(BookingKeys.cancelButton),
        );
        final gone = await pumpUntil(
          tester,
          () => cancel.evaluate().isEmpty,
          timeout: const Duration(seconds: 45),
        );
        expect(
          gone,
          isTrue,
          reason: 'the booking $newKey still offers to cancel, so it is still '
              'Confirmed',
        );
      },
    );

    await walk.step(
      tester,
      'slot-free',
      'The slot reads Available again on home',
      () async {
        await tester.tap(find.byKey(ShellKeys.homeTab));
        await pumpUntil(tester, () => onScreen(HomeKeys.slotList));
        final free = await pumpUntil(tester, () {
          return slotStatusOnBoard(tester, slotId) == SlotStatus.available;
        }, timeout: const Duration(seconds: 45));
        expect(
          free,
          isTrue,
          reason: 'the slot $slotId does not read Available after the cancel '
              '(it reads ${slotStatusOnBoard(tester, slotId)})',
        );
      },
    );
  });
}
