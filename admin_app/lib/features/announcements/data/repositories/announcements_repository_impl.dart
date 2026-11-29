import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/network/failure.dart';
import '../../domain/entities/announcement.dart';
import '../../domain/repositories/announcements_repository.dart';
import '../datasources/announcements_remote_data_source.dart';

@LazySingleton(as: AnnouncementsRepository)
class AnnouncementsRepositoryImpl implements AnnouncementsRepository {
  final AnnouncementsRemoteDataSource _remote;
  AnnouncementsRepositoryImpl(this._remote);

  @override
  Future<Either<Failure, AnnouncementsPage>> list({required int page}) async {
    final result = await _remote.list(page: page);
    return result.map((p) => AnnouncementsPage(p.items.map((e) => e.toEntity()).toList(), hasMore: p.hasMore));
  }

  @override
  Future<Either<Failure, AudiencePreview>> preview(String audience) => _remote.preview(audience);

  @override
  Future<Either<Failure, Announcement>> create(AnnouncementDraft draft) async => (await _remote.create(draft)).map((e) => e.toEntity());

  @override
  Future<Either<Failure, Announcement>> cancel(String id) async => (await _remote.cancel(id)).map((e) => e.toEntity());
}
