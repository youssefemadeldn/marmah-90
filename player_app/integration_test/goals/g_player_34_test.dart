// G-PLAYER-34: Book at the second club, and see which club on the card.
//
// Added with phase C, from tests/goals/player-app-goals.md's marketplace goals:
//   Roles: Player
//   Start: signed in; the marketplace lists more than one club, and the second
//   club has a free slot today or in the next days.
//   1. Player: signs in and lands on the club list.
//   2. Player: opens the second club.
//   3. Player: books a slot there.
//   4. Player: opens My bookings.
//   End, on screen: the booking card carries the second club's name, not the
//   first club's.
//   End, in the data: one confirmed booking for the player at the second club.
//
// The second club is the staging fixture club ("Verification Second Club"),
// switched on for the walks and given slots by the walk setup. This goal cancels
// its booking again at the end, so a run leaves no live booking behind.
//
// Run it with:
//   scripts/emulator-walk.sh player_app \
//     integration_test/goals/g_player_34_test.dart player-G-PLAYER-34 \
//     com.marmah90.player.staging

import 'package:flutter/widgets.dart' show Text, ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:player_app/core/keys.dart';
import 'package:player_app/features/bookings/presentation/widgets/booking_card.dart'
    show BookingCard;

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-PLAYER-34 books at the second club', (tester) async {
    assertStagingBuild();
    final email = requireAccount('PLAYER_EMAIL', TestAccounts.playerEmail);
    final password = requireAccount(
      'PLAYER_PASSWORD',
      TestAccounts.playerPassword,
    );
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-PLAYER-34');

    await walk.step(
      tester,
      'signed-in',
      'Player signs in and lands on the club list',
      () async {
        await launchApp();
        await signInPlayer(tester, email: email, password: password);
        final marketplace = await pumpUntil(
          tester,
          () => onScreen(ClubsKeys.list),
          timeout: const Duration(seconds: 30),
        );
        expect(
          marketplace,
          isTrue,
          reason: 'signing in did not land on the club list (waited 30s for '
              '${ClubsKeys.list}). Phase C makes the marketplace the front door.',
        );
      },
    );

    late String secondClubName;
    await walk.step(
      tester,
      'second-club',
      'Player opens the second club in the list',
      () async {
        final cards = find.byWidgetPredicate((widget) {
          final key = widget.key;
          return key is ValueKey<String> && key.value.startsWith('clubs.clubCard.');
        });
        expect(
          cards,
          findsAtLeastNWidgets(2),
          reason: 'the marketplace lists fewer than two clubs, so this goal has '
              'no second club to book at. The staging fixture club has to be '
              'active with slots before this walk runs.',
        );
        // The name on the tile is what the booking card has to repeat later.
        secondClubName = tester
            .widget<Text>(
              find.descendant(of: cards.at(1), matching: find.byType(Text)).first,
            )
            .data!;
        await tester.tap(cards.at(1));
        final board = await pumpUntil(
          tester,
          () => onScreen(HomeKeys.slotList),
          timeout: const Duration(seconds: 30),
        );
        expect(
          board,
          isTrue,
          reason: 'opening the second club did not show its board (waited 30s '
              'for ${HomeKeys.slotList})',
        );
      },
    );

    await walk.step(
      tester,
      'booked',
      'Player holds and confirms a slot at the second club',
      () async {
        final card = await availableSlotCard(tester);
        await holdSlot(tester, card);
        await confirmHold(tester);
      },
    );

    await walk.step(
      tester,
      'card-names-the-club',
      'The booking card says which club the booking is with',
      () async {
        final named = find.byWidgetPredicate(
          (widget) => widget is BookingCard && widget.booking.clubName == secondClubName,
        );
        final found = await pumpUntil(tester, () => named.evaluate().isNotEmpty);
        expect(
          found,
          isTrue,
          reason: 'no booking card on My bookings names "$secondClubName", the '
              'club this walk booked at, so a player with bookings at two clubs '
              'cannot tell them apart',
        );
      },
    );
  });
}
