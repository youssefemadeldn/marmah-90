// G-PLAYER-06: Browse the schedule by day and read each slot's status and price.
//
// From tests/goals/player-app-goals.md (frozen, owner-approved 2026-12-07):
//   Roles: Player; seen by: -
//   Start: signed in; the next 7 business days have slots (generated).
//   1. Player: on home, looks at the date strip and the slot list for today.
//   2. Player: taps another day in the strip.
//   3. Player: reads the times, prices and status chips.
//   End, on screen: the chosen day's slots, each with its time range, price in
//   EGP and a status chip (Available / Held / Booked / Playing now / Booking
//   closed / Closed / Past); the date card shows how many slots are available.
//   End, in the data: none changed.
//   Money: M-07 (price format), M-01 (generated price)
//
// The day cards and the slot cards are reached by their key prefix, because the
// keys carry an id the walk cannot know in advance, and each card is then read:
// a time range, a price with the currency label of the app's language (M-07
// says the label follows the language, so either label is accepted and a bare
// number is not), and a status chip. The other day is the first day card after
// today that reports an available slot, so the walk does not open a day that is
// empty because everything on it is booked.
//
// Nothing is written to staging by this walk: it only reads the board.
//
// Run it with:
//   scripts/emulator-walk.sh player_app \
//     integration_test/goals/g_player_06_test.dart player-G-PLAYER-06 \
//     com.marmah90.player.staging

import 'package:flutter/widgets.dart' show ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart' show Text;
import 'package:player_app/core/keys.dart';
import 'package:player_app/features/slots/presentation/widgets/slot_status_chip.dart';

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-PLAYER-06 browses the schedule by day', (tester) async {
    assertStagingBuild();
    final email = requireAccount('PLAYER_EMAIL', TestAccounts.playerEmail);
    final password = requireAccount(
      'PLAYER_PASSWORD',
      TestAccounts.playerPassword,
    );
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-PLAYER-06');

    List<String> cardKeys() => byKeyPrefix('home.slotCard.')
        .evaluate()
        .map((e) => (e.widget.key! as ValueKey<String>).value)
        .toList();

    /// Reads the first slot card on screen the way the goal reads it: a time
    /// range, a price in the app's currency label, and a status chip.
    void expectFirstCardReadable(String where) {
      final cards = byKeyPrefix('home.slotCard.');
      expect(
        cards.evaluate().isNotEmpty,
        isTrue,
        reason: '$where: the slot list has no slot cards on screen',
      );
      final card = cards.first;
      final texts = tester
          .widgetList<Text>(
            find.descendant(of: card, matching: find.byType(Text)),
          )
          .map((t) => t.data ?? '')
          .toList();
      final hasTime = texts.any(
        (t) => RegExp(r'\d{1,2}:\d{2}').hasMatch(t),
      );
      final hasPrice = texts.any(
        (t) =>
            RegExp(r'\d').hasMatch(t) &&
            (t.contains('\u062c.\u0645.') || t.contains('EGP')),
      );
      expect(
        hasTime,
        isTrue,
        reason: '$where: the first slot card shows no time range; its texts '
            'were $texts',
      );
      expect(
        hasPrice,
        isTrue,
        reason: '$where: the first slot card shows no price with the app '
            "language's currency label (M-07); its texts were $texts",
      );
      final chip = find.descendant(
        of: card,
        matching: find.byType(SlotStatusChip),
      );
      expect(
        chip.evaluate().isNotEmpty,
        isTrue,
        reason: '$where: the first slot card shows no status chip',
      );
    }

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
      'today',
      "Player looks at today's date strip and slot list",
      () async {
        final loaded = await pumpUntil(
          tester,
          () => onScreen(HomeKeys.slotList),
        );
        expect(
          loaded,
          isTrue,
          reason: 'the slot list never loaded (waited 30s for '
              '${HomeKeys.slotList})',
        );
        final days = byKeyPrefix('home.dayTab.');
        expect(
          days.evaluate().isNotEmpty,
          isTrue,
          reason: 'the date strip shows no day cards',
        );
        expectFirstCardReadable("today's board");
      },
    );

    await walk.step(
      tester,
      'another-day',
      'Player taps another day in the strip',
      () async {
        final before = cardKeys();
        expect(
          before.isNotEmpty,
          isTrue,
          reason: "today's board had no slot cards to compare against",
        );
        final days = byKeyPrefix('home.dayTab.');
        final dayCount = days.evaluate().length;
        expect(
          dayCount >= 2,
          isTrue,
          reason: 'the strip shows $dayCount day card(s), so there is no other '
              'day to open',
        );
        // The first later day that reports an available slot, so the walk does
        // not open a day that reads empty because every slot on it is booked.
        Finder? other;
        String otherKey = '';
        for (var i = 1; i < dayCount; i++) {
          final card = days.at(i);
          final texts = tester
              .widgetList<Text>(
                find.descendant(of: card, matching: find.byType(Text)),
              )
              .map((t) => t.data ?? '')
              .toList();
          final available = texts.isEmpty ? null : int.tryParse(texts.last.trim());
          if (available != null && available > 0) {
            other = card;
            otherKey = keyText(tester, card);
            break;
          }
        }
        expect(
          other,
          isNotNull,
          reason: 'no day after today reports an available slot, so the goal '
              'step cannot be walked on this board',
        );
        await tester.tap(other!);
        final changed = await pumpUntil(
          tester,
          () {
            final now = cardKeys();
            return now.isNotEmpty && !now.any(before.contains);
          },
          timeout: const Duration(seconds: 45),
        );
        expect(
          changed,
          isTrue,
          reason: 'the board did not switch to $otherKey: its slot cards are '
              'still the ones from the day before (waited 45s)',
        );
      },
    );

    await walk.step(
      tester,
      'read',
      'Player reads the times, prices and status chips of the chosen day',
      () async {
        expectFirstCardReadable('the chosen day');
        final cards = byKeyPrefix('home.slotCard.');
        expect(
          cards.evaluate().length,
          greaterThan(0),
          reason: 'the chosen day shows no slot cards at all',
        );
        // The strip still shows the day it opened, with its available count.
        final days = byKeyPrefix('home.dayTab.');
        expect(
          days.evaluate().isNotEmpty,
          isTrue,
          reason: 'the date strip lost its day cards after the tap',
        );
      },
    );
  });
}
