import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/network/api_envelope.dart';
import '../../../../core/network/api_manager.dart';
import '../../../../core/network/failure.dart';
import '../../domain/entities/booking.dart';
import '../../domain/repositories/bookings_repository.dart';
import '../models/booking_response.dart';

@lazySingleton
class BookingsRemoteDataSource {
  final ApiManager _api;
  BookingsRemoteDataSource(this._api);

  Future<Either<Failure, PagedData<Booking>>> mine(BookingScope scope, int page) => _api.get<PagedData<Booking>>(
        path: '/bookings/mine',
        query: {'scope': scope.name, 'page': page},
        fromJson: (json) => unwrapPaged(json, BookingResponse.fromJson),
      );

  Future<Either<Failure, Booking>> details(String id) => _api.get<Booking>(
        path: '/bookings/$id',
        fromJson: (json) => unwrapServiceResult(json, (d) => BookingResponse.fromJson(d as Map<String, dynamic>)),
      );

  Future<Either<Failure, Booking>> confirm(String id) => _api.post<Booking>(
        path: '/bookings/$id/confirm',
        fromJson: (json) => unwrapServiceResult(json, (d) => BookingResponse.fromJson(d as Map<String, dynamic>)),
      );

  Future<Either<Failure, Unit>> cancel(String id) => _api.delete<Unit>(path: '/bookings/$id', fromJson: (_) => unit);

  Future<Either<Failure, String?>> contactPhone() => _api.get<String?>(
        path: '/pitch',
        fromJson: (json) => unwrapServiceResult(json, (d) => (d as Map<String, dynamic>)['contactPhone'] as String?),
      );
}
