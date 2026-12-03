import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/network/failure.dart';
import '../../../../core/storage/secure_storage_helper.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';
import '../models/auth_requests.dart';
import '../models/auth_response.dart';

@LazySingleton(as: AuthRepository)
class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource _remote;
  final SecureStorageHelper _storage;
  AuthRepositoryImpl(this._remote, this._storage);

  Future<Either<Failure, Unit>> _saveTokens(Either<Failure, AuthResponse> result) => result.fold(
        (failure) async => Left<Failure, Unit>(failure),
        (auth) async {
          await _storage.saveToken(auth.accessToken);
          await _storage.saveRefreshToken(auth.refreshToken);
          return const Right<Failure, Unit>(unit);
        },
      );

  @override
  Future<Either<Failure, Unit>> login(String email, String password) async =>
      _saveTokens(await _remote.login(LoginRequest(email: email, password: password)));

  @override
  Future<Either<Failure, Unit>> register({
    required String fullName,
    required String nickname,
    required String phone,
    required String email,
    required String password,
    required String language,
  }) async =>
      _saveTokens(await _remote.register(
        RegisterRequest(fullName: fullName, nickname: nickname, phone: phone, email: email, password: password, language: language),
      ));

  @override
  Future<Either<Failure, Unit>> forgotPassword(String email) => _remote.forgotPassword(email);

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
