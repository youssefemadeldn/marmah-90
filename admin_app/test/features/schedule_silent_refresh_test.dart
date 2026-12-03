import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:admin_app/core/network/failure.dart';
import 'package:admin_app/features/schedule/domain/entities/schedule_slot.dart';
import 'package:admin_app/features/schedule/domain/entities/slot_batch_result.dart';
import 'package:admin_app/features/schedule/domain/repositories/schedule_repository.dart';
import 'package:admin_app/features/schedule/presentation/cubit/schedule_list_cubit/schedule_list_cubit.dart';
import 'package:admin_app/features/schedule/presentation/cubit/schedule_list_cubit/schedule_list_state.dart';

class FakeScheduleRepository implements ScheduleRepository {
  final List<Either<Failure, List<ScheduleSlot>>> results;
  int calls = 0;
  FakeScheduleRepository(this.results);

  @override
  Future<Either<Failure, List<ScheduleSlot>>> getSchedule(DateTime date) async => results[calls++];

  @override
  Future<Either<Failure, ScheduleSlot>> createSlot({required DateTime startsAt, required DateTime endsAt, required double price}) =>
      throw UnimplementedError();
  @override
  Future<Either<Failure, ScheduleSlot>> updateSlot(String id, {DateTime? startsAt, DateTime? endsAt, double? price, bool? isClosed}) =>
      throw UnimplementedError();
  @override
  Future<Either<Failure, Unit>> deleteSlot(String id) => throw UnimplementedError();
  @override
  Future<Either<Failure, SlotBatchResult>> generate(DateTime from, DateTime to) => throw UnimplementedError();
  @override
  Future<Either<Failure, SlotBatchResult>> setPrices({
    required DateTime from,
    required DateTime to,
    required double price,
    List<int>? weekdays,
    String? fromTime,
    String? toTime,
  }) =>
      throw UnimplementedError();
}

ScheduleSlot _slot({SlotStatus status = SlotStatus.available}) => ScheduleSlot(
      id: 's1',
      businessDate: DateTime.utc(2026, 12, 3),
      startsAt: DateTime.utc(2026, 12, 3, 13),
      endsAt: DateTime.utc(2026, 12, 3, 14, 30),
      price: 200,
      isClosed: false,
      status: status,
    );

void main() {
  setUpAll(tzdata.initializeTimeZones);

  test('silent refresh with unchanged data emits nothing', () async {
    final repo = FakeScheduleRepository([Right([_slot()]), Right([_slot()])]);
    final cubit = ScheduleListCubit(repo);
    await cubit.load(DateTime.utc(2026, 12, 3));
    final before = cubit.state;
    await cubit.silentRefresh();
    expect(identical(cubit.state, before), isTrue, reason: 'unchanged poll must not re-emit');
    cubit.close();
  });

  test('silent refresh with a changed slot emits the new list', () async {
    final repo = FakeScheduleRepository([Right([_slot()]), Right([_slot(status: SlotStatus.booked)])]);
    final cubit = ScheduleListCubit(repo);
    await cubit.load(DateTime.utc(2026, 12, 3));
    await cubit.silentRefresh();
    final state = cubit.state as ScheduleListLoaded;
    expect(state.slots.single.status, SlotStatus.booked);
    cubit.close();
  });

  test('silent refresh failure keeps the last good list quietly', () async {
    final repo = FakeScheduleRepository([Right([_slot()]), const Left(NetworkFailure())]);
    final cubit = ScheduleListCubit(repo);
    await cubit.load(DateTime.utc(2026, 12, 3));
    final before = cubit.state;
    await cubit.silentRefresh();
    expect(identical(cubit.state, before), isTrue);
    expect(cubit.state, isA<ScheduleListLoaded>());
    cubit.close();
  });

  test('resume is silent when a list is on screen', () async {
    final repo = FakeScheduleRepository([Right([_slot()]), Right([_slot()])]);
    final cubit = ScheduleListCubit(repo);
    await cubit.load(DateTime.utc(2026, 12, 3));
    final states = <ScheduleListState>[];
    final sub = cubit.stream.listen(states.add);
    await cubit.resumeRefresh();
    expect(states.whereType<ScheduleListLoading>(), isEmpty, reason: 'resume on a loaded screen must not show the spinner');
    await sub.cancel();
    cubit.close();
  });
}
