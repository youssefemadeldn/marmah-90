import 'package:dartz/dartz.dart';

import '../../../../core/network/failure.dart';
import '../entities/schedule_slot.dart';
import '../entities/slot_batch_result.dart';

abstract class ScheduleRepository {
  Future<Either<Failure, List<ScheduleSlot>>> getSchedule(DateTime date);
  Future<Either<Failure, ScheduleSlot>> createSlot({required DateTime startsAt, required DateTime endsAt, required double price});
  Future<Either<Failure, ScheduleSlot>> updateSlot(String id, {DateTime? startsAt, DateTime? endsAt, double? price, bool? isClosed});
  Future<Either<Failure, Unit>> deleteSlot(String id);
  Future<Either<Failure, SlotBatchResult>> generate(DateTime from, DateTime to);
  Future<Either<Failure, SlotBatchResult>> setPrices({
    required DateTime from,
    required DateTime to,
    required double price,
    List<int>? weekdays,
    String? fromTime,
    String? toTime,
  });
}
