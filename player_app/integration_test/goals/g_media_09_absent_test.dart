// G-MEDIA-09, absent half: after the takedown, no club card draws a cover.
//
// Run after `g_media_09_present_test.dart` and after the cover was taken down in the portal. The card is
// the same screen the present half looked at, so the pair says the takedown reached the player app's
// fetch rather than only the API.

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

  testWidgets('G-MEDIA-09 absent: no club card draws a cover after the takedown', (tester) async {
    assertStagingBuild();
    final email = requireAccount('PLAYER_EMAIL', TestAccounts.playerEmail);
    final password = requireAccount('PLAYER_PASSWORD', TestAccounts.playerPassword);
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-MEDIA-09-absent');

    await walk.step(tester, 'signed-in', 'The player is signed in and on the club list', () async {
      await launchApp();
      await signInPlayer(tester, email: email, password: password);
      await toClubList(tester);
    });

    await walk.step(tester, 'cover-absent', 'No club card draws a cover', () async {
      final listed = await pumpUntil(
        tester,
        () => onScreen(ClubsKeys.list),
        timeout: const Duration(seconds: 45),
      );
      expect(listed, isTrue, reason: 'the club list never came up, so nothing was checked');
      final ids = cardsWithCover(tester);
      debugPrint('G-MEDIA-09 absent: ${ids.length} club card(s) still draw a cover: $ids');
      expect(find.byKey(ClubsKeys.coverImage), findsNothing,
          reason: 'a club card still draws a cover after the takedown: $ids');
    });
  });
}
