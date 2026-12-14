// G-PLAYER-14: Review past bookings.
//
// From tests/goals/player-app-goals.md (frozen, owner-approved 2026-12-07):
//   Start: at least one cancelled and one expired booking in the past.
//   1. Player: opens My bookings and switches to "Past".
//   2. Player: reads the statuses.
//   End, on screen: the past list with Cancelled / Expired chips and prices;
//   nothing from the future.
//   End, in the data: none changed.
//
// The start state is seeded over the API by scripts/seed-goal-state.sh before the
// walks run, because a booking can only be made on a slot that is still ahead: the
// seed books while the slots are in the future and then moves those slots into the
// past through the admin API. Nothing here creates or changes anything.
//
// The walk reads the status chips with the app's own labels (`AppStrings`), not
// with copy typed into the test, and it does not name a booking id: the two seeded
// bookings are the newest in the past list, and the goal asks for one of each
// status rather than for particular rows.
//
// This walk signs the staging player in and leaves one refresh token behind.

import 'package:flutter/widgets.dart' show Text, ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:player_app/core/keys.dart';
import 'package:player_app/l10n/app_strings.dart';

import 'lib.dart';

const String _cardPrefix = 'myBookings.card.';

/// The booking cards the past list has built.
List<String> _pastCardKeys(WidgetTester tester) => find
    .byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith(_cardPrefix),
    )
    .evaluate()
    .map((e) => (e.widget.key! as ValueKey<String>).value)
    .toList();

/// Whether one card carries [label] inside it.
bool _cardShows(WidgetTester tester, String cardKey, String label) => find
    .descendant(
      of: find.byKey(ValueKey<String>(cardKey)),
      matching: find.text(label),
    )
    .evaluate()
    .isNotEmpty;

/// Whether one card prints a price.
bool _cardHasPrice(WidgetTester tester, String cardKey) {
  final texts = tester
      .widgetList<Text>(
        find.descendant(
          of: find.byKey(ValueKey<String>(cardKey)),
          matching: find.byType(Text),
        ),
      )
      .map((t) => t.data ?? '')
      .toList();
  return texts.any(
    (t) =>
        RegExp(r'\d').hasMatch(t) &&
        (t.contains('\u062c.\u0645.') || t.contains('EGP')),
  );
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-PLAYER-14 reviews past bookings', (tester) async {
    assertStagingBuild();
    // This goal's start state is made by scripts/seed-goal-state.sh, which also
    // registers the account it makes it for, so the walk signs in as an account
    // only this run has ever used.
    final email = requireAccount(
      'SEEDED_PLAYER_EMAIL',
      TestAccounts.seededPlayerEmail,
    );
    final password = requireAccount(
      'SEEDED_PLAYER_PASSWORD',
      TestAccounts.seededPlayerPassword,
    );
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-PLAYER-14');
    const strings = AppStrings();

    await walk.step(
      tester,
      'signed-in',
      'Player is signed in on staging',
      () async {
        await launchApp();
        await enterFirstClub(tester);
        await signInPlayer(tester, email: email, password: password);
      },
    );

    await walk.step(
      tester,
      'past-tab',
      'Player opens My bookings and switches to "Past"',
      () async {
        await tester.tap(find.byKey(ShellKeys.myBookingsTab));
        final opened = await pumpUntil(
          tester,
          () => onScreen(MyBookingsKeys.pastTab),
        );
        expect(
          opened,
          isTrue,
          reason: 'My bookings never showed its Upcoming/Past tabs',
        );
        await tester.tap(find.byKey(MyBookingsKeys.pastTab));
        await tester.pump(const Duration(milliseconds: 400));
        final loaded = await pumpUntil(
          tester,
          () => _pastCardKeys(tester).isNotEmpty,
          timeout: const Duration(seconds: 45),
        );
        expect(
          loaded,
          isTrue,
          reason: 'the Past tab listed no booking at all: the seed left none '
              'there or the list never loaded',
        );
      },
    );

    await walk.step(
      tester,
      'statuses',
      'Player reads the statuses and the prices',
      () async {
        final cards = _pastCardKeys(tester);
        expect(
          cards.length,
          greaterThanOrEqualTo(2),
          reason: 'the seed leaves a cancelled and an expired booking, so the '
              'past list should hold at least two cards',
        );

        final cancelled = cards
            .where((k) => _cardShows(tester, k, strings.bookingCancelled))
            .toList();
        final expired = cards
            .where((k) => _cardShows(tester, k, strings.bookingExpired))
            .toList();
        expect(
          cancelled,
          isNotEmpty,
          reason: 'no past booking shows the app\'s Cancelled status '
              '("${strings.bookingCancelled}")',
        );
        expect(
          expired,
          isNotEmpty,
          reason: 'no past booking shows the app\'s Expired status '
              '("${strings.bookingExpired}")',
        );

        // A live hold can only ever be a future booking, so seeing one here means
        // the list let something from the future in.
        final held = cards
            .where((k) => _cardShows(tester, k, strings.bookingHeld))
            .toList();
        expect(
          held,
          isEmpty,
          reason: 'the past list shows a booking that is still on hold, which is '
              'a booking from the future',
        );

        final withPrice = cards.where((k) => _cardHasPrice(tester, k)).toList();
        expect(
          withPrice.length,
          cards.length,
          reason: '${cards.length - withPrice.length} past booking card(s) show '
              'no price',
        );
      },
    );
  });
}
