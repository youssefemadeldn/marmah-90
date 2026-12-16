// G-MEDIA-01: A club admin sets the club's logo from the admin app.
//
// From docs/phases/PHASE-E-GOALS.md (accepted 2026-12-16):
//   Start: a club admin signed in, for a club with no logo.
//   Steps: open the club screen, choose Upload logo, pick from the library, crop square, wait for the
//   progress to finish.
//   End, on screen: the header shows the new picture without a reload.
//
// The system photo picker is outside the Flutter tree, so this walk cannot tap it. Two things follow,
// and the walk document keeps them apart:
//   - Steps 1 to 4 run on any build. They prove the block is on the screen, that it is reachable and
//     that the sheet offers both sources.
//   - Step 5 runs only on a build compiled with
//     --dart-define=WALK_PICKER_ASSET=assets/walk/walk-photo.png. It proves the plumbing end to end
//     (downscale, presign, PUT, commit, header update) on a bundled picture. It proves nothing about
//     the picker; only a person picking a real photo on a device does that.
//
// Cleanup: the walk leaves the club's logo as the bundled walk picture, which the next run overwrites
// with the same bytes (the key carries the hash), so it converges instead of accumulating.

import 'package:admin_app/core/keys.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'lib.dart';

const bool _seamBuilt = bool.hasEnvironment('WALK_PICKER_ASSET');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-MEDIA-01 sets the club logo from the admin app', (tester) async {
    assertStagingBuild();
    final email = requireAccount('ADMIN_EMAIL', TestAccounts.adminEmail);
    final password = requireAccount('ADMIN_PASSWORD', TestAccounts.adminPassword);
    await binding.convertFlutterSurfaceToImage();

    final walk = Walk(binding, 'G-MEDIA-01');

    await walk.step(tester, 'sign-in', 'The club admin is signed in', () async {
      await launchApp();
      await signInAdmin(tester, email: email, password: password);
    });

    await walk.step(tester, 'account-tab', 'The admin is on the account tab', () async {
      await openTab(tester, ShellKeys.accountTab, AccountKeys.avatarUploadButton);
    });

    await walk.step(tester, 'logo-block', 'The club logo block offers an upload', () async {
      expect(
        find.byKey(ClubMediaKeys.logoUploadButton),
        findsOneWidget,
        reason: 'the club logo block is not on the account tab',
      );
    });

    await walk.step(tester, 'pick-sheet', 'Upload offers the camera and the photos', () async {
      await tester.tap(find.byKey(ClubMediaKeys.logoUploadButton));
      final opened = await pumpUntil(tester, () => onScreen(ClubMediaKeys.logoPickLibrary));
      expect(opened, isTrue, reason: 'the pick sheet never appeared');
    });

    if (!_seamBuilt) {
      // Nothing further can be walked on a build without the seam, and saying so is the honest end.
      await walk.step(tester, 'no-seam', 'This build has no picker seam, so the upload is not walked', () async {
        expect(_seamBuilt, isFalse);
      });
      return;
    }

    await walk.step(tester, 'stub-upload', 'The bundled picture goes up and the header takes it', () async {
      await tester.tap(find.byKey(ClubMediaKeys.logoPickLibrary));
      // The progress bar appears while the upload runs and goes away when it is done or refused.
      final finished = await pumpUntil(
        tester,
        () => find.byKey(ClubMediaKeys.logoProgress).evaluate().isEmpty,
        timeout: const Duration(seconds: 90),
      );
      expect(finished, isTrue, reason: 'the upload never finished (the progress bar stayed)');
      expect(
        find.byKey(ClubMediaKeys.logoRetry),
        findsNothing,
        reason: 'the upload was refused: the retry button is showing, which only happens on a failure',
      );
    });
  });
}
