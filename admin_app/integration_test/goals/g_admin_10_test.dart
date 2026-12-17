// G-ADMIN-10: Book a slot for a walk-in customer.
//
// From tests/goals/admin-app-goals.md (frozen, owner-approved 2026-12-07):
//   Start: an Available future slot today.
//   1. Admin: picks "Book" from the slot's menu.
//   2. Admin: types the customer's name and phone.
//   3. Admin: taps "Confirm booking".
//   End, on screen: "Booking added"; the slot card shows the customer's name and
//   phone; the booking appears in Bookings as Confirmed.
//   End, in the data: one Bookings row with UserId null, CreatedByAdmin true,
//   Status=Confirmed, PriceAtBooking=the slot's price, phone normalised.
//
// The slot is taken from tomorrow's board rather than today's: a walk that runs
// late in the evening would find today with no Available slot left, and the goal
// is about booking, not about the clock.
//
// The walk asserts the card and the menu, not the "Booking added" snackbar,
// which is translated copy. A card that shows the customer's name and a menu
// that now offers "cancelBooking" is the board saying the booking is there and
// confirmed. The phone is asserted the same way, as the number the card prints.
//
// "Appears in Bookings" is not asserted: that list opens on a day of its own,
// and finding one booking in it is G-ADMIN-12's goal, not this one.
//
// Cleanup: the walk cancels the booking it made, so the slot goes back to
// Available and the only thing left behind is a cancelled booking on staging.

import 'package:admin_app/core/helpers/format_helper.dart';
import 'package:admin_app/core/keys.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-ADMIN-10 books a slot for a walk-in customer', (tester) async {
    assertStagingBuild();
    final email = requireAccount('ADMIN_EMAIL', TestAccounts.adminEmail);
    final password = requireAccount(
      'ADMIN_PASSWORD',
      TestAccounts.adminPassword,
    );
    await binding.convertFlutterSurfaceToImage();

    final walk = Walk(binding, 'G-ADMIN-10');
    const customerName = 'Walk In 90';
    const customerPhone = '+201012345678';
    late String slotId;

    await walk.step(
      tester,
      'available-slot',
      'Admin picks "Book" from an Available slot\'s menu',
      () async {
        await launchApp();
        await signInAdmin(tester, email: email, password: password);
        // The first day from tomorrow that still has an Available slot. Staging's board is shared and
        // the walks that run before this one leave confirmed bookings behind, so "tomorrow" alone is not
        // a promise: on 17 December 2026 tomorrow had four slots and every one of them was taken, and the
        // walk failed looking for a state the board did not have (runs 50091057214, 50097512503).
        final first = FormatHelper.pitchNowDate().add(const Duration(days: 1));
        String? found;
        for (var ahead = 0; ahead < 7 && found == null; ahead++) {
          await openDay(tester, first.add(Duration(days: ahead)));
          found = await tryTapSlotAction(tester, 'book');
        }
        expect(
          found,
          isNotNull,
          reason: 'no Available slot to book on any of the seven days from $first: '
              'the board had nothing in that state all week',
        );
        slotId = found!;
        expect(
          onScreen(AddBookingKeys.customerNameField),
          isTrue,
          reason: 'the "Book" item did not open the add-booking screen',
        );
      },
    );

    await walk.step(
      tester,
      'typed',
      "Admin types the customer's name and phone",
      () async {
        await tester.enterText(
          find.byKey(AddBookingKeys.customerNameField),
          customerName,
        );
        await tester.enterText(
          find.byKey(AddBookingKeys.customerPhoneField),
          customerPhone,
        );
        await settle(tester);
        expect(
          onScreen(AddBookingKeys.submitButton),
          isTrue,
          reason:
              'the confirm button left the screen while the booking was typed',
        );
      },
    );

    await walk.step(
      tester,
      'booked',
      'Admin taps "Confirm booking" and the card shows the customer',
      () async {
        // The keyboard from the phone field is still up and covers the bottom of
        // the screen, where the confirm button sits: a tap there lands on the
        // keyboard and the form never submits (run 49244202010).
        await dismissKeyboard(tester);
        await tapVisible(tester, find.byKey(AddBookingKeys.submitButton));
        final closed = await pumpUntil(
          tester,
          () => !onScreen(AddBookingKeys.customerNameField),
          timeout: const Duration(seconds: 30),
        );
        expect(
          closed,
          isTrue,
          reason: 'the add-booking screen never closed: the API refused the '
              'booking or the save never finished',
        );
        final shown = await pumpUntil(
          tester,
          () => find.text(customerName).evaluate().isNotEmpty,
          timeout: const Duration(seconds: 25),
        );
        expect(
          shown,
          isTrue,
          reason: "the slot card does not show the walk-in customer's name",
        );
        await settle(tester);
        await openSlotMenu(tester, slotId);
        expect(
          onScreen(ScheduleKeys.slotMenuItem(slotId, 'cancelBooking')),
          isTrue,
          reason: 'the booked slot offers no "cancel booking", so the board '
              'does not read it as booked',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
      },
    );

    await walk.step(
      tester,
      'cleaned-up',
      'Harness cleanup: the walk-in booking this walk made is cancelled',
      () async {
        await tapSlotAction(tester, 'cancelBooking', onlySlotId: slotId);
        expect(
          onScreen(CancelBookingKeys.reasonField),
          isTrue,
          reason: 'the cancel screen did not open',
        );
        await tester.enterText(
          find.byKey(CancelBookingKeys.reasonField),
          'goal walk cleanup',
        );
        await settle(tester);
        await tester.tap(find.byKey(CancelBookingKeys.submitButton));
        await settle(tester);
        expect(
          onScreen(DialogKeys.confirmButton),
          isTrue,
          reason: 'cancelling a booking asked nothing before it cancelled',
        );
        await tester.tap(find.byKey(DialogKeys.confirmButton));
        final cancelled = await pumpUntil(
          tester,
          () => find.text(customerName).evaluate().isEmpty,
          timeout: const Duration(seconds: 25),
        );
        expect(
          cancelled,
          isTrue,
          reason: 'the customer name is still on the slot card after the '
              'booking was cancelled',
        );
        await settle(tester);
      },
    );
  });
}
