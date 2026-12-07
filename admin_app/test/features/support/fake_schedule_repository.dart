import 'package:admin_app/core/network/failure.dart';
import 'package:admin_app/features/schedule/domain/entities/schedule_slot.dart';
import 'package:admin_app/features/schedule/domain/entities/slot_batch_result.dart';
import 'package:admin_app/features/schedule/domain/repositories/schedule_repository.dart';
import 'package:dartz/dartz.dart';

/// Records what a screen sends to the API, so a test can check the exact value
/// a price field saved. Every call answers with a failure, so the screen stays
/// open and the recorded value can be read.
class FakeScheduleRepository implements ScheduleRepository {
  double? savedPrice;
  double? bulkPrice;
  String? savedSlotId;

  static const Failure _failure = ServerFailure(500, 'test');

  @override
  Future<Either<Failure, List<ScheduleSlot>>> getSchedule(DateTime date) async => const Left(_failure);

  @override
  Future<Either<Failure, ScheduleSlot>> createSlot({required DateTime startsAt, required DateTime endsAt, required double price}) async {
    savedPrice = price;
    return const Left(_failure);
  }

  @override
  Future<Either<Failure, ScheduleSlot>> updateSlot(String id, {DateTime? startsAt, DateTime? endsAt, double? price, bool? isClosed}) async {
    savedSlotId = id;
    savedPrice = price;
    return const Left(_failure);
  }

  @override
  Future<Either<Failure, Unit>> deleteSlot(String id) async => const Left(_failure);

  @override
  Future<Either<Failure, SlotBatchResult>> generate(DateTime from, DateTime to) async => const Left(_failure);

  @override
  Future<Either<Failure, SlotBatchResult>> setPrices({
    required DateTime from,
    required DateTime to,
    required double price,
    List<int>? weekdays,
    String? fromTime,
    String? toTime,
  }) async {
    bulkPrice = price;
    return const Left(_failure);
  }
}
