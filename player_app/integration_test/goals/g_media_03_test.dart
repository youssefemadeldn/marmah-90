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

/// The block the photo is drawn in. The button and the circle are siblings inside the block's Stack, not
/// parent and child, so the Stack above the button is the anchor: an ancestor search for the ClipOval
/// found nothing, and the walk failed on a picture that was on the screen (run 49831274074).
Finder get _avatarBlock => find.ancestor(
      of: find.byKey(ProfileKeys.avatarButton),
      matching: find.byType(Stack),
    );

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-MEDIA-03 sets the player photo from the profile', (tester) async {
    assertStagingBuild();
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-MEDIA-03');

    await walk.step(tester, 'signed-in', 'The player is signed in and the shell is up', () async {
      await launchApp();
      await enterFirstClub(tester);
      // A fresh account, because the goal starts with no photo and initials on screen, and the shared
      // staging player keeps whatever photo the last run gave it.
      await registerWalkAccount(tester, 'G-MEDIA-03');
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
      // The circle draws initials first. That is the state the goal starts in, and it is asserted rather
      // than assumed, because a photo that was already there would make the next check say nothing.
      expect(
        find.descendant(of: _avatarBlock, matching: find.byType(Image)),
        findsNothing,
        reason: 'the circle already draws a picture, so this account did not start with no photo',
      );
      await tester.tap(find.byKey(ProfileKeys.avatarButton));
      // The picture is the proof: it can only be drawn from a URL the commit returned, so waiting for it
      // waits for the whole chain. The progress ring is not asserted because a 18 KB upload can come and
      // go between two pumps.
      final drawn = await pumpUntil(
        tester,
        () => find.descendant(of: _avatarBlock, matching: find.byType(Image)).evaluate().isNotEmpty,
        timeout: const Duration(seconds: 120),
      );
      expect(drawn, isTrue, reason: 'the circle still draws initials after the upload: the committed photo did not reach it');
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
            find.descendant(of: _avatarBlock, matching: find.byType(Image)).evaluate().isNotEmpty,
        timeout: const Duration(seconds: 30),
      );
      expect(photo, isTrue, reason: 'the photo did not come back from the server after a reload');
    });
  });
}
