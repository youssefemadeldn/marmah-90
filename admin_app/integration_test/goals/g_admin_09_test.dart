// G-ADMIN-09: Change one slot's price from the board.
//
// From tests/goals/admin-app-goals.md (frozen, owner-approved 2026-12-07):
//   Start: a future slot at 200.
//   1. Admin: opens the slot's menu and picks "Edit price".
//   2. Admin: types a new price and taps Save.
//   End, on screen: the sheet closes; the slot card shows the new price; the
//   player's board shows the same new price.
//   End, in the data: Slots.Price changed for that slot only.
//
// The walk adds its own slot at 200 on a day past the generated window, so the
// start state is exact and no other slot is anywhere near it. The player-side
// half ("the player's board shows the same new price") is a cross-app check and
// is not walked here.
//
// The goals file records a gap on this screen: the price sheet starts from the
// stored price rounded to a whole number, so a decimal price cannot be seen or
// kept. This walk uses whole numbers and does not paper over that gap.

import 'package:admin_app/core/keys.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'lib.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('G-ADMIN-09 changes one slot price from the board', (
    tester,
  ) async {
    assertStagingBuild();
    final email = requireAccount('ADMIN_EMAIL', TestAccounts.adminEmail);
    final password = requireAccount(
      'ADMIN_PASSWORD',
      TestAccounts.adminPassword,
    );
    await binding.convertFlutterSurfaceToImage();

    final walk = Walk(binding, 'G-ADMIN-09');
    late String slotId;

    await walk.step(
      tester,
      'slot-at-200',
      'A future slot at 200 is on the board',
      () async {
        await launchApp();
        await signInAdmin(tester, email: email, password: password);
        await openEmptyDay(tester, fromOffset: 86);
        slotId = await createSlot(
          tester,
          startHour: 18,
          startMinute: 0,
          endHour: 19,
          endMinute: 30,
          price: '200',
        );
        expect(
          find.textContaining('200'),
          findsWidgets,
          reason: 'the new slot card does not show the 200 it was created at',
        );
      },
    );

    await walk.step(
      tester,
      'sheet-opened',
      'Admin opens the slot\'s menu and picks "Edit price"',
      () async {
        await tapSlotAction(tester, 'editPrice', onlySlotId: slotId);
        await settle(tester);
        expect(
          onScreen(PriceSheetKeys.priceField),
          isTrue,
          reason: 'the "Edit price" item did not open the price sheet',
        );
      },
    );

    await walk.step(
      tester,
      'typed',
      'Admin types a new price',
      () async {
        await tester.enterText(find.byKey(PriceSheetKeys.priceField), '275');
        await settle(tester);
        expect(
          onScreen(PriceSheetKeys.saveButton),
          isTrue,
          reason: 'the sheet has no Save button',
        );
      },
    );

    await walk.step(
      tester,
      'saved',
      'Admin taps Save and the slot card shows the new price',
      () async {
        await tester.tap(find.byKey(PriceSheetKeys.saveButton));
        final closed = await pumpUntil(
          tester,
          () => !onScreen(PriceSheetKeys.priceField),
          timeout: const Duration(seconds: 25),
        );
        expect(closed, isTrue, reason: 'the price sheet stayed open');
        final updated = await pumpUntil(
          tester,
          () => find.textContaining('275').evaluate().isNotEmpty,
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
          reason: 'the board still shows the old price',
        );
      },
    );

    await walk.step(
      tester,
      'cleaned-up',
      'Harness cleanup: the slot this walk repriced is deleted again',
      () async {
        await deleteSlot(tester, slotId);
      },
    );
  });
}
