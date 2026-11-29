import 'package:dartz/dartz.dart';

import '../../../../core/network/failure.dart';
import '../entities/app_user.dart';

abstract class UsersRepository {
  Future<Either<Failure, UsersPage>> list({String? query, required int page});
  Future<Either<Failure, AppUser>> setBlocked(String id, bool isBlocked);
}
