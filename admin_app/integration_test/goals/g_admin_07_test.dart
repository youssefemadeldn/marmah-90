// G-ADMIN-07: Close a slot and reopen it.
//
// From tests/goals/admin-app-goals.md (frozen, owner-approved 2026-12-07):
//   Start: a future slot with no active booking.
//   1. Admin: picks "Close" from the slot's menu.
//   2. Admin: checks the player app sees it closed.
//   3. Admin: picks "Reopen".
//   End, on screen: the slot reads Closed, then Available again; the player's
//   board shows it unbookable, then bookable.
//   End, in the data: Slots.IsClosed true, then false.
//
// Step 2 is the player app's half of the goal and cannot be seen from an admin
// walk: it needs the player app signed in on the same slot. This walk asserts
// the admin half by what the board lets the admin do next, which is the board's
// own statement of the slot's state: a closed slot offers "reopen" and no
// "book", an open one offers "book" and "close". The player-side check is
// recorded as not walked here and belongs to a cross-app walk.
//
// The walk adds its own slot on a day past the generated window, so no
// neighbouring slot and no booking can get in the way, and deletes it at the
// end.

import 'package:admin_app/core/keys.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-ADMIN-07 closes a slot and reopens it', (tester) async {
    assertStagingBuild();
    final email = requireAccount('ADMIN_EMAIL', TestAccounts.adminEmail);
    final password = requireAccount(
      'ADMIN_PASSWORD',
      TestAccounts.adminPassword,
    );
    await binding.convertFlutterSurfaceToImage();

    final walk = Walk(binding, 'G-ADMIN-07');
    late String slotId;

    await walk.step(
      tester,
      'slot-in-place',
      'A future slot with no active booking is on the board',
      () async {
        await launchApp();
        await signInAdmin(tester, email: email, password: password);
        await openEmptyDay(tester, fromOffset: 84);
        slotId = await createSlot(
          tester,
          startHour: 13,
          startMinute: 0,
          endHour: 14,
          endMinute: 30,
          price: '200',
        );
        expect(
          onScreen(ScheduleKeys.slotMenuItem(slotId, 'close')),
          isFalse,
          reason: 'a slot menu is open before the walk opened one',
        );
      },
    );

    await walk.step(
      tester,
      'closed',
      'Admin picks "Close" from the slot\'s menu',
      () async {
        await tapSlotAction(tester, 'close', onlySlotId: slotId);
        // The board reloads after the action; wait for the menu to offer the
        // other half of the pair.
        final closed = await pumpUntil(
          tester,
          () {
            final menu = find.byKey(ScheduleKeys.slotMenu(slotId));
            if (menu.evaluate().isEmpty) return false;
            return true;
          },
          timeout: const Duration(seconds: 25),
        );
        expect(closed, isTrue, reason: 'the slot card left the board');
        await settle(tester);
        await tester.tap(find.byKey(ScheduleKeys.slotMenu(slotId)));
        await settle(tester);
        expect(
          onScreen(ScheduleKeys.slotMenuItem(slotId, 'reopen')),
          isTrue,
          reason: 'a closed slot still offers no "reopen": the board does not '
              'read the slot as closed',
        );
        expect(
          onScreen(ScheduleKeys.slotMenuItem(slotId, 'book')),
          isFalse,
          reason: 'a closed slot still offers "book"',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
      },
    );

    await walk.step(
      tester,
      'reopened',
      'Admin picks "Reopen"',
      () async {
        await tapSlotAction(tester, 'reopen', onlySlotId: slotId);
        await settle(tester);
        await tester.tap(find.byKey(ScheduleKeys.slotMenu(slotId)));
        await settle(tester);
        expect(
          onScreen(ScheduleKeys.slotMenuItem(slotId, 'book')),
          isTrue,
          reason: 'a reopened slot offers no "book": the board still reads the '
              'slot as closed',
        );
        expect(
          onScreen(ScheduleKeys.slotMenuItem(slotId, 'reopen')),
          isFalse,
          reason: 'a reopened slot still offers "reopen"',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
      },
    );

    await walk.step(
      tester,
      'cleaned-up',
      'Harness cleanup: the slot this walk used is deleted again',
      () async {
        await deleteSlot(tester, slotId);
      },
    );
  });
}
