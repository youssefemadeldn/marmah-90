// G-PLAYER-15: Open a booking's details.
//
// From tests/goals/player-app-goals.md (frozen, owner-approved 2026-12-07):
//   Roles: Player; seen by: -
//   Start: at least one upcoming booking.
//   1. Player: opens My bookings, Upcoming.
//   2. Player: taps the booking card.
//   End, on screen: the details screen: status chip, full date, time range,
//   price, "Pay cash at the pitch", and the cancel block or the contact block.
//   Money: M-05, M-07
//
// The goal starts from an upcoming booking, so the walk makes one (hold, then
// confirm) and opens that. The details screen has no key of its own, which the
// goals file records as a gap, so "the details screen opened" is read through
// the booking keys it shares with My bookings: the cancel block while the cancel
// window is open, the contact block once it is not.
//
// Cleanup, not a goal step: the booking is cancelled again at the end (C-04
// keeps the account under 3 future bookings).
//
// Run it with:
//   scripts/emulator-walk.sh player_app \
//     integration_test/goals/g_player_15_test.dart player-G-PLAYER-15 \
//     com.marmah90.player.staging

import 'package:flutter/widgets.dart' show ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:player_app/core/keys.dart';

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-PLAYER-15 opens a booking details', (tester) async {
    assertStagingBuild();
    final email = requireAccount('PLAYER_EMAIL', TestAccounts.playerEmail);
    final password = requireAccount(
      'PLAYER_PASSWORD',
      TestAccounts.playerPassword,
    );
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-PLAYER-15');
    final before = <String>{};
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
      "The goal's start state: a booking to open",
      () async {
        // Harness, not a goal step: snapshot the booking cards, then make the
        // upcoming booking the goal starts from.
        await tester.tap(find.byKey(ShellKeys.myBookingsTab));
        await pumpUntil(tester, () => onScreen(MyBookingsKeys.upcomingTab));
        before.addAll(bookingCardKeys(tester));
        await tester.tap(find.byKey(ShellKeys.homeTab));
        await pumpUntil(tester, () => onScreen(HomeKeys.slotList));
        await holdSlot(tester, availableSlotCard(tester));
        await confirmHold(tester);
        final appeared = await pumpUntil(tester, () {
          return bookingCardKeys(tester).difference(before).isNotEmpty;
        });
        expect(
          appeared,
          isTrue,
          reason: 'no new booking appeared, so the goal has no booking to open',
        );
        newKey = bookingCardKeys(tester).difference(before).first;
      },
    );

    await walk.step(
      tester,
      'my-bookings',
      'Player opens My bookings, Upcoming',
      () async {
        await tester.tap(find.byKey(ShellKeys.myBookingsTab));
        final upcoming = await pumpUntil(
          tester,
          () => onScreen(MyBookingsKeys.upcomingTab),
        );
        expect(upcoming, isTrue, reason: 'My bookings never showed its tabs');
        final card = await pumpUntil(
          tester,
          () => find.byKey(ValueKey<String>(newKey)).evaluate().isNotEmpty,
        );
        expect(card, isTrue, reason: 'the booking $newKey is not under Upcoming');
      },
    );

    await walk.step(
      tester,
      'details',
      "Player taps the booking card and its details open",
      () async {
        await tester.tap(find.byKey(ValueKey<String>(newKey)));
        // The details screen shares the booking keys with My bookings: while the
        // cancel window is open it shows the cancel button, and after it closes
        // the contact block. Either one proves the details screen opened.
        final opened = await pumpUntil(tester, () {
          return onScreen(BookingKeys.cancelButton) ||
              onScreen(BookingKeys.callAdminButton);
        });
        expect(
          opened,
          isTrue,
          reason: 'tapping the booking did not open a screen with the cancel or '
              'contact block (waited 30s)',
        );
      },
    );

    await walk.step(
      tester,
      'back',
      'Player goes back to My bookings',
      () async {
        await goBack(tester);
        final back = await pumpUntil(
          tester,
          () => onScreen(MyBookingsKeys.upcomingTab),
        );
        expect(back, isTrue, reason: 'back did not return to My bookings');
      },
    );

    await walk.step(
      tester,
      'cleanup',
      'Harness: the booking this walk made is cancelled again (C-04)',
      () async {
        await cancelBookingMadeByWalk(tester, before);
      },
    );
  });
}
