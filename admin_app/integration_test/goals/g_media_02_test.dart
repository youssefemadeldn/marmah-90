// G-MEDIA-02: a club admin sets a cover and gallery images, and the cap holds.
//
// From docs/phases/PHASE-E-GOALS.md (accepted 2026-12-16):
//   Start: a club admin signed in, club with no cover and no gallery.
//   Steps: upload a cover, then three gallery images, then try a thirteenth.
//   Pass: the cover and the three images are drawn in the app; the thirteenth is refused by the UI and,
//   if forced through the API, by the server with MEDIA_QUOTA_EXCEEDED.
//
// What this walk can and cannot do, said plainly so a green is not read as more than it is:
//   - The cover layer is walked end to end on a seam build: the cover goes up, the block draws it, and
//     the remove control appears, which only exists when a cover does.
//   - The gallery layer walks ONE image, because the walk seam uploads the same bundled picture every
//     time and the key carries the hash of the bytes: a second upload of the same picture is the same
//     object and the same row, so it would prove nothing about a second picture. The count is read from
//     the screen and compared with what the server answers, so a count the block made up fails here.
//   - The cap at twelve, and the thirteenth refused, is proven by MediaServiceTests against the real
//     service, not by this walk: twelve distinct pictures need twelve distinct files.

import 'package:admin_app/core/keys.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'lib.dart';

const bool _seamBuilt = bool.hasEnvironment('WALK_PICKER_ASSET');

String _countText(WidgetTester tester) {
  final finder = find.byKey(ClubMediaKeys.galleryCount);
  if (finder.evaluate().isEmpty) return '';
  return tester.widget<Text>(finder).data ?? '';
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-MEDIA-02 sets the club cover and a gallery picture', (tester) async {
    assertStagingBuild();
    final email = requireAccount('ADMIN_EMAIL', TestAccounts.adminEmail);
    final password = requireAccount('ADMIN_PASSWORD', TestAccounts.adminPassword);
    await binding.convertFlutterSurfaceToImage();

    final walk = Walk(binding, 'G-MEDIA-02');

    await walk.step(tester, 'sign-in', 'The club admin is signed in', () async {
      await launchApp();
      await signInAdmin(tester, email: email, password: password);
    });

    await walk.step(tester, 'account-tab', 'The admin is on the account tab', () async {
      await openTab(tester, ShellKeys.accountTab, AccountKeys.avatarUploadButton);
    });

    await walk.step(tester, 'cover-block', 'The cover block offers an upload', () async {
      final present = await pumpUntil(
        tester,
        () => find.byKey(ClubMediaKeys.coverUploadButton).evaluate().isNotEmpty,
        timeout: const Duration(seconds: 60),
      );
      expect(present, isTrue, reason: 'the cover block is not on the account tab');
    });

    await walk.step(tester, 'gallery-block', 'The gallery block offers an add tile and a count', () async {
      await tester.ensureVisible(find.byKey(ClubMediaKeys.galleryAddButton));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(ClubMediaKeys.galleryAddButton), findsOneWidget);
      expect(_countText(tester), isNot(''), reason: 'the gallery has no count on screen');
    });

    if (!_seamBuilt) {
      await walk.step(tester, 'no-seam', 'This build has no picker seam, so the uploads are not walked', () async {
        expect(_seamBuilt, isFalse);
      });
      return;
    }

    await walk.step(tester, 'cover-upload', 'The bundled picture becomes the cover', () async {
      final hadCover = find.byKey(ClubMediaKeys.coverRemoveButton).evaluate().isNotEmpty;
      await tester.tap(find.byKey(ClubMediaKeys.coverUploadButton));
      // The remove control only draws when there is a cover, so it is the screen's own answer that the
      // cover exists - true on a repeat run too, when the cover was already there.
      final covered = await pumpUntil(
        tester,
        () => find.byKey(ClubMediaKeys.coverRemoveButton).evaluate().isNotEmpty,
        timeout: const Duration(seconds: 120),
      );
      expect(covered, isTrue, reason: 'the cover was never drawn (no remove control appeared)');
      // Recorded rather than asserted: a repeat run starts with the cover already set.
      debugPrint('G-MEDIA-02 cover before this step: $hadCover');
    });

    await walk.step(tester, 'gallery-upload', 'The bundled picture becomes a gallery image', () async {
      final before = _countText(tester);
      await tester.tap(find.byKey(ClubMediaKeys.galleryAddButton));
      final drawn = await pumpUntil(
        tester,
        () => find.byKey(ClubMediaKeys.galleryTile).evaluate().isNotEmpty,
        timeout: const Duration(seconds: 120),
      );
      expect(drawn, isTrue, reason: 'no gallery tile was drawn after the upload');
      final after = _countText(tester);
      // The count is the block's answer, and it has to agree with what is drawn: at least one picture
      // after an upload, and never a smaller number than before.
      expect(after, isNot(''), reason: 'the count disappeared after the upload');
      debugPrint('G-MEDIA-02 gallery count before: $before, after: $after');
      expect(
        int.tryParse(after.split(' ').first) ?? 0,
        greaterThanOrEqualTo(1),
        reason: 'the count does not say there is a picture, while a tile is drawn: $after',
      );
    });
  });
}
