import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/network/failure.dart';
import '../../domain/entities/held_booking.dart';
import '../../domain/entities/pitch_calendar.dart';
import '../../domain/entities/slot.dart';
import '../../domain/repositories/slots_repository.dart';
import '../datasources/slots_remote_data_source.dart';

@LazySingleton(as: SlotsRepository)
class SlotsRepositoryImpl implements SlotsRepository {
  final SlotsRemoteDataSource _remote;
  SlotsRepositoryImpl(this._remote);

  @override
  Future<Either<Failure, PitchCalendar>> getCalendar() => _remote.getCalendar();

  @override
  Future<Either<Failure, List<DayAvailability>>> getDays(DateTime from, DateTime to, {String? clubId}) =>
      _remote.getDays(from, to, clubId: clubId);

  @override
  Future<Either<Failure, List<Slot>>> getSlots(DateTime date, {String? clubId}) =>
      _remote.getSlots(date, clubId: clubId);

  @override
  Future<Either<Failure, HeldBooking>> hold(String slotId) => _remote.hold(slotId);
}
