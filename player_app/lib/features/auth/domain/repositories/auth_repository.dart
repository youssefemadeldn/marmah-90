import 'package:dartz/dartz.dart';

import '../../../../core/network/failure.dart';

abstract class AuthRepository {
  Future<Either<Failure, Unit>> login(String email, String password);
  Future<Either<Failure, Unit>> register({
    required String fullName,
    required String nickname,
    required String phone,
    required String email,
    required String password,
    required String language,
  });
  Future<Either<Failure, Unit>> forgotPassword(String email);
  Future<void> logout();
  Future<bool> hasSession();
}
