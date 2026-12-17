// G-MEDIA-09, absent half: after the portal takedown, the admin app draws no cover at all.
//
// Run after `g_media_09_present_test.dart` and after the cover was taken down in the portal. What this
// asserts is the screen, not the API: no cover image, no remove control, and the block still offering an
// upload, which is what a club with no cover looks like.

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

  testWidgets('G-MEDIA-09 absent: the admin app draws no cover after the takedown', (tester) async {
    assertStagingBuild();
    final email = requireAccount('ADMIN_EMAIL', TestAccounts.adminEmail);
    final password = requireAccount('ADMIN_PASSWORD', TestAccounts.adminPassword);
    await binding.convertFlutterSurfaceToImage();

    final walk = Walk(binding, 'G-MEDIA-09-absent');

    await walk.step(tester, 'sign-in', 'The club admin is signed in', () async {
      await launchApp();
      await signInAdmin(tester, email: email, password: password);
    });

    await walk.step(tester, 'cover-absent', 'The cover block draws no cover', () async {
      await openTab(tester, ShellKeys.accountTab, AccountKeys.avatarUploadButton);
      final loaded = await pumpUntil(
        tester,
        () => find.byKey(ClubMediaKeys.coverUploadButton).evaluate().isNotEmpty,
        timeout: const Duration(seconds: 60),
      );
      expect(loaded, isTrue, reason: 'the cover block is not on the account tab');
      // A fetch after the takedown, which is what the goal says: the block was loaded after the cover
      // was cleared on the server.
      expect(find.byKey(ClubMediaKeys.coverImage), findsNothing,
          reason: 'the cover block still draws a cover after the takedown: ${coverDrawn(tester)}');
      expect(find.byKey(ClubMediaKeys.coverRemoveButton), findsNothing,
          reason: 'the block still offers to remove a cover, so it thinks there is one');
    });
  });
}
