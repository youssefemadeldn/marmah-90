import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/helpers/format_helper.dart';
import '../../../../core/network/api_envelope.dart';
import '../../../../core/network/api_manager.dart';
import '../../../../core/network/failure.dart';
import '../../../slots/data/models/slot_responses.dart';
import '../../../slots/domain/entities/pitch_calendar.dart';
import '../../../slots/domain/entities/slot.dart';
import '../../domain/entities/club_card.dart';
import '../models/club_card_response.dart';

@lazySingleton
class ClubsRemoteDataSource {
  final ApiManager _api;
  ClubsRemoteDataSource(this._api);

  Future<Either<Failure, List<ClubCard>>> getClubs() => _api.get<List<ClubCard>>(
        path: '/clubs',
        fromJson: (json) => unwrapList(json, ClubCardResponse.fromJson),
      );

  Future<Either<Failure, ClubCard>> getClub(String clubId) => _api.get<ClubCard>(
        path: '/clubs/$clubId',
        fromJson: (json) => unwrapServiceResult(json, (d) => ClubCardResponse.fromJson(d as Map<String, dynamic>)),
      );

  Future<Either<Failure, List<DayAvailability>>> getDays(String clubId, DateTime from, DateTime to) =>
      _api.get<List<DayAvailability>>(
        path: '/clubs/$clubId/slots/days',
        query: {'from': FormatHelper.apiDate(from), 'to': FormatHelper.apiDate(to)},
        fromJson: (json) => unwrapList(json, DayResponse.fromJson),
      );

  Future<Either<Failure, List<Slot>>> getSlots(String clubId, DateTime date) => _api.get<List<Slot>>(
        path: '/clubs/$clubId/slots',
        query: {'date': FormatHelper.apiDate(date)},
        fromJson: (json) => unwrapList(json, SlotResponse.fromJson),
      );
}
