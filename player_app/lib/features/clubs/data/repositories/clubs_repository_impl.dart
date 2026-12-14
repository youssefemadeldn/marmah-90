import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/network/failure.dart';
import '../../../slots/domain/entities/pitch_calendar.dart';
import '../../../slots/domain/entities/slot.dart';
import '../../domain/entities/club_card.dart';
import '../../domain/repositories/clubs_repository.dart';
import '../datasources/clubs_remote_data_source.dart';

@LazySingleton(as: ClubsRepository)
class ClubsRepositoryImpl implements ClubsRepository {
  final ClubsRemoteDataSource _remote;
  ClubsRepositoryImpl(this._remote);

  @override
  Future<Either<Failure, List<ClubCard>>> getClubs() => _remote.getClubs();

  @override
  Future<Either<Failure, ClubCard>> getClub(String clubId) => _remote.getClub(clubId);

  @override
  Future<Either<Failure, List<DayAvailability>>> getDays(String clubId, DateTime from, DateTime to) =>
      _remote.getDays(clubId, from, to);

  @override
  Future<Either<Failure, List<Slot>>> getSlots(String clubId, DateTime date) => _remote.getSlots(clubId, date);
}
