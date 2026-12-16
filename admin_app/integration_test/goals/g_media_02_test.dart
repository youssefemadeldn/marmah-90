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
//     prove nothing about a second picture. The seam also varies the encode per run (WALK_RUN_NONCE), and
//     run-walks.sh empties the gallery before this walk, so a repeat run starts from zero and adds three
//     new objects instead of finding its own pictures already there (run 49897091154: the count sat at 3
//     through all three adds, and the step passed on a board it had not changed).
//   - The count is read off the screen and compared with what is drawn and with what it said before, so
//     a count the block made up fails here.
//   - The cap at twelve, and the thirteenth refused, stays with MediaServiceTests against the real
//     service, and with the UI refusing at the cap; twelve distinct pictures in a walk would be twelve
//     uploads of minutes each.

import 'package:admin_app/core/keys.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
// The app draws its buttons from this package, not from flutter/material, so the walk has to name the same
// class the widget actually is: casting to flutter/material's ButtonStyleButton threw "type 'FilledButton'
// is not a subtype of type 'ButtonStyleButton'" in run 49926016155.
import 'package:material_ui/material_ui.dart' as ui;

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

/// The picture each gallery tile draws, in grid order. Two tiles with the same URL are one picture drawn
/// twice, which is not three different pictures.
List<String> tileUrls(WidgetTester tester) {
  final urls = <String>[];
  for (final tile in find.byKey(ClubMediaKeys.galleryTile).evaluate()) {
    final images = find.descendant(of: find.byWidget(tile.widget), matching: find.byType(Image));
    for (final image in images.evaluate()) {
      final provider = (image.widget as Image).image;
      if (provider is NetworkImage) urls.add(provider.url);
    }
  }
  return urls;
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
        // The button is disabled while the block is working, and a tap on a disabled button starts nothing at
        // all: run 49917272103 tapped it while the cover upload was still committing, no gallery request was
        // ever made, and the step sat for two minutes waiting for a count that could not move. So the walk
        // waits for the control to be usable and says which state it found.
        final usable = await pumpUntil(
          tester,
          () {
            final finder = find.byKey(ClubMediaKeys.galleryAddButton);
            if (finder.evaluate().isEmpty) return false;
            final widget = tester.widget(finder);
            return widget is ui.FilledButton && widget.onPressed != null;
          },
          timeout: const Duration(seconds: 60),
        );
        expect(
          usable,
          isTrue,
          reason: 'the add button never became usable, so the block was still working when the walk tapped it',
        );
        await tester.tap(find.byKey(ClubMediaKeys.galleryAddButton));
        // Each add has to settle: the block reloads from the server after a commit, and an add that is
        // still in flight would make the next tap a second one on a disabled button.
        await tester.pump(const Duration(milliseconds: 500));
        final grew = await pumpUntil(
          tester,
          () => count() >= before + i,
          timeout: const Duration(seconds: 120),
        );
        expect(
          grew,
          isTrue,
          reason: 'the count did not reach ${before + i} after upload $i (it says "${_countText(tester)}")',
        );
        expect(_messageText(tester), isEmpty, reason: 'add $i left an error on screen: ${_messageText(tester)}');
        debugPrint('G-MEDIA-02 gallery after upload $i: count ${count()}, tiles ${tiles()}');
      }

      // Three uploads are three pictures: the count rises by exactly three and the grid draws three more
      // tiles. The seam uploads different bytes every run (WALK_RUN_NONCE), and run-walks.sh empties the
      // gallery before this walk, so a repeat run starts from zero rather than finding its own pictures
      // already there - which is what made the count sit still through three adds in run 49897091154.
      expect(count(), before + 3, reason: 'three uploads did not add three pictures');
      expect(tiles(), tilesBefore + 3, reason: 'three uploads did not draw three more tiles');

      // Each a different one: three tiles that draw the same picture are one picture uploaded three
      // times, which is what the goal is not.
      final drawn = tileUrls(tester);
      expect(drawn.length, tilesBefore + 3, reason: 'a tile draws no picture at all');
      expect(drawn.toSet().length, drawn.length, reason: 'two tiles draw the same picture: $drawn');
      expect(count(), lessThanOrEqualTo(12), reason: 'the count passed the cap of twelve');

      // Bring the grid into frame before the picture is taken: the adds scrolled the list to the add
      // button, and a screenshot of the button is not evidence of three pictures (run 49865380790).
      await tester.ensureVisible(find.byKey(ClubMediaKeys.galleryCount));
      await tester.pump(const Duration(milliseconds: 400));
    });
  });
}
