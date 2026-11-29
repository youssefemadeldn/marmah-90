import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/network/api_envelope.dart';
import '../../../../core/network/failure.dart';
import '../../domain/entities/booking.dart';
import '../../domain/repositories/bookings_repository.dart';
import '../datasources/bookings_remote_data_source.dart';

@LazySingleton(as: BookingsRepository)
class BookingsRepositoryImpl implements BookingsRepository {
  final BookingsRemoteDataSource _remote;
  BookingsRepositoryImpl(this._remote);

  @override
  Future<Either<Failure, PagedData<Booking>>> mine(BookingScope scope, int page) => _remote.mine(scope, page);

  @override
  Future<Either<Failure, Booking>> details(String id) => _remote.details(id);

  @override
  Future<Either<Failure, Booking>> confirm(String id) => _remote.confirm(id);

  @override
  Future<Either<Failure, Unit>> cancel(String id) => _remote.cancel(id);

  @override
  Future<Either<Failure, String?>> contactPhone() => _remote.contactPhone();
}
