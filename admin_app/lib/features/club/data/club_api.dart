import 'package:dartz/dartz.dart';

import '../../../core/network/api_envelope.dart';
import '../../../core/network/api_manager.dart';
import '../../../core/network/failure.dart';
import '../domain/entities/club_request_receipt.dart';
import '../domain/entities/club_summary.dart';

/// The club endpoints: the admin's own club, and the public application anyone may submit.
/// Plain class on purpose: it takes the registered ApiManager, so no new dependency-injection
/// registration is needed for it.
class ClubApi {
  final ApiManager _api;
  ClubApi(this._api);

  Future<Either<Failure, ClubSummary>> getOwn() => _api.get<ClubSummary>(
        path: '/admin/club',
        fromJson: (json) => unwrapServiceResult(json, (data) => ClubSummary.fromJson(data as Map<String, dynamic>)),
      );

  Future<Either<Failure, ClubRequestReceipt>> submitRequest({
    required String clubName,
    required String contactPhone,
    required String addressLine,
    required String city,
    required String contactName,
    required String contactEmail,
    String? note,
  }) =>
      _api.post<ClubRequestReceipt>(
        path: '/club-requests',
        body: {
          'clubName': clubName,
          'contactPhone': contactPhone,
          'addressLine': addressLine,
          'city': city,
          'contactName': contactName,
          'contactEmail': contactEmail,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
        fromJson: (json) =>
            unwrapServiceResult(json, (data) => ClubRequestReceipt.fromJson(data as Map<String, dynamic>)),
      );
}
