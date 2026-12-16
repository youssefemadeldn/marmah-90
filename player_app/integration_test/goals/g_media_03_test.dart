// G-MEDIA-03: A player sets their own photo.
//
// From docs/phases/PHASE-E-GOALS.md (accepted 2026-12-16):
//   Start: a player signed in, no photo.
//   Steps: open the profile, choose the photo, pick, crop, wait.
//   Pass: the profile shows the photo with initials no longer drawn; a second player looking at the
//   same club's board sees the photo on the booked slot.
//
// Two layers, kept apart on purpose:
//   - The screen layer runs on any build: Profile carries the photo control, and tapping it starts
//     the flow.
//   - The upload layer runs only on a build compiled with
//     --dart-define=WALK_PICKER_ASSET=assets/walk/walk-photo.png. It proves the plumbing end to end
//     (downscale, presign, PUT, commit, the circle drawing the new picture, and the picture surviving
//     a reload from the server). It proves nothing about the system picker.
//
// Not walked here, and said so in the walk document: the second player's view of the board card. It
// needs two accounts on one board, and this walk holds one. The card itself is drawn from
// `bookedByAvatarUrl`, which the API shape guard pins and the admin board walk covers.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:player_app/core/keys.dart';

import 'lib.dart';

const bool _seamBuilt = bool.hasEnvironment('WALK_PICKER_ASSET');

/// The circle the photo is drawn in: the avatar button only exists inside it, so its ClipOval
/// ancestor is the one place a photo can be.
Finder get _avatarCircle => find
    .ancestor(
      of: find.byKey(ProfileKeys.avatarButton),
      matching: find.byType(ClipOval),
    )
    .first;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-MEDIA-03 sets the player photo from the profile', (tester) async {
    assertStagingBuild();
    final email = requireAccount('PLAYER_EMAIL', TestAccounts.playerEmail);
    final password = requireAccount('PLAYER_PASSWORD', TestAccounts.playerPassword);
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-MEDIA-03');

    await walk.step(tester, 'signed-in', 'The player is signed in and the shell is up', () async {
      await launchApp();
      await enterFirstClub(tester);
      await signInPlayer(tester, email: email, password: password);
    });

    await walk.step(tester, 'profile', 'The player opens Profile', () async {
      await openProfile(tester);
    });

    await walk.step(tester, 'photo-control', 'Profile offers the photo control', () async {
      final control = await pumpUntil(
        tester,
        () => find.byKey(ProfileKeys.avatarButton).evaluate().isNotEmpty,
      );
      expect(control, isTrue, reason: 'Profile has no photo control (${ProfileKeys.avatarButton})');
    });

    if (!_seamBuilt) {
      await walk.step(tester, 'no-seam', 'This build has no picker seam, so the upload is not walked', () async {
        expect(_seamBuilt, isFalse);
      });
      return;
    }

    await walk.step(tester, 'upload', 'The bundled picture goes up and the circle draws it', () async {
      await tester.tap(find.byKey(ProfileKeys.avatarButton));
      final started = await pumpUntil(
        tester,
        () => find.byKey(ProfileKeys.avatarProgress).evaluate().isNotEmpty,
        timeout: const Duration(seconds: 20),
      );
      expect(started, isTrue, reason: 'the upload never started (no progress ring appeared)');
      final finished = await pumpUntil(
        tester,
        () => find.byKey(ProfileKeys.avatarProgress).evaluate().isEmpty,
        timeout: const Duration(seconds: 90),
      );
      expect(finished, isTrue, reason: 'the upload never finished (the progress ring stayed)');
      expect(
        find.descendant(of: _avatarCircle, matching: find.byType(Image)),
        findsWidgets,
        reason: 'the circle still draws initials: the committed photo did not reach it',
      );
    });

    await walk.step(tester, 'reload', 'The photo survives leaving Profile and coming back', () async {
      // A second tab and back: the block is rebuilt from the profile the server returns, so a
      // picture that only lived in this widget's state would be gone here.
      await tester.tap(find.byKey(ShellKeys.homeTab));
      await tester.pump(const Duration(milliseconds: 600));
      await openProfile(tester);
      final photo = await pumpUntil(
        tester,
        () => find.byKey(ProfileKeys.avatarButton).evaluate().isNotEmpty &&
            find.descendant(of: _avatarCircle, matching: find.byType(Image)).evaluate().isNotEmpty,
        timeout: const Duration(seconds: 30),
      );
      expect(photo, isTrue, reason: 'the photo did not come back from the server after a reload');
    });
  });
}
