import 'package:dartz/dartz.dart';

import '../../../../core/network/failure.dart';
import '../entities/admin_booking.dart';

abstract class BookingsRepository {
  Future<Either<Failure, BookingsPage>> list({DateTime? date, String? status, String? query, required int page});
  Future<Either<Failure, Unit>> create({required String slotId, required String customerName, required String customerPhone});
  Future<Either<Failure, Unit>> cancel(String bookingId, {String? reason});
}
