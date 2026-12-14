import 'package:dartz/dartz.dart';

import '../../../../core/network/failure.dart';
import '../../../slots/domain/entities/pitch_calendar.dart';
import '../../../slots/domain/entities/slot.dart';
import '../entities/club_card.dart';

/// The marketplace and a club's own board. The day range still comes from /pitch, which answers
/// the same for every club today; only the slots and days are per club.
abstract class ClubsRepository {
  Future<Either<Failure, List<ClubCard>>> getClubs();
  Future<Either<Failure, ClubCard>> getClub(String clubId);
  Future<Either<Failure, List<DayAvailability>>> getDays(String clubId, DateTime from, DateTime to);
  Future<Either<Failure, List<Slot>>> getSlots(String clubId, DateTime date);
}
