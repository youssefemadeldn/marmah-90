// G-MEDIA-04: A staff account sets its own photo.
//
// From docs/phases/PHASE-E-GOALS.md (accepted 2026-12-16):
//   Start: a club admin signed in, account screen showing initials.
//   Steps: open the account screen, choose the photo, pick, crop.
//   Pass: the account screen and the users list draw the photo, initials where there is none.
//   Keys: admin.avatarUploadButton.
//
// The goal names two screens, so the walk checks both, and it checks both states on each: initials where
// there is no photo, and the photo with the initials gone once there is one. A walk that only looked for a
// photo would pass on a card that never drew initials at all, which is what the users list did before this
// goal was built out - it drew no picture of any kind.
//
// The system picker and the cropper are outside the Flutter tree. On a build compiled with
// --dart-define=WALK_PICKER_ASSET=... the button runs the same downscale, presign, upload and commit on a
// bundled picture instead; that proves the plumbing and the screens, and proves nothing about the picker.
//
// Cleanup: the photo stays. The seam uploads the same picture every run, the key carries the hash of the
// bytes, so a repeat run lands on the same object and the same row rather than piling up new ones.

import 'package:admin_app/core/keys.dart';
import 'package:flutter/foundation.dart' show ValueKey, debugPrint;
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'lib.dart';

const bool _seamBuilt = bool.hasEnvironment('WALK_PICKER_ASSET');

/// The ids of the member cards on screen, read off the cards' own avatar keys rather than guessed.
List<String> _memberIds(WidgetTester tester) {
  final ids = <String>[];
  final finder = find.byWidgetPredicate((widget) {
    final key = widget.key;
    return key is ValueKey<String> && key.value.startsWith('users.avatar.');
  });
  for (final element in finder.evaluate()) {
    final key = element.widget.key as ValueKey<String>;
    ids.add(key.value.substring('users.avatar.'.length));
  }
  return ids;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-MEDIA-04 sets a staff account photo', (tester) async {
    assertStagingBuild();
    final email = requireAccount('ADMIN_EMAIL', TestAccounts.adminEmail);
    final password = requireAccount('ADMIN_PASSWORD', TestAccounts.adminPassword);
    // The player account is the club's member known to have a photo: the player-photo walk gives it one.
    final playerEmail = requireAccount('PLAYER_EMAIL', TestAccounts.playerEmail);
    await binding.convertFlutterSurfaceToImage();

    final walk = Walk(binding, 'G-MEDIA-04');

    await walk.step(tester, 'sign-in', 'The club admin is signed in', () async {
      await launchApp();
      await signInAdmin(tester, email: email, password: password);
    });

    await walk.step(tester, 'account-circle', 'The account circle draws initials or a photo, one of the two', () async {
      await openTab(tester, ShellKeys.accountTab, AccountKeys.avatarUploadButton);
      final settled = await pumpUntil(
        tester,
        () =>
            find.byKey(AccountKeys.avatarInitials).evaluate().isNotEmpty ||
            find.byKey(AccountKeys.avatarPhoto).evaluate().isNotEmpty,
        timeout: const Duration(seconds: 60),
      );
      expect(settled, isTrue, reason: 'the account circle drew neither initials nor a photo');
      final photo = find.byKey(AccountKeys.avatarPhoto).evaluate().length;
      final initials = find.byKey(AccountKeys.avatarInitials).evaluate().length;
      expect(
        photo + initials,
        1,
        reason: 'the circle draws $photo photos and $initials initials; it has to draw exactly one',
      );
      // Recorded rather than asserted: a repeat run already has a photo on this account.
      debugPrint('G-MEDIA-04 account circle before the upload: photo $photo, initials $initials');
    });

    if (!_seamBuilt) {
      await walk.step(tester, 'no-seam', 'This build has no picker seam, so the upload is not walked', () async {
        expect(_seamBuilt, isFalse);
      });
      return;
    }

    await walk.step(tester, 'photo-up', 'The bundled picture becomes the account photo', () async {
      await tester.tap(find.byKey(AccountKeys.avatarUploadButton));
      final drawn = await pumpUntil(
        tester,
        () => find.byKey(AccountKeys.avatarPhoto).evaluate().isNotEmpty,
        timeout: const Duration(seconds: 120),
      );
      expect(drawn, isTrue, reason: 'the account circle never drew the photo (the upload was refused or never started)');
      // The other half of the same assertion: a photo on screen with the initials still under it would be a
      // circle that draws both, which is not what the goal says.
      expect(
        find.byKey(AccountKeys.avatarInitials),
        findsNothing,
        reason: 'the photo is drawn and the initials are still there',
      );
    });

    await walk.step(tester, 'users-list', 'The users list draws the photo, initials where there is none', () async {
      await openTab(tester, ShellKeys.usersTab, UsersKeys.searchField);
      final loaded = await pumpUntil(
        tester,
        () => _memberIds(tester).isNotEmpty,
        timeout: const Duration(seconds: 60),
      );
      expect(loaded, isTrue, reason: 'the users list drew no member cards');

      // Every card draws exactly one of the two, never both and never neither.
      var withInitials = 0;
      for (final id in _memberIds(tester)) {
        final photo = find.byKey(UsersKeys.avatarPhoto(id)).evaluate().length;
        final initials = find.byKey(UsersKeys.avatarInitials(id)).evaluate().length;
        expect(
          photo + initials,
          1,
          reason: 'member $id draws $photo photos and $initials initials; the card draws exactly one of the two',
        );
        if (initials == 1) withInitials++;
      }
      debugPrint('G-MEDIA-04 users list, unfiltered: $withInitials of ${_memberIds(tester).length} draw initials');
      expect(withInitials, greaterThan(0), reason: 'no member on the list draws initials, so the fallback is unproven');

      // The photo half, found by the screen's own search rather than by scrolling and hoping: the player
      // account is the one the player-photo walk gives a picture to, so its card is the club's member with a
      // photo. Run 50006093960 showed the first four members of the list all without one, which is why the
      // search is here rather than a scroll.
      await tester.enterText(find.byKey(UsersKeys.searchField), playerEmail);
      // The list searches on submit, not on every keystroke: entering the text alone left the unfiltered
      // list on screen for the whole minute in run 50013669024.
      await tester.testTextInput.receiveAction(TextInputAction.search);
      final found = await pumpUntil(
        tester,
        () => _memberIds(tester).length == 1,
        timeout: const Duration(seconds: 60),
      );
      expect(found, isTrue, reason: 'searching for the player account did not leave exactly one member card');
      final id = _memberIds(tester).single;
      expect(find.byKey(UsersKeys.avatarPhoto(id)), findsOneWidget, reason: 'the member who has a photo does not draw it');
      expect(find.byKey(UsersKeys.avatarInitials(id)), findsNothing, reason: 'the member who has a photo still draws initials');
    });
  });
}
