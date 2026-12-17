// A phone-side upload from a 4000 x 3000 fixture with synthetic GPS EXIF.
// The bundled picker seam does not exercise the system picker. The workflow checks
// the actual stored object; the screen alone cannot verify its bytes.
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:player_app/core/keys.dart';
import 'package:player_app/features/profile/presentation/widgets/avatar_block.dart';

import 'lib.dart';

const _fixture = 'assets/walk/g-media-11-4000.jpg';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('G-MEDIA-11 uploads the 4000 px avatar fixture', (tester) async {
    assertStagingBuild();
    expect(const String.fromEnvironment('WALK_PICKER_ASSET'), _fixture);
    await prepareScreenshots(binding);
    final walk = Walk(binding, 'G-MEDIA-11');
    final button = find.byKey(ProfileKeys.avatarButton);
    final photo = find.descendant(
      of: find.byType(PlayerAvatarBlock),
      matching: find.byType(Image),
    );

    await walk.step(tester, 'profile', 'A fresh account opens Profile', () async {
      await launchApp();
      await enterFirstClub(tester);
      await registerWalkAccount(tester, 'G-MEDIA-11');
      await openProfile(tester);
      expect(button, findsOneWidget);
      expect(photo, findsNothing);
    });

    await walk.step(tester, 'uploaded', 'The fixture uploads and the profile shows it', () async {
      await tester.tap(button);
      final drawn = await pumpUntil(tester, () => photo.evaluate().isNotEmpty,
          timeout: const Duration(seconds: 120));
      expect(drawn, isTrue, reason: 'profile never received the committed avatar');
      expect(photo, findsOneWidget);
      final provider = tester.widget<Image>(photo).image;
      expect(provider, isA<NetworkImage>());
      debugPrint('== harness: G-MEDIA-11 committed avatar ${(provider as NetworkImage).url}');
    });
  });
}
