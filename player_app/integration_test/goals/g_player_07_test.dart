// G-PLAYER-07: Hold a slot and confirm the booking inside the hold window.
//
// From tests/goals/player-app-goals.md (frozen, owner-approved 2026-12-07):
//   Roles: Player; seen by: Admin
//   Start: signed in; at least one Available slot in the future inside the
//   booking window; the player has fewer than 3 future bookings and no live hold.
//   1. Player: taps the slot card.
//   2. Player: reads the slot sheet (date, time, price, "Pay cash at the pitch")
//      and taps "Book".
//   3. Player: on the hold screen, reads the countdown and taps "Confirm booking".
//   End, on screen: a "Booking confirmed" message and the My bookings tab with
//   the booking listed under Upcoming, status Confirmed.
//   Money: M-05, M-07
//
// The slot is the first card the board shows as Available; the walk cannot know
// a slot id in advance. The booking row itself (PriceAtBooking, ConfirmedAt) is
// server state and a walk asserts what is on screen, so those are not claimed
// here.
//
// Cleanup, not a goal step: the booking this walk confirms is cancelled again at
// the end, because a player may hold at most 3 future bookings (C-04) and the
// next run has to start inside that limit. The goals file records that a walk
// which reaches booking leaves one booking, cancelled and never deleted.
//
// Run it with:
//   scripts/emulator-walk.sh player_app \
//     integration_test/goals/g_player_07_test.dart player-G-PLAYER-07 \
//     com.marmah90.player.staging

import 'package:flutter/widgets.dart' show ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart' show Text;
import 'package:player_app/core/keys.dart';
import 'package:player_app/features/slots/presentation/pages/home_screen/slot_card.dart'
    show SlotCard;

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-PLAYER-07 holds a slot and confirms the booking', (
    tester,
  ) async {
    assertStagingBuild();
    final email = requireAccount('PLAYER_EMAIL', TestAccounts.playerEmail);
    final password = requireAccount(
      'PLAYER_PASSWORD',
      TestAccounts.playerPassword,
    );
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-PLAYER-07');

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
      "The goal's start state: the bookings already on this account",
      () async {
        // Harness, not a goal step: the walk needs to know which booking cards
        // were there before it books, so the one it makes can be found again for
        // the cleanup.
        await tester.tap(find.byKey(ShellKeys.myBookingsTab));
        await pumpUntil(tester, () => onScreen(MyBookingsKeys.upcomingTab));
        before.addAll(bookingCardKeys(tester));
        await tester.tap(find.byKey(ShellKeys.homeTab));
        final home = await pumpUntil(tester, () => onScreen(HomeKeys.slotList));
        expect(home, isTrue, reason: 'the home board did not come back');
      },
    );

    await walk.step(
      tester,
      'slot-sheet',
      'Player taps an Available slot card and reads the sheet',
      () async {
        final card = availableSlotCard(tester);
        slotId = tester.widget<SlotCard>(card).slot.id;
        await tester.ensureVisible(card);
        await tester.pump();
        await tester.tap(card);
        final sheet = await pumpUntil(
          tester,
          () => onScreen(SlotSheetKeys.bookButton),
        );
        expect(
          sheet,
          isTrue,
          reason: 'the slot sheet never opened for $slotId (waited 30s for '
              '${SlotSheetKeys.bookButton})',
        );
        final texts = tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data ?? '')
            .toList();
        expect(
          texts.any(
            (t) =>
                RegExp(r'\d').hasMatch(t) &&
                (t.contains('\u062c.\u0645.') || t.contains('EGP')),
          ),
          isTrue,
          reason: 'the sheet shows no price in the app language (M-07); its '
              'texts were $texts',
        );
        expect(
          texts.any((t) => RegExp(r'\d{1,2}:\d{2}').hasMatch(t)),
          isTrue,
          reason: 'the sheet shows no time range; its texts were $texts',
        );
      },
    );

    await walk.step(
      tester,
      'hold',
      'Player taps "Book" and the hold screen shows its countdown',
      () async {
        await tester.tap(find.byKey(SlotSheetKeys.bookButton));
        final held = await pumpUntil(
          tester,
          () => onScreen(HoldKeys.countdown),
          timeout: const Duration(seconds: 45),
        );
        expect(
          held,
          isTrue,
          reason: 'the hold screen never came up (waited 45s for '
              '${HoldKeys.countdown}); the hold was refused or did not complete',
        );
        final countdown = tester
            .widget<Text>(find.byKey(HoldKeys.countdown))
            .data ?? '';
        expect(
          RegExp(r'^\d{1,2}:\d{2}$').hasMatch(countdown.trim()),
          isTrue,
          reason: 'the countdown reads "$countdown", not a minutes:seconds '
              'timer',
        );
      },
    );

    await walk.step(
      tester,
      'confirmed',
      'Player taps "Confirm booking" and the booking is under Upcoming',
      () async {
        await confirmHold(tester);
        final appeared = await pumpUntil(tester, () {
          return bookingCardKeys(tester).difference(before).isNotEmpty;
        });
        expect(
          appeared,
          isTrue,
          reason: 'My bookings shows no new booking after confirming, so the '
              'confirmation did not land',
        );
        newKey = bookingCardKeys(tester).difference(before).first;
        expect(
          find.byKey(ValueKey<String>(newKey)).evaluate().isNotEmpty,
          isTrue,
          reason: 'the confirmed booking $newKey is not on screen',
        );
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
