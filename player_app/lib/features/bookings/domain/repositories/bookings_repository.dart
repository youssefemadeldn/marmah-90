import 'package:dartz/dartz.dart';

import '../../../../core/network/api_envelope.dart';
import '../../../../core/network/failure.dart';
import '../entities/booking.dart';

enum BookingScope { upcoming, past }

abstract class BookingsRepository {
  Future<Either<Failure, PagedData<Booking>>> mine(BookingScope scope, int page);
  Future<Either<Failure, Booking>> details(String id);
  Future<Either<Failure, Booking>> confirm(String id);
  Future<Either<Failure, Unit>> cancel(String id);
  Future<Either<Failure, String?>> contactPhone();
}
