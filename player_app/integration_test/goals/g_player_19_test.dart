// G-PLAYER-19: Read the privacy policy.
//
// From tests/goals/player-app-goals.md (frozen, owner-approved 2026-12-07):
//   Roles: Player; seen by: -
//   Start: signed in, on Profile.
//   1. Player: taps the privacy row.
//   End, on screen: the privacy screen with its six paragraphs, and back returns
//   to Profile.
//   End, in the data: none changed.
//
// The paragraphs live in a ListView, which builds only what fits on screen, so
// the walk scrolls to the bottom and collects the paragraphs it sees instead of
// assuming all six are built at once. A paragraph is a text long enough to be
// one; the app bar title is not.
//
// Run it with:
//   scripts/emulator-walk.sh player_app \
//     integration_test/goals/g_player_19_test.dart player-G-PLAYER-19 \
//     com.marmah90.player.staging

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart' show ListView, Text;
import 'package:player_app/core/keys.dart';

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-PLAYER-19 reads the privacy policy', (tester) async {
    assertStagingBuild();
    final email = requireAccount('PLAYER_EMAIL', TestAccounts.playerEmail);
    final password = requireAccount(
      'PLAYER_PASSWORD',
      TestAccounts.playerPassword,
    );
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-PLAYER-19');

    await walk.step(
      tester,
      'signed-in',
      'Player is signed in and the shell is up',
      () async {
        await launchApp();
        await signInPlayer(tester, email: email, password: password);
      },
    );

    await walk.step(
      tester,
      'profile',
      'Player opens Profile',
      () async {
        await openProfile(tester);
        final tile = await pumpUntil(
          tester,
          () => onScreen(ProfileKeys.privacyTile),
        );
        expect(
          tile,
          isTrue,
          reason: 'Profile shows no privacy row (waited 30s for '
              '${ProfileKeys.privacyTile})',
        );
      },
    );

    await walk.step(
      tester,
      'privacy',
      'Player taps the privacy row and the policy opens',
      () async {
        await tester.tap(find.byKey(ProfileKeys.privacyTile));
        final opened = await pumpUntil(
          tester,
          () => onScreen(PrivacyKeys.screen),
        );
        expect(
          opened,
          isTrue,
          reason: 'the privacy screen never opened (waited 30s for '
              '${PrivacyKeys.screen})',
        );
      },
    );

    await walk.step(
      tester,
      'paragraphs',
      'Player reads the six paragraphs',
      () async {
        final seen = <String>{};
        void collect() {
          for (final text in tester.widgetList<Text>(
            find.descendant(
              of: find.byKey(PrivacyKeys.screen),
              matching: find.byType(Text),
            ),
          )) {
            final data = text.data ?? '';
            // A paragraph, not the app bar title: the policy's paragraphs are
            // sentences, the title is a few words.
            if (data.trim().length > 40) seen.add(data);
          }
        }

        collect();
        final list = find.descendant(
          of: find.byKey(PrivacyKeys.screen),
          matching: find.byType(ListView),
        );
        for (var i = 0; i < 8 && seen.length < 6; i++) {
          await tester.drag(list.first, const Offset(0, -300));
          await tester.pump(const Duration(milliseconds: 200));
          collect();
        }
        expect(
          seen.length,
          6,
          reason: 'the privacy screen showed ${seen.length} paragraph(s); the '
              'goal says six',
        );
      },
    );

    await walk.step(
      tester,
      'back',
      'Back returns to Profile',
      () async {
        await goBack(tester);
        final back = await pumpUntil(
          tester,
          () => onScreen(ProfileKeys.privacyTile),
        );
        expect(back, isTrue, reason: 'back did not return to Profile');
      },
    );
  });
}
