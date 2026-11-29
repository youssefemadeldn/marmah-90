import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Notifications silently never worked once because nothing asked for permission at first launch.
void main() {
  test('Android manifest declares the notification permission', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('android.permission.POST_NOTIFICATIONS'));
  });

  test('Home screen asks for notification permission with an explanation', () {
    final home = File('lib/features/slots/presentation/pages/home_screen/home_screen.dart').readAsStringSync();
    expect(home, contains('requestAndRegister'));
    expect(home, contains('pushPromptMessage'));
  });

  test('Notifications screen shows diagnostics, a re-enable path and a test button', () {
    final screen = File('lib/features/notifications/presentation/pages/notifications_screen.dart').readAsStringSync();
    expect(screen, contains('openSystemSettings'));
    expect(screen, contains('sendTest'));
    expect(screen, contains('pushRegisteredLabel'));
  });
}
