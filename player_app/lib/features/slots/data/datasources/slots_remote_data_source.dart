import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/helpers/format_helper.dart';
import '../../../../core/network/api_envelope.dart';
import '../../../../core/network/api_manager.dart';
import '../../../../core/network/failure.dart';
import '../../domain/entities/held_booking.dart';
import '../../domain/entities/pitch_calendar.dart';
import '../../domain/entities/slot.dart';
import '../models/slot_responses.dart';

@lazySingleton
class SlotsRemoteDataSource {
  final ApiManager _api;
  SlotsRemoteDataSource(this._api);

  Future<Either<Failure, PitchCalendar>> getCalendar() => _api.get<PitchCalendar>(
        path: '/pitch',
        fromJson: (json) => unwrapServiceResult(json, (d) => PitchCalendarResponse.fromJson(d as Map<String, dynamic>)),
      );

  Future<Either<Failure, List<DayAvailability>>> getDays(DateTime from, DateTime to) => _api.get<List<DayAvailability>>(
        path: '/slots/days',
        query: {'from': FormatHelper.apiDate(from), 'to': FormatHelper.apiDate(to)},
        fromJson: (json) => unwrapList(json, DayResponse.fromJson),
      );

  Future<Either<Failure, List<Slot>>> getSlots(DateTime date) => _api.get<List<Slot>>(
        path: '/slots',
        query: {'date': FormatHelper.apiDate(date)},
        fromJson: (json) => unwrapList(json, SlotResponse.fromJson),
      );

  Future<Either<Failure, HeldBooking>> hold(String slotId) => _api.post<HeldBooking>(
        path: '/bookings',
        body: {'slotId': slotId},
        fromJson: (json) => unwrapServiceResult(json, (d) => HeldBookingResponse.fromJson(d as Map<String, dynamic>)),
      );
}
