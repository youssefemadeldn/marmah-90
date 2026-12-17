// G-MEDIA-10: reporting a photo hides it for the reporter and only for them.
//
// From docs/phases/PHASE-E-GOALS.md (accepted 2026-12-16):
//   "Start: a board card showing another player's photo. Steps: report the photo.
//    Pass: the photo is hidden for the reporter immediately and the report is recorded for review."
//
// The half that makes this a goal and not a takedown is the last one: the account that uploaded the
// picture still sees it. So the walk needs three sessions on one board in one run - the owner, the
// reporter, and the owner again - which is why it borrows G-MEDIA-04's shape and goes one step further.
//
// It is a seam build walk for the photo (WALK_PICKER_ASSET), the same way G-MEDIA-04 is.
//
// The walk asserts the drawn screen, not the table: the row and the review list are the API tests
// (MediaReportTests, MediaReportBoardTests). What it proves is that a person can report the picture they
// were shown, that their own board then draws no picture, and that nobody else's changed.
//
// Cleanup: the booking is left on the board and the report stays recorded, which is what a real report
// leaves behind. Both are deleted by the admin job's slot cleanup on the next run.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:player_app/core/keys.dart';

import 'lib.dart';

const bool _seamBuilt = bool.hasEnvironment('WALK_PICKER_ASSET');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-MEDIA-10 a reported photo goes for the reporter and stays for everyone else',
      (tester) async {
    assertStagingBuild();
    await prepareScreenshots(binding);

    final walk = Walk(binding, 'G-MEDIA-10');
    late String slotId;
    DateTime? heldDay;
    late WalkAccount owner;

    await walk.step(tester, 'owner-account', 'The first player is signed in', () async {
      await launchApp();
      await enterFirstClub(tester);
      owner = await registerWalkAccount(tester, 'G-MEDIA-10a');
    });

    if (!_seamBuilt) {
      await walk.step(tester, 'no-seam', 'This build has no picker seam, so the photo is not walked', () async {
        expect(_seamBuilt, isFalse);
      });
      return;
    }

    await walk.step(tester, 'owner-photo', 'The first player sets a photo', () async {
      await openProfile(tester);
      final block = find.ancestor(
        of: find.byKey(ProfileKeys.avatarButton),
        matching: find.byType(Stack),
      );
      await tester.tap(find.byKey(ProfileKeys.avatarButton));
      final drawn = await pumpUntil(
        tester,
        () => find.descendant(of: block, matching: find.byType(Image)).evaluate().isNotEmpty,
        timeout: const Duration(seconds: 120),
      );
      expect(drawn, isTrue, reason: 'the first account never drew its own photo');
    });

    await walk.step(tester, 'owner-booking', 'The first player holds a slot and confirms it', () async {
      await tester.tap(find.byKey(ShellKeys.homeTab));
      await tester.pump(const Duration(milliseconds: 600));
      await enterFirstClub(tester);
      slotId = await holdSlot(tester, await availableSlotCard(tester, onDay: (day) => heldDay = day));
      await confirmHold(tester);
    });

    await walk.step(tester, 'sign-out-owner', 'The first player signs out', () async {
      for (var attempt = 0; attempt < 3 && !onScreen(ShellKeys.navBar); attempt++) {
        await enterFirstClub(tester);
        await pumpUntil(tester, () => onScreen(ShellKeys.navBar), timeout: const Duration(seconds: 15));
      }
      expect(onScreen(ShellKeys.navBar), isTrue,
          reason: 'the shell never came back after confirming the booking, so there was no Profile tab to open');
      await signOutPlayer(tester);
    });

    await walk.step(tester, 'reporter-account', 'A second player signs in', () async {
      await registerWalkAccount(tester, 'G-MEDIA-10b');
    });

    await walk.step(tester, 'photo-drawn', "The card draws the first player's photo", () async {
      await enterFirstClub(tester);
      if (heldDay != null) {
        final sameDay = await selectDay(tester, heldDay!);
        expect(sameDay, isTrue,
            reason: 'the board could not be put on ${isoDate(heldDay!)}, the day the held slot belongs to');
      }
      await scrollBoardToSlot(tester, slotId);
      final card = find.byKey(HomeKeys.slotCard(slotId));
      expect(card, findsOneWidget, reason: 'the board does not show the slot the first player booked');
      final photo = await pumpUntil(
        tester,
        () => find.descendant(of: card, matching: find.byKey(BoardKeys.playerAvatar)).evaluate().isNotEmpty,
        timeout: const Duration(seconds: 60),
      );
      expect(photo, isTrue, reason: 'there is no photo on the card to report');
    });

    await walk.step(tester, 'report', 'The second player long-presses the photo and reports it', () async {
      final card = find.byKey(HomeKeys.slotCard(slotId));
      final target = find.descendant(of: card, matching: find.byKey(BoardKeys.playerAvatarReport));
      expect(target, findsOneWidget, reason: 'the photo on the card is not a long-press target');
      await tester.longPress(target);
      final sheet = await pumpUntil(tester, () => onScreen(ReportKeys.sheet));
      expect(sheet, isTrue, reason: 'a long-press on the photo did not open the report sheet');
      await tester.tap(find.byKey(ReportKeys.reason('NotThem')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(ReportKeys.submit));
      final closed = await pumpUntil(tester, () => !onScreen(ReportKeys.sheet),
          timeout: const Duration(seconds: 30));
      expect(closed, isTrue, reason: 'the sheet stayed open, so the report was not accepted');
    });

    await walk.step(tester, 'photo-gone', 'The same card draws no photo afterwards', () async {
      final card = find.byKey(HomeKeys.slotCard(slotId));
      final gone = await pumpUntil(
        tester,
        () => find.descendant(of: card, matching: find.byKey(BoardKeys.playerAvatar)).evaluate().isEmpty,
        timeout: const Duration(seconds: 30),
      );
      expect(gone, isTrue, reason: 'the reported photo is still drawn for the reporter');
      // The card is otherwise the card it was: the person is still on it, only the picture went.
      expect(card, findsOneWidget, reason: 'the whole card disappeared, not just the picture');
    });

    await walk.step(tester, 'sign-out-reporter', 'The second player signs out', () async {
      await signOutPlayer(tester);
    });

    await walk.step(tester, 'owner-still-there', "The first player still sees their own photo", () async {
      await signInPlayer(tester, email: owner.email, password: owner.password);
      await enterFirstClub(tester);
      if (heldDay != null) {
        final sameDay = await selectDay(tester, heldDay!);
        expect(sameDay, isTrue,
            reason: 'the board could not be put on ${isoDate(heldDay!)} for the owner');
      }
      await scrollBoardToSlot(tester, slotId);
      final card = find.byKey(HomeKeys.slotCard(slotId));
      final photo = await pumpUntil(
        tester,
        () => find.descendant(of: card, matching: find.byKey(BoardKeys.playerAvatar)).evaluate().isNotEmpty,
        timeout: const Duration(seconds: 60),
      );
      expect(photo, isTrue,
          reason: 'the report took the photo down for everyone, which is a takedown and not this goal');
    });
  });
}
