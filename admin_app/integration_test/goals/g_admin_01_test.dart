// G-ADMIN-01: Open the app and sign in as an admin.
//
// From tests/goals/admin-app-goals.md (frozen, owner-approved 2026-12-07):
//   Roles: Admin
//   Start: app freshly installed, no session; the seeded admin account.
//   1. Admin: opens the app, waits for the splash.
//   2. Admin: types email and password.
//   3. Admin: taps "Sign in".
//   End, on screen: the schedule board for today.
//   End, in the data: a new RefreshTokens row for the admin.
//
// The goals file records one gap here and this walk lives with it: the admin
// splash screen carries no key, so the splash cannot be asserted. The board's
// own key (ScheduleKeys.generateButton) is what proves the app got past it.
//
// The account is the staging admin account CI hands in as dart defines from
// repository secrets (ADMIN_EMAIL, ADMIN_PASSWORD). No credential is written in
// this file, printed in a log or kept in an artifact; a walk that cannot read
// them refuses to run instead of skipping the goal.
//
// This walk signs one admin in on staging and leaves one refresh token behind.
//
// Run it with:
//   scripts/emulator-walk.sh admin_app \
//     integration_test/goals/g_admin_01_test.dart admin-G-ADMIN-01 \
//     com.marmah90.admin.staging

import 'package:admin_app/core/keys.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-ADMIN-01 opens the app and signs in', (tester) async {
    assertStagingBuild();
    final email = requireAccount('ADMIN_EMAIL', TestAccounts.adminEmail);
    final password = requireAccount(
      'ADMIN_PASSWORD',
      TestAccounts.adminPassword,
    );
    await binding.convertFlutterSurfaceToImage();

    final walk = Walk(binding, 'G-ADMIN-01');

    // The goal's start state: no session, so the app opens on sign-in.
    await walk.step(
      tester,
      'sign-in-screen',
      'Admin starts signed out on the sign-in screen',
      () async {
        await launchApp();
        final arrived = await pumpUntil(
          tester,
          () => onScreen(LoginKeys.emailField),
        );
        expect(
          arrived,
          isTrue,
          reason: 'the app never reached the sign-in screen from a fresh '
              'install (waited 30s for ${LoginKeys.emailField})',
        );
        expect(
          onScreen(ScheduleKeys.generateButton),
          isFalse,
          reason: 'the board is already up, so this is not a signed-out start',
        );
      },
    );

    await walk.step(
      tester,
      'typed',
      'Admin types email and password',
      () async {
        await tester.enterText(find.byKey(LoginKeys.emailField), email);
        await tester.enterText(find.byKey(LoginKeys.passwordField), password);
        await tester.pump();
        expect(
          onScreen(LoginKeys.signInButton),
          isTrue,
          reason: 'the "Sign in" button left the screen while the credentials '
              'were being typed',
        );
      },
    );

    await walk.step(
      tester,
      'signed-in',
      'Admin taps "Sign in" and lands on the schedule board',
      () async {
        await tester.tap(find.byKey(LoginKeys.signInButton));
        final signedIn = await pumpUntil(
          tester,
          () => onScreen(ScheduleKeys.generateButton),
          timeout: const Duration(seconds: 45),
        );
        expect(
          signedIn,
          isTrue,
          reason: 'the app stayed on the sign-in screen after "Sign in" '
              '(waited 45s for ${ScheduleKeys.generateButton}). The staging API '
              'refused this account or the sign-in never completed.',
        );
        expect(
          onScreen(LoginKeys.emailField),
          isFalse,
          reason: 'the sign-in screen is still on screen next to the board',
        );
      },
    );
  });
}
