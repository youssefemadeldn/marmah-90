// G-ADMIN-06: Edit a slot's time and price.
//
// From tests/goals/admin-app-goals.md (frozen, owner-approved 2026-12-07):
//   Start: a future slot with no active booking.
//   1. Admin: opens the slot's action menu and picks "Edit slot".
//   2. Admin: changes the price and the end time.
//   3. Admin: taps Save.
//   End, on screen: the board shows the new time and price.
//   End, in the data: StartsAt, EndsAt, Price changed; BusinessDate recomputed;
//   no booking touched.
//
// The walk adds its own slot first (on a day past the generated window) so the
// start state is a slot it knows the numbers of, and so shortening the end time
// cannot run into a neighbouring slot. Both the price and the end time are
// changed through the app: the price in the editor's field, the end time through
// the time picker.
//
// Cleanup: the slot is deleted at the end, so the day stays empty for the next
// run.

import 'package:admin_app/core/keys.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-ADMIN-06 edits a slot time and price', (tester) async {
    assertStagingBuild();
    final email = requireAccount('ADMIN_EMAIL', TestAccounts.adminEmail);
    final password = requireAccount(
      'ADMIN_PASSWORD',
      TestAccounts.adminPassword,
    );
    await binding.convertFlutterSurfaceToImage();

    final walk = Walk(binding, 'G-ADMIN-06');
    late String slotId;

    await walk.step(
      tester,
      'slot-in-place',
      'A future slot with no active booking is on the board',
      () async {
        await launchApp();
        await signInAdmin(tester, email: email, password: password);
        await openEmptyDay(tester, fromOffset: 82);
        slotId = await createSlot(
          tester,
          startHour: 11,
          startMinute: 0,
          endHour: 12,
          endMinute: 30,
          price: '200',
        );
      },
    );

    await walk.step(
      tester,
      'edit-opened',
      'Admin opens the slot\'s action menu and picks "Edit slot"',
      () async {
        await tapSlotAction(tester, 'edit', onlySlotId: slotId);
        await settle(tester);
        expect(
          onScreen(SlotEditorKeys.priceField),
          isTrue,
          reason: 'the "Edit slot" item did not open the slot editor',
        );
        expect(
          onScreen(SlotEditorKeys.deleteButton),
          isTrue,
          reason: 'the editor opened without its edit-only controls',
        );
      },
    );

    await walk.step(
      tester,
      'changed',
      'Admin changes the price and the end time',
      () async {
        await tester.enterText(find.byKey(SlotEditorKeys.priceField), '250');
        await pickTime(tester, SlotEditorKeys.endTimeTile, 12, 45);
        await settle(tester);
        expect(
          onScreen(SlotEditorKeys.saveButton),
          isTrue,
          reason: 'the Save button left the editor while the slot was edited',
        );
      },
    );

    await walk.step(
      tester,
      'saved',
      'Admin taps Save and the board shows the new price',
      () async {
        await tester.tap(find.byKey(SlotEditorKeys.saveButton));
        final closed = await pumpUntil(
          tester,
          () =>
              onScreen(ScheduleKeys.generateButton) &&
              !onScreen(SlotEditorKeys.priceField),
          timeout: const Duration(seconds: 30),
        );
        expect(
          closed,
          isTrue,
          reason: 'the editor never closed after Save: the API refused the '
              'change or the save never finished',
        );
        final updated = await pumpUntil(
          tester,
          () => find.textContaining('250').evaluate().isNotEmpty,
          timeout: const Duration(seconds: 25),
        );
        expect(
          updated,
          isTrue,
          reason: 'the slot card does not show the price the admin saved',
        );
        expect(
          find.textContaining('200'),
          findsNothing,
          reason: 'the board still shows the old price next to the new one',
        );
      },
    );

    await walk.step(
      tester,
      'cleaned-up',
      'Harness cleanup: the slot this walk edited is deleted again',
      () async {
        await deleteSlot(tester, slotId);
      },
    );
  });
}
