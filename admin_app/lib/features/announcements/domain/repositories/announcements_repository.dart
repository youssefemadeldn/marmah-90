import 'package:dartz/dartz.dart';

import '../../../../core/network/failure.dart';
import '../entities/announcement.dart';

abstract class AnnouncementsRepository {
  Future<Either<Failure, AnnouncementsPage>> list({required int page});
  Future<Either<Failure, AudiencePreview>> preview(String audience);
  Future<Either<Failure, Announcement>> create(AnnouncementDraft draft);
  Future<Either<Failure, Announcement>> cancel(String id);
}
