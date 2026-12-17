import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../../core/network/failure.dart';
import '../../../../../core/network/failure_messages.dart' as core;
import '../../../domain/entities/slot_batch_result.dart';
import '../../../domain/repositories/schedule_repository.dart';
import 'schedule_action_state.dart';

@injectable
class ScheduleActionCubit extends Cubit<ScheduleActionState> {
  final ScheduleRepository _repository;
  ScheduleActionCubit(this._repository) : super(const ScheduleActionInitial());

  Future<void> setClosed(String slotId, bool closed) =>
      _run(() async => (await _repository.updateSlot(slotId, isClosed: closed)).map((_) => null));

  Future<void> setPrice(String slotId, double price) =>
      _run(() async => (await _repository.updateSlot(slotId, price: price)).map((_) => null));

  Future<void> delete(String slotId) => _run(() async => (await _repository.deleteSlot(slotId)).map((_) => null));

  Future<void> create({required DateTime startsAt, required DateTime endsAt, required double price}) => _run(
      () async => (await _repository.createSlot(startsAt: startsAt, endsAt: endsAt, price: price)).map((_) => null));

  Future<void> update(String slotId, {required DateTime startsAt, required DateTime endsAt, required double price, required bool isClosed}) =>
      _run(() async => (await _repository.updateSlot(slotId, startsAt: startsAt, endsAt: endsAt, price: price, isClosed: isClosed))
          .map((_) => null));

  Future<void> generate(DateTime from, DateTime to) => _run(() => _repository.generate(from, to));

  Future<void> setPrices({
    required DateTime from,
    required DateTime to,
    required double price,
    List<int>? weekdays,
    String? fromTime,
    String? toTime,
  }) =>
      _run(() => _repository.setPrices(from: from, to: to, price: price, weekdays: weekdays, fromTime: fromTime, toTime: toTime));

  Future<void> _run(Future<Either<Failure, SlotBatchResult?>> Function() action) async {
    emit(const ScheduleActionLoading());
    final result = await action();
    // The screen that owns this cubit closes on success, and it closes before the answer lands when the
    // call is slow enough: deleting a slot pops the editor while the request is still in flight. An emit
    // into a closed cubit throws "Cannot emit new states after calling close", which the walk caught as
    // an exception raised after its last step (G-ADMIN-09, run 50081476957). The answer is no longer
    // anyone's to read once the screen is gone.
    if (isClosed) return;
    result.fold(
      (failure) => emit(ScheduleActionError(core.failureToMessage(failure), errorCode: failure.errorCode)),
      (data) => emit(ScheduleActionSuccess(data)),
    );
  }
}
