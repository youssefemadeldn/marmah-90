import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/helpers/format_helper.dart';
import '../../../../core/network/failure.dart';
import '../../domain/entities/schedule_slot.dart';
import '../../domain/entities/slot_batch_result.dart';
import '../../domain/repositories/schedule_repository.dart';
import '../datasources/schedule_remote_data_source.dart';
import '../models/slot_requests.dart';

const _weekdayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

@LazySingleton(as: ScheduleRepository)
class ScheduleRepositoryImpl implements ScheduleRepository {
  final ScheduleRemoteDataSource _remote;
  ScheduleRepositoryImpl(this._remote);

  @override
  Future<Either<Failure, List<ScheduleSlot>>> getSchedule(DateTime date) async =>
      (await _remote.getSchedule(date)).map((list) => list.map((e) => e.toEntity()).toList());

  @override
  Future<Either<Failure, ScheduleSlot>> createSlot({required DateTime startsAt, required DateTime endsAt, required double price}) async =>
      (await _remote.createSlot(CreateSlotRequest(startsAt: startsAt, endsAt: endsAt, price: price))).map((e) => e.toEntity());

  @override
  Future<Either<Failure, ScheduleSlot>> updateSlot(String id, {DateTime? startsAt, DateTime? endsAt, double? price, bool? isClosed}) async =>
      (await _remote.updateSlot(id, UpdateSlotRequest(startsAt: startsAt, endsAt: endsAt, price: price, isClosed: isClosed)))
          .map((e) => e.toEntity());

  @override
  Future<Either<Failure, Unit>> deleteSlot(String id) => _remote.deleteSlot(id);

  @override
  Future<Either<Failure, SlotBatchResult>> generate(DateTime from, DateTime to) async =>
      (await _remote.generate(GenerateSlotsRequest(fromDate: FormatHelper.apiDate(from), toDate: FormatHelper.apiDate(to))))
          .map((e) => e.toEntity());

  @override
  Future<Either<Failure, SlotBatchResult>> setPrices({
    required DateTime from,
    required DateTime to,
    required double price,
    List<int>? weekdays,
    String? fromTime,
    String? toTime,
  }) async {
    final request = BulkPriceRequest(
      fromDate: FormatHelper.apiDate(from),
      toDate: FormatHelper.apiDate(to),
      price: price,
      weekdays: weekdays?.map((d) => _weekdayNames[d - 1]).toList(),
      fromTime: fromTime,
      toTime: toTime,
    );
    return (await _remote.setPrices(request)).map((e) => e.toEntity());
  }
}
