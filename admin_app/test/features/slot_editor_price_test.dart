import 'package:admin_app/core/keys.dart';
import 'package:admin_app/core/router/args/slot_editor_args.dart';
import 'package:admin_app/features/schedule/presentation/cubit/schedule_action_cubit/schedule_action_cubit.dart';
import 'package:admin_app/features/schedule/presentation/pages/slot_editor_screen/slot_editor_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_schedule_repository.dart';
import 'support/test_app.dart';
import 'support/test_di.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await setUpApp();
    registerSilentSnackBar();
  });

  Future<FakeScheduleRepository> pumpEditor(WidgetTester tester, double? price) async {
    final repository = FakeScheduleRepository();
    await tester.pumpWidget(testApp(BlocProvider(
      create: (_) => ScheduleActionCubit(repository),
      child: SlotEditorScreen(args: SlotEditorArgs(
        date: DateTime(2026, 12, 5),
        slotId: 'slot-1',
        startsAt: DateTime.utc(2026, 12, 5, 13),
        endsAt: DateTime.utc(2026, 12, 5, 14, 30),
        price: price,
      )),
    )));
    await settleTranslations(tester);
    return repository;
  }

  testWidgets('the slot editor loads 200.50 and saves back 200.50', (tester) async {
    final repository = await pumpEditor(tester, 200.50);
    expect(tester.widget<TextField>(find.byKey(SlotEditorKeys.priceField)).controller!.text, '200.50');
    await tester.ensureVisible(find.byKey(SlotEditorKeys.saveButton));
    await tester.tap(find.byKey(SlotEditorKeys.saveButton));
    await tester.pumpAndSettle();
    expect(repository.savedPrice, 200.50);
    expect(repository.savedSlotId, 'slot-1');
  });
}
