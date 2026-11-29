import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/api_envelope.dart';
import '../../../../core/network/api_manager.dart';
import '../../../../core/network/failure.dart';
import '../../domain/entities/announcement.dart';
import '../models/announcement_response.dart';

@lazySingleton
class AnnouncementsRemoteDataSource {
  final ApiManager _api;
  AnnouncementsRemoteDataSource(this._api);

  Future<Either<Failure, PagedData<AnnouncementResponse>>> list({required int page}) =>
      _api.get<PagedData<AnnouncementResponse>>(
        path: '/admin/announcements',
        query: {'page': page, 'pageSize': kDefaultPageSize},
        fromJson: (json) => unwrapPaged(json, AnnouncementResponse.fromJson),
      );

  Future<Either<Failure, AudiencePreview>> preview(String audience) => _api.post<AudiencePreview>(
        path: '/admin/announcements/preview',
        body: {'audience': audience},
        fromJson: (json) => unwrapServiceResult(json, (d) {
          final m = d as Map<String, dynamic>;
          return AudiencePreview(recipients: m['recipients'] as int, devices: m['devices'] as int);
        }),
      );

  Future<Either<Failure, AnnouncementResponse>> create(AnnouncementDraft draft) => _api.post<AnnouncementResponse>(
        path: '/admin/announcements',
        body: {
          'title': draft.title,
          'body': draft.body,
          'titleAr': draft.titleAr,
          'bodyAr': draft.bodyAr,
          'type': draft.type,
          'audience': draft.audience,
          'scheduledFor': draft.scheduledFor?.toUtc().toIso8601String(),
        },
        fromJson: (json) => unwrapServiceResult(json, (d) => AnnouncementResponse.fromJson(d as Map<String, dynamic>)),
      );

  Future<Either<Failure, AnnouncementResponse>> cancel(String id) => _api.delete<AnnouncementResponse>(
        path: '/admin/announcements/$id',
        fromJson: (json) => unwrapServiceResult(json, (d) => AnnouncementResponse.fromJson(d as Map<String, dynamic>)),
      );
}
