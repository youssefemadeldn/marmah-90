import 'package:dartz/dartz.dart';

import '../../../../core/network/failure.dart';
import '../entities/admin_user.dart';

abstract class AuthRepository {
  Future<Either<Failure, AdminUser>> login(String email, String password);
  Future<void> logout();
  Future<bool> hasSession();
}
