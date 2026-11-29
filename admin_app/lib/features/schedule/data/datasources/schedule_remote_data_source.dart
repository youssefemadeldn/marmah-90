import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/helpers/format_helper.dart';
import '../../../../core/network/api_envelope.dart';
import '../../../../core/network/api_manager.dart';
import '../../../../core/network/failure.dart';
import '../models/admin_slot_response.dart';
import '../models/batch_response.dart';
import '../models/slot_requests.dart';

@lazySingleton
class ScheduleRemoteDataSource {
  final ApiManager _api;
  ScheduleRemoteDataSource(this._api);

  AdminSlotResponse _slot(Object? d) => AdminSlotResponse.fromJson(d as Map<String, dynamic>);
  BatchResponse _batch(Object? json) => unwrapServiceResult(json, (d) => BatchResponse.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, List<AdminSlotResponse>>> getSchedule(DateTime date) => _api.get<List<AdminSlotResponse>>(
        path: '/admin/schedule',
        query: {'date': FormatHelper.apiDate(date)},
        fromJson: (json) => unwrapList(json, AdminSlotResponse.fromJson),
      );

  Future<Either<Failure, AdminSlotResponse>> createSlot(CreateSlotRequest request) => _api.post<AdminSlotResponse>(
        path: '/admin/slots',
        body: request.toJson(),
        fromJson: (json) => unwrapServiceResult(json, _slot),
      );

  Future<Either<Failure, AdminSlotResponse>> updateSlot(String id, UpdateSlotRequest request) => _api.put<AdminSlotResponse>(
        path: '/admin/slots/$id',
        body: request.toJson(),
        fromJson: (json) => unwrapServiceResult(json, _slot),
      );

  Future<Either<Failure, Unit>> deleteSlot(String id) =>
      _api.delete<Unit>(path: '/admin/slots/$id', fromJson: (_) => unit);

  Future<Either<Failure, BatchResponse>> generate(GenerateSlotsRequest request) =>
      _api.post<BatchResponse>(path: '/admin/slots/generate', body: request.toJson(), fromJson: _batch);

  Future<Either<Failure, BatchResponse>> setPrices(BulkPriceRequest request) =>
      _api.put<BatchResponse>(path: '/admin/slots/prices', body: request.toJson(), fromJson: _batch);
}
