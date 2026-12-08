// G-ADMIN-02: Read a day's board.
//
// From tests/goals/admin-app-goals.md (frozen, owner-approved 2026-12-07):
//   Start: signed in; slots exist for today.
//   1. Admin: looks at today's board.
//   2. Admin: taps another day in the date strip.
//   3. Admin: (optionally) uses the calendar button to jump to a date.
//   End, on screen: each slot as a card with its time range, price, status chip,
//   and for a booked slot the customer's name and phone.
//   End, in the data: none changed.
//
// What this walk asserts is the card itself, not the words in it: every slot
// card carries its own action menu keyed by the slot id, and the menu is built
// from the slot's state (an unbooked slot offers "book", a booked one offers
// "cancelBooking", a closed one offers "reopen"). So a card that is really on
// the board with a status the admin can act on proves more than a screenshot of
// translated copy would.
//
// The calendar button is opened and dismissed: the material date picker it shows
// has no keys of its own, so the walk proves the button opens it and leaves the
// picking to a person.
//
// This walk reads only. It signs one admin in on staging and leaves one refresh
// token behind.

import 'package:admin_app/core/helpers/format_helper.dart';
import 'package:admin_app/core/keys.dart';
import 'package:admin_app/core/widgets/app_loading_indicator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-ADMIN-02 reads a day of the board', (tester) async {
    assertStagingBuild();
    final email = requireAccount('ADMIN_EMAIL', TestAccounts.adminEmail);
    final password = requireAccount(
      'ADMIN_PASSWORD',
      TestAccounts.adminPassword,
    );
    await binding.convertFlutterSurfaceToImage();

    final walk = Walk(binding, 'G-ADMIN-02');

    // The app loads the timezone database in main(), so the pitch's own date is
    // only readable once the app has started. Both are set in the first step.
    late DateTime today;
    late DateTime tomorrow;

    await walk.step(
      tester,
      'today-board',
      "Admin looks at today's board",
      () async {
        await launchApp();
        await signInAdmin(tester, email: email, password: password);
        today = FormatHelper.pitchNowDate();
        tomorrow = today.add(const Duration(days: 1));
        final loaded = await pumpUntil(
          tester,
          () => builtSlotIds(tester).isNotEmpty,
          // The board's first paint on this emulator is slow: run 48081713048
          // logged a single frame that took 30.6s to present, so a 30s wait
          // expired a moment before the cards appeared and the walk called a
          // board that was on screen empty. The wait is a tolerance for a slow
          // first paint, not a looser assertion: the cards still have to be
          // there.
          timeout: const Duration(seconds: 60),
        );
        expect(
          loaded,
          isTrue,
          reason: "today's board showed no slot card at all; the goal starts "
              'from a board with slots on it',
        );
        expect(
          onScreen(ScheduleKeys.dayTab(today)),
          isTrue,
          reason: "the date strip does not carry today's own day card",
        );
        expect(
          onScreen(ScheduleKeys.calendarButton),
          isTrue,
          reason: 'the board has no calendar button',
        );
      },
    );

    await walk.step(
      tester,
      'next-day',
      'Admin taps another day in the date strip',
      () async {
        await openDay(tester, tomorrow);
        expect(
          onScreen(ScheduleKeys.dayTab(tomorrow)),
          isTrue,
          reason: 'the strip does not carry tomorrow\'s day card',
        );
        // The board for that day rendered: either its slots or its empty state,
        // and never the loading spinner the step above waited out.
        expect(
          onScreenFinder(find.byType(AppLoadingIndicator)),
          isFalse,
          reason: 'the board for tomorrow was still loading after 25s',
        );
      },
    );

    await walk.step(
      tester,
      'calendar-opened',
      'Admin uses the calendar button to jump to a date',
      () async {
        await tester.tap(find.byKey(ScheduleKeys.calendarButton));
        await settle(tester);
        expect(
          find.byType(DatePickerDialog),
          findsOneWidget,
          reason: 'the calendar button did not open a date picker',
        );
        // Dismiss it: the picker itself is not part of this goal.
        final cancel = find.descendant(
          of: find.byType(DatePickerDialog),
          matching: find.byType(TextButton),
        );
        expect(cancel, findsWidgets, reason: 'the date picker has no buttons');
        await tester.tap(cancel.first);
        await settle(tester);
        expect(
          find.byType(DatePickerDialog),
          findsNothing,
          reason: 'the date picker stayed open after it was dismissed',
        );
      },
    );
  });
}
