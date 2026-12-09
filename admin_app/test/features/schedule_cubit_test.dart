import 'dart:async';

import 'package:admin_app/core/network/failure.dart';
import 'package:admin_app/features/schedule/domain/entities/schedule_slot.dart';
import 'package:admin_app/features/schedule/domain/entities/slot_batch_result.dart';
import 'package:admin_app/features/schedule/domain/repositories/schedule_repository.dart';
import 'package:admin_app/features/schedule/presentation/cubit/schedule_action_cubit/schedule_action_cubit.dart';
import 'package:admin_app/features/schedule/presentation/cubit/schedule_action_cubit/schedule_action_state.dart';
import 'package:admin_app/features/schedule/presentation/cubit/schedule_list_cubit/schedule_list_cubit.dart';
import 'package:admin_app/features/schedule/presentation/cubit/schedule_list_cubit/schedule_list_state.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;

class _FakeRepo implements ScheduleRepository {
  bool fail = false;
  final calls = <String>[];

  Either<Failure, T> _r<T>(T value) => fail ? const Left(ServerFailure(409, 'Slot has active booking', errorCode: 'SLOT_HAS_ACTIVE_BOOKING')) : Right(value);

  static final slot = ScheduleSlot(
    id: '1',
    businessDate: DateTime(2026, 12, 5),
    startsAt: DateTime.utc(2026, 12, 5, 13),
    endsAt: DateTime.utc(2026, 12, 5, 14, 30),
    price: 200,
    isClosed: false,
    status: SlotStatus.available,
  );

  @override
  Future<Either<Failure, List<ScheduleSlot>>> getSchedule(DateTime date) async => _r([slot]);

  @override
  Future<Either<Failure, Unit>> deleteSlot(String id) async {
    calls.add('delete:$id');
    return _r(unit);
  }

  @override
  Future<Either<Failure, ScheduleSlot>> updateSlot(String id, {DateTime? startsAt, DateTime? endsAt, double? price, bool? isClosed}) async {
    calls.add('update:$id:closed=$isClosed:price=$price');
    return _r(slot);
  }

  @override
  Future<Either<Failure, ScheduleSlot>> createSlot({required DateTime startsAt, required DateTime endsAt, required double price}) async => _r(slot);

  @override
  Future<Either<Failure, SlotBatchResult>> generate(DateTime from, DateTime to) async => _r(const SlotBatchResult(changed: 10, skipped: 2));

  @override
  Future<Either<Failure, SlotBatchResult>> setPrices({
    required DateTime from,
    required DateTime to,
    required double price,
    List<int>? weekdays,
    String? fromTime,
    String? toTime,
  }) async =>
      _r(const SlotBatchResult(changed: 4));
}

class _SlowRepo extends _FakeRepo {
  final gate = Completer<void>();

  @override
  Future<Either<Failure, List<ScheduleSlot>>> getSchedule(DateTime date) async {
    await gate.future;
    return super.getSchedule(date);
  }
}

void main() {
  setUpAll(tzdata.initializeTimeZones);

  test('list cubit loads the day and emits slots', () async {
    final cubit = ScheduleListCubit(_FakeRepo());
    await cubit.load(DateTime(2026, 12, 5));
    expect(cubit.state, isA<ScheduleListLoaded>());
    expect((cubit.state as ScheduleListLoaded).slots.single.price, 200);
  });

  test('list cubit emits error with errorCode on failure', () async {
    final repo = _FakeRepo()..fail = true;
    final cubit = ScheduleListCubit(repo);
    await cubit.load(DateTime(2026, 12, 5));
    expect((cubit.state as ScheduleListError).errorCode, 'SLOT_HAS_ACTIVE_BOOKING');
  });

  test('list cubit drops a load that lands after it is closed', () async {
    final repo = _SlowRepo();
    final cubit = ScheduleListCubit(repo);
    final pending = cubit.load(DateTime(2026, 12, 5));
    await cubit.close();
    repo.gate.complete();
    await pending;
    expect(cubit.state, isA<ScheduleListLoading>());
  });

  test('action cubit closes a slot', () async {
    final repo = _FakeRepo();
    final cubit = ScheduleActionCubit(repo);
    await cubit.setClosed('1', true);
    expect(repo.calls, ['update:1:closed=true:price=null']);
    expect(cubit.state, isA<ScheduleActionSuccess>());
  });

  test('action cubit surfaces delete failure', () async {
    final repo = _FakeRepo()..fail = true;
    final cubit = ScheduleActionCubit(repo);
    await cubit.delete('1');
    expect((cubit.state as ScheduleActionError).errorCode, 'SLOT_HAS_ACTIVE_BOOKING');
  });

  test('generate returns the counts', () async {
    final cubit = ScheduleActionCubit(_FakeRepo());
    await cubit.generate(DateTime(2026, 12, 5), DateTime(2026, 12, 11));
    expect((cubit.state as ScheduleActionSuccess).result, const SlotBatchResult(changed: 10, skipped: 2));
  });
}
