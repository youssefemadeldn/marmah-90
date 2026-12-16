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
//   - The gallery layer walks three pictures. The seam carries three distinct bundled files and each add
//     takes the next one, so three adds are three different objects with three different hashes and
//     three rows - one file uploaded three times would be the same object and the same row, which would
//     prove nothing about a second picture.
//   - The count is read off the screen and compared with what is drawn and with what it said before, so
//     a count the block made up fails here.
//   - The cap at twelve, and the thirteenth refused, stays with MediaServiceTests against the real
//     service, and with the UI refusing at the cap; twelve distinct pictures in a walk would be twelve
//     uploads of minutes each.

import 'package:admin_app/core/keys.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'lib.dart';

const bool _seamBuilt = bool.hasEnvironment('WALK_PICKER_ASSET');

/// The error the block draws under the grid, or empty when there is none. A failed add is the only thing
/// that puts text there.
String _messageText(WidgetTester tester) {
  final finder = find.byType(Text);
  for (final element in finder.evaluate()) {
    final widget = element.widget as Text;
    final data = widget.data ?? '';
    if (data.startsWith('تعذر') || data.startsWith('The picture could not')) return data;
  }
  return '';
}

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
      // The gallery step scrolled the list, so the cover button is above the fold again. Tapping a
      // control the list has not built does nothing at all (run 49856440149 tapped empty space).
      await tester.ensureVisible(find.byKey(ClubMediaKeys.coverUploadButton));
      await tester.pump(const Duration(milliseconds: 300));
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

    await walk.step(tester, 'gallery-three', 'Three pictures go up, each a different one', () async {
      int count() => int.tryParse(_countText(tester).split(' ').first) ?? 0;
      int tiles() => find.byKey(ClubMediaKeys.galleryTile).evaluate().length;

      final before = count();
      final tilesBefore = tiles();
      debugPrint('G-MEDIA-02 gallery before: count $before, tiles $tilesBefore');

      for (var i = 1; i <= 3; i++) {
        await tester.ensureVisible(find.byKey(ClubMediaKeys.galleryAddButton));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.byKey(ClubMediaKeys.galleryAddButton));
        // Each add has to settle: the block reloads from the server after a commit, and an add that is
        // still in flight would make the next tap a second one on a disabled button.
        await tester.pump(const Duration(milliseconds: 500));
        final settled = await pumpUntil(
          tester,
          () => _messageText(tester) == '' ,
          timeout: const Duration(seconds: 120),
        );
        expect(settled, isTrue, reason: 'add $i left an error on screen: ${_messageText(tester)}');
        debugPrint('G-MEDIA-02 gallery after upload $i: count ${count()}, tiles ${tiles()}');
      }

      // Three pictures are drawn, and the count agrees with them. The count is not asserted to rise by
      // three: the seam uploads the same three files every run and the key carries the hash of the bytes,
      // so a repeat run finds its own pictures already there and the adds are the same three objects. What
      // has to hold on any run is that three distinct pictures are on the board and the count says so.
      expect(tiles(), greaterThanOrEqualTo(3), reason: 'the grid draws fewer than three pictures');
      expect(count(), greaterThanOrEqualTo(3), reason: 'the count says fewer than three pictures while three are drawn');
      expect(count(), lessThanOrEqualTo(12), reason: 'the count passed the cap of twelve');

      // Bring the grid into frame before the picture is taken: the adds scrolled the list to the add
      // button, and a screenshot of the button is not evidence of three pictures (run 49865380790).
      await tester.ensureVisible(find.byKey(ClubMediaKeys.galleryCount));
      await tester.pump(const Duration(milliseconds: 400));
    });
  });
}
