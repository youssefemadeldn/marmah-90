import 'package:dartz/dartz.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:player_app/core/network/failure.dart';
import 'package:player_app/core/widgets/loading_button.dart';
import 'package:player_app/features/slots/domain/entities/held_booking.dart';
import 'package:player_app/features/slots/domain/entities/slot.dart';
import 'package:player_app/features/slots/domain/entities/pitch_calendar.dart';
import 'package:player_app/features/slots/domain/repositories/slots_repository.dart';
import 'package:player_app/features/slots/presentation/cubit/hold_cubit/hold_cubit.dart';
import 'package:player_app/features/slots/presentation/cubit/hold_cubit/hold_state.dart';
import 'package:player_app/features/slots/presentation/pages/home_screen/slot_details_sheet.dart';

class _Repo implements SlotsRepository {
  Either<Failure, HeldBooking> result;
  _Repo(this.result);
  @override
  Future<Either<Failure, HeldBooking>> hold(String slotId) async => result;
  @override
  Future<Either<Failure, PitchCalendar>> getCalendar() => throw UnimplementedError();
  @override
  Future<Either<Failure, List<DayAvailability>>> getDays(DateTime from, DateTime to, {String? clubId}) =>
      throw UnimplementedError();
  @override
  Future<Either<Failure, List<Slot>>> getSlots(DateTime date, {String? clubId}) => throw UnimplementedError();
}

final _slot = Slot(id: 's1', startsAt: DateTime.utc(2026, 12, 1, 13), endsAt: DateTime.utc(2026, 12, 1, 14, 30), price: 300, status: SlotStatus.available);
final _held = HeldBooking(id: 'b1', holdExpiresAt: DateTime.utc(2026, 12, 1, 12), startsAt: _slot.startsAt, endsAt: _slot.endsAt, price: 300);

/// Same shape as the real app: the home screen lives in a shell branch, the sheet opens on that
/// branch navigator, and the hold page is a root route pushed after the hold succeeds.
Future<void> _pump(WidgetTester tester, HoldCubit hold) async {
  final router = GoRouter(
    navigatorKey: GlobalKey<NavigatorState>(),
    initialLocation: '/home',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (c, s, shell) => Scaffold(body: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/home',
              builder: (c, _) => BlocProvider.value(
                value: hold,
                child: BlocListener<HoldCubit, HoldState>(
                  listener: (context, state) {
                    if (state is HoldSuccess) context.push('/hold');
                  },
                  child: Builder(
                    builder: (context) => Column(children: [
                      const Text('HOME'),
                      TextButton(
                        onPressed: () => showModalBottomSheet<void>(
                          context: context,
                          builder: (_) => BlocProvider.value(value: hold, child: SlotDetailsSheet(slot: _slot, date: DateTime.utc(2026, 12, 1))),
                        ),
                        child: const Text('open'),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ],
      ),
      GoRoute(path: '/hold', builder: (c, _) => const Scaffold(body: Text('HOLD PAGE'))),
    ],
  );
  await tester.pumpWidget(ScreenUtilInit(designSize: const Size(390, 844), builder: (_, _) => MaterialApp.router(routerConfig: router)));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    tzdata.initializeTimeZones();
    await initializeDateFormatting('en');
    await initializeDateFormatting('ar');
  });

  testWidgets('successful hold closes only the sheet and opens the hold page', (tester) async {
    final hold = HoldCubit(_Repo(Right(_held)));
    await _pump(tester, hold);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(LoadingButton));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('HOLD PAGE'), findsOneWidget);
  });

  testWidgets('failed hold closes the sheet and leaves the home screen visible (no blank screen)', (tester) async {
    final hold = HoldCubit(_Repo(const Left(ServerFailure(409, 'taken', errorCode: 'SLOT_NOT_AVAILABLE'))));
    await _pump(tester, hold);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(LoadingButton));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('result arriving after the sheet was dismissed does not pop the home screen', (tester) async {
    final hold = HoldCubit(_Repo(const Left(ServerFailure(409, 'taken'))));
    await _pump(tester, hold);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10)); // dismiss the sheet by tapping the barrier
    await tester.pumpAndSettle();
    await hold.hold('s1');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('HOME'), findsOneWidget);
  });
}
