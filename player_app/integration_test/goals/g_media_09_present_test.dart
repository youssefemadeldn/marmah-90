// G-MEDIA-09, present half: a player sees the club's cover on its card before it is taken down.
//
// From docs/phases/PHASE-E-GOALS.md, G-MEDIA-09: a super admin removes a club's cover in the portal, and
// it stops rendering in both apps on the next fetch. The player app draws the cover on the club card in
// the marketplace, and only when the payload carries one, so the pair of walks is: this one finds a cover
// on the card, the takedown happens in the portal, and `g_media_09_absent_test.dart` finds none.
//
// The staging board has one club with pictures, so "a card draws a cover" is the club the takedown is
// about; the walk prints the card ids it found so the two halves can be read against each other.
//
// This half does not create state and cannot: a player has no way to give a club a cover. The admin app's
// present half is what restores one after a takedown, and the two jobs start together, so this half waits
// for that cover to reach its own fetch - re-entering the list once if the first load came before the
// upload landed - and says which of the two happened in its log. If the cover never appears, the reason
// names that dependency instead of blaming the card.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:player_app/core/keys.dart';

import 'lib.dart';

/// The club ids whose card draws a cover, read off the cards' own keys rather than guessed.
List<String> cardsWithCover(WidgetTester tester) {
  final ids = <String>[];
  final cards = find.byWidgetPredicate((widget) {
    final key = widget.key;
    return key is ValueKey<String> && key.value.startsWith('clubs.clubCard.');
  });
  for (final element in cards.evaluate()) {
    final key = element.widget.key as ValueKey<String>;
    final id = key.value.substring('clubs.clubCard.'.length);
    if (find.descendant(of: find.byKey(ClubsKeys.clubCard(id)), matching: find.byKey(ClubsKeys.coverImage)).evaluate().isNotEmpty) {
      ids.add(id);
    }
  }
  return ids;
}

/// Brings the app to the club list the player lands on, from wherever it opens.
Future<void> toClubList(WidgetTester tester) async {
  final there = await pumpUntil(tester, () => onScreen(ClubsKeys.list), timeout: const Duration(seconds: 25));
  if (there) return;
  if (onScreen(HomeKeys.slotList)) {
    await goBack(tester);
    await pumpUntil(tester, () => onScreen(ClubsKeys.list), timeout: const Duration(seconds: 20));
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-MEDIA-09 present: the club card draws the cover', (tester) async {
    assertStagingBuild();
    final email = requireAccount('PLAYER_EMAIL', TestAccounts.playerEmail);
    final password = requireAccount('PLAYER_PASSWORD', TestAccounts.playerPassword);
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-MEDIA-09-present');

    await walk.step(tester, 'signed-in', 'The player is signed in and on the club list', () async {
      await launchApp();
      await signInPlayer(tester, email: email, password: password);
      await toClubList(tester);
    });

    await walk.step(tester, 'cover-drawn', 'A club card draws its cover', () async {
      var drawn = await pumpUntil(
        tester,
        () => find.byKey(ClubsKeys.coverImage).evaluate().isNotEmpty,
        timeout: const Duration(seconds: 90),
      );
      if (!drawn) {
        // The first load may have been fetched before the admin present half's restore landed. Leaving the
        // list and coming back asks the server again, which is what a person does.
        debugPrint('G-MEDIA-09 present: no cover on the first load, re-entering the list once');
        await enterFirstClub(tester);
        await goBack(tester);
        await pumpUntil(tester, () => onScreen(ClubsKeys.list), timeout: const Duration(seconds: 20));
        drawn = await pumpUntil(
          tester,
          () => find.byKey(ClubsKeys.coverImage).evaluate().isNotEmpty,
          timeout: const Duration(seconds: 60),
        );
      }
      final ids = cardsWithCover(tester);
      debugPrint('G-MEDIA-09 present: ${ids.length} club card(s) draw a cover: $ids');
      expect(drawn, isTrue,
          reason: 'no club card drew a cover before the takedown (no ${ClubsKeys.coverImage}); the admin '
              'present half restores one, so this is either that upload failing or this fetch never '
              'seeing it');
      expect(ids, isNotEmpty, reason: 'the cover is drawn somewhere other than a club card, so it is not the card the goal means');
    });
  });
}
