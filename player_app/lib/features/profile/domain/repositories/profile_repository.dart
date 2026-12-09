import 'package:dartz/dartz.dart';

import '../../../../core/network/failure.dart';
import '../entities/profile.dart';

abstract class ProfileRepository {
  Future<Either<Failure, Profile>> get();
  Future<Either<Failure, Profile>> update({required String fullName, required String phone, String? nickname, required String language});
  Future<void> logout();

  /// Deletes the caller's own account on the server and clears the local session.
  Future<Either<Failure, bool>> deleteAccount();
}
