import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/helpers/format_helper.dart';
import '../../../../core/network/api_envelope.dart';
import '../../../../core/network/api_manager.dart';
import '../../../../core/network/failure.dart';
import '../models/admin_booking_response.dart';
import '../models/booking_requests.dart';

@lazySingleton
class BookingsRemoteDataSource {
  final ApiManager _api;
  BookingsRemoteDataSource(this._api);

  Future<Either<Failure, PagedData<AdminBookingResponse>>> list({DateTime? date, String? status, String? query, required int page}) =>
      _api.get<PagedData<AdminBookingResponse>>(
        path: '/admin/bookings',
        query: {
          'date': ?(date == null ? null : FormatHelper.apiDate(date)),
          'status': ?status,
          if (query != null && query.isNotEmpty) 'q': query,
          'page': page,
          'pageSize': kDefaultPageSize,
        },
        fromJson: (json) => unwrapPaged(json, AdminBookingResponse.fromJson),
      );

  Future<Either<Failure, Unit>> create(CreateBookingRequest request) =>
      _api.post<Unit>(path: '/admin/bookings', body: request.toJson(), fromJson: (_) => unit);

  Future<Either<Failure, Unit>> cancel(String id, CancelBookingRequest request) =>
      _api.delete<Unit>(path: '/admin/bookings/$id', body: request.toJson(), fromJson: (_) => unit);
}
