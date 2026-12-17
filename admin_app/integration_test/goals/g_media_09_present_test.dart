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

import 'package:admin_app/core/keys.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'lib.dart';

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

    await walk.step(tester, 'cover-drawn', 'The cover block draws the club cover', () async {
      await openTab(tester, ShellKeys.accountTab, AccountKeys.avatarUploadButton);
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
