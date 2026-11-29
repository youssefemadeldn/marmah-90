import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/network/failure.dart';
import '../../../../core/storage/secure_storage_helper.dart';
import '../../domain/entities/admin_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';
import '../models/login_request.dart';

@LazySingleton(as: AuthRepository)
class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource _remote;
  final SecureStorageHelper _storage;
  AuthRepositoryImpl(this._remote, this._storage);

  @override
  Future<Either<Failure, AdminUser>> login(String email, String password) async {
    final result = await _remote.login(LoginRequest(email: email, password: password));
    return result.fold((failure) async => Left<Failure, AdminUser>(failure), (auth) async {
      if (!auth.isAdmin) return const Left<Failure, AdminUser>(ForbiddenFailure(errorCode: 'NOT_ADMIN'));
      await _storage.saveToken(auth.accessToken);
      await _storage.saveRefreshToken(auth.refreshToken);
      return Right<Failure, AdminUser>(auth.user);
    });
  }

  @override
  Future<void> logout() async {
    final refresh = await _storage.getRefreshToken();
    if (refresh != null) await _remote.logout(refresh);
    await _storage.deleteToken();
    await _storage.deleteRefreshToken();
  }

  @override
  Future<bool> hasSession() async => (await _storage.getToken()) != null;
}
