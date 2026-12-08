// G-ADMIN-05: Add a slot by hand.
//
// From tests/goals/admin-app-goals.md (frozen, owner-approved 2026-12-07):
//   Start: signed in; a time on the board that has no slot.
//   1. Admin: taps the add-slot button.
//   2. Admin: picks a start and an end time, types a price.
//   3. Admin: taps Save.
//   End, on screen: back on the board, the new slot card with that time and price.
//   End, in the data: one `Slots` row, BusinessDate derived from the start time,
//   no overlap with any other slot.
//
// The start state is a day with no slots at all: inside the generated window
// every start time already has one, so the walk takes a day past the window
// (`openEmptyDay`). That also makes the BusinessDate half of the goal true by
// construction: a 09:00 start is inside the day it was added to, not after
// midnight.
//
// Cleanup: the walk deletes the slot it added, so a second run finds the same
// empty day. A slot with no booking at all is the only kind that can be deleted,
// which is exactly what this walk creates.

import 'package:admin_app/core/keys.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-ADMIN-05 adds a slot by hand', (tester) async {
    assertStagingBuild();
    final email = requireAccount('ADMIN_EMAIL', TestAccounts.adminEmail);
    final password = requireAccount(
      'ADMIN_PASSWORD',
      TestAccounts.adminPassword,
    );
    await binding.convertFlutterSurfaceToImage();

    final walk = Walk(binding, 'G-ADMIN-05');
    late String slotId;

    await walk.step(
      tester,
      'empty-day',
      'Admin is on a board that has no slot at the time he will add',
      () async {
        await launchApp();
        await signInAdmin(tester, email: email, password: password);
        await openEmptyDay(tester);
        expect(
          builtSlotIds(tester),
          isEmpty,
          reason: 'the day picked for the new slot already had slot cards',
        );
      },
    );

    await walk.step(
      tester,
      'editor-opened',
      'Admin taps the add-slot button',
      () async {
        await tester.tap(find.byKey(ScheduleKeys.addSlotFab));
        await settle(tester);
        expect(
          onScreen(SlotEditorKeys.startTimeTile),
          isTrue,
          reason: 'the add-slot button did not open the slot editor',
        );
        expect(
          onScreen(SlotEditorKeys.priceField),
          isTrue,
          reason: 'the slot editor has no price field',
        );
      },
    );

    await walk.step(
      tester,
      'typed',
      'Admin picks a start and an end time and types a price',
      () async {
        await pickTime(tester, SlotEditorKeys.startTimeTile, 9, 0);
        await pickTime(tester, SlotEditorKeys.endTimeTile, 10, 30);
        await tester.enterText(find.byKey(SlotEditorKeys.priceField), '175');
        await settle(tester);
        expect(
          onScreen(SlotEditorKeys.saveButton),
          isTrue,
          reason: 'the Save button left the editor while the slot was typed',
        );
      },
    );

    await walk.step(
      tester,
      'saved',
      'Admin taps Save and the board shows the new slot card',
      () async {
        final before = builtSlotIds(tester).toSet();
        await tester.tap(find.byKey(SlotEditorKeys.saveButton));
        final closed = await pumpUntil(
          tester,
          () =>
              onScreen(ScheduleKeys.generateButton) &&
              !onScreen(SlotEditorKeys.startTimeTile),
          timeout: const Duration(seconds: 30),
        );
        expect(
          closed,
          isTrue,
          reason: 'the slot editor never closed after Save: the API refused the '
              'slot (an overlap is the likely reason) or the save never finished',
        );
        final appeared = await pumpUntil(
          tester,
          () => builtSlotIds(tester).any((id) => !before.contains(id)),
          timeout: const Duration(seconds: 25),
        );
        expect(
          appeared,
          isTrue,
          reason: 'the board never showed the slot that was just added',
        );
        await settle(tester);
        slotId = builtSlotIds(tester).firstWhere((id) => !before.contains(id));
        expect(
          find.textContaining('175'),
          findsWidgets,
          reason: 'the new slot card does not show the price that was typed',
        );
      },
    );

    await walk.step(
      tester,
      'cleaned-up',
      'Harness cleanup: the slot this walk added is deleted again',
      () async {
        await deleteSlot(tester, slotId);
      },
    );
  });
}
