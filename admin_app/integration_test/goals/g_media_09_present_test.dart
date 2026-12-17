// G-MEDIA-09, present half: the club's cover is drawn before it is taken down.
//
// From docs/phases/PHASE-E-GOALS.md, G-MEDIA-09: a super admin removes a club's cover in the portal, and
// it stops rendering in both apps on the next fetch. The goal is one pair of walks per app, ordered by the
// takedown rather than by the run: this one runs while the cover is set, the takedown happens in the
// portal, and `g_media_09_absent_test.dart` runs after it. `scripts/walk-list.sh` carries the two as their
// own groups so the order is a property of the workflow, not of a person remembering.
//
// This half proves the starting state: the admin app's cover block draws the club's cover, which is the
// picture the absent half will find gone. Without it a green absent half would say nothing - a block that
// never drew a cover would pass both.
//
// The pair changes state and nothing else puts it back: after the absent half the club has no cover, so a
// present half that only observed would fail on the next cycle. This half therefore *ensures* a cover when
// the club has none, by uploading one through the club admin's own upload control - the same button, the
// same presign, PUT and commit - with the seam standing in for the system picker, which is the only part
// the seam touches. present, absent, present is repeatable without a person restoring anything.
//
// What the pair leaves behind, written down rather than discovered: the club's cover removed, its row
// Removed with who and when, and the object still in the bucket until the grace-period job's next cycle
// deletes it. The next present half uploads a new cover, which is a new object and a new row.

import 'package:admin_app/core/keys.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'lib.dart';

const bool _seamBuilt = bool.hasEnvironment('WALK_PICKER_ASSET');

/// The picture the cover block draws, or null when it draws none.
String? coverDrawn(WidgetTester tester) {
  final finder = find.byKey(ClubMediaKeys.coverImage);
  if (finder.evaluate().isEmpty) return null;
  for (final element in finder.evaluate()) {
    final image = element.widget as Image;
    final provider = image.image;
    if (provider is NetworkImage) return provider.url;
  }
  return '';
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-MEDIA-09 present: the admin app draws the cover', (tester) async {
    assertStagingBuild();
    final email = requireAccount('ADMIN_EMAIL', TestAccounts.adminEmail);
    final password = requireAccount('ADMIN_PASSWORD', TestAccounts.adminPassword);
    await binding.convertFlutterSurfaceToImage();

    final walk = Walk(binding, 'G-MEDIA-09-present');

    await walk.step(tester, 'sign-in', 'The club admin is signed in', () async {
      await launchApp();
      await signInAdmin(tester, email: email, password: password);
    });

    await walk.step(tester, 'ensure-cover', 'The club has a cover, uploaded here when it had none', () async {
      await openTab(tester, ShellKeys.accountTab, AccountKeys.avatarUploadButton);
      final block = await pumpUntil(
        tester,
        () => find.byKey(ClubMediaKeys.coverUploadButton).evaluate().isNotEmpty,
        timeout: const Duration(seconds: 60),
      );
      expect(block, isTrue, reason: 'the cover block is not on the account tab');

      final had = find.byKey(ClubMediaKeys.coverImage).evaluate().isNotEmpty;
      debugPrint('G-MEDIA-09 present: the block drew a cover before this step: $had');
      if (had) return;

      // No cover: the last cycle's absent half took it down. Put one back the way a club admin does.
      expect(_seamBuilt, isTrue,
          reason: 'the club has no cover and this build has no picker seam, so the walk cannot restore one');
      await tester.ensureVisible(find.byKey(ClubMediaKeys.coverUploadButton));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(ClubMediaKeys.coverUploadButton));
      final restored = await pumpUntil(
        tester,
        () => find.byKey(ClubMediaKeys.coverImage).evaluate().isNotEmpty,
        timeout: const Duration(seconds: 120),
      );
      expect(restored, isTrue, reason: 'the cover was uploaded and the block never drew it');
      debugPrint('G-MEDIA-09 present: restored the cover to ${coverDrawn(tester)}');
    });

    await walk.step(tester, 'cover-drawn', 'The cover block draws the club cover', () async {
      final present = await pumpUntil(
        tester,
        () => find.byKey(ClubMediaKeys.coverImage).evaluate().isNotEmpty,
        timeout: const Duration(seconds: 60),
      );
      expect(present, isTrue, reason: 'the cover block drew no cover before the takedown (no ${ClubMediaKeys.coverImage})');
      // The remove control only draws when there is a cover, so it is the screen's own second answer.
      expect(find.byKey(ClubMediaKeys.coverRemoveButton), findsOneWidget,
          reason: 'the block draws a cover but offers no remove control');
      debugPrint('G-MEDIA-09 present: the cover block draws ${coverDrawn(tester)}');
    });
  });
}
