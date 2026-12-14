import 'package:dartz/dartz.dart';

import '../../../../core/network/failure.dart';
import '../entities/held_booking.dart';
import '../entities/pitch_calendar.dart';
import '../entities/slot.dart';

abstract class SlotsRepository {
  Future<Either<Failure, PitchCalendar>> getCalendar();
  Future<Either<Failure, List<DayAvailability>>> getDays(DateTime from, DateTime to, {String? clubId});
  Future<Either<Failure, List<Slot>>> getSlots(DateTime date, {String? clubId});
  Future<Either<Failure, HeldBooking>> hold(String slotId);
}
