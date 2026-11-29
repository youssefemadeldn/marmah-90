import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/network/failure.dart';
import '../../domain/entities/admin_booking.dart';
import '../../domain/repositories/bookings_repository.dart';
import '../datasources/bookings_remote_data_source.dart';
import '../models/booking_requests.dart';

@LazySingleton(as: BookingsRepository)
class BookingsRepositoryImpl implements BookingsRepository {
  final BookingsRemoteDataSource _remote;
  BookingsRepositoryImpl(this._remote);

  @override
  Future<Either<Failure, BookingsPage>> list({DateTime? date, String? status, String? query, required int page}) async {
    final result = await _remote.list(date: date, status: status, query: query, page: page);
    return result.map((paged) => BookingsPage(paged.items.map((e) => e.toEntity()).toList(), hasMore: paged.hasMore));
  }

  @override
  Future<Either<Failure, Unit>> create({required String slotId, required String customerName, required String customerPhone}) =>
      _remote.create(CreateBookingRequest(slotId: slotId, customerName: customerName, customerPhone: customerPhone));

  @override
  Future<Either<Failure, Unit>> cancel(String bookingId, {String? reason}) =>
      _remote.cancel(bookingId, CancelBookingRequest(reason: reason));
}
