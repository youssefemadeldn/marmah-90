import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/api_envelope.dart';
import '../../../../core/network/api_manager.dart';
import '../../../../core/network/failure.dart';
import '../models/auth_requests.dart';
import '../models/auth_response.dart';

@lazySingleton
class AuthRemoteDataSource {
  final ApiManager _api;
  AuthRemoteDataSource(this._api);

  AuthResponse _parse(Object? json) => unwrapServiceResult(json, (d) => AuthResponse.fromJson(d as Map<String, dynamic>));

  Future<Either<Failure, AuthResponse>> login(LoginRequest request) =>
      _api.post<AuthResponse>(path: ApiConstants.login, body: request.toJson(), fromJson: _parse);

  Future<Either<Failure, AuthResponse>> register(RegisterRequest request) =>
      _api.post<AuthResponse>(path: ApiConstants.register, body: request.toJson(), fromJson: _parse);

  Future<Either<Failure, Unit>> forgotPassword(String email) =>
      _api.post<Unit>(path: ApiConstants.forgotPassword, body: {'email': email}, fromJson: (_) => unit);

  Future<Either<Failure, Unit>> logout(String refreshToken) =>
      _api.post<Unit>(path: ApiConstants.logout, body: {'refreshToken': refreshToken}, fromJson: (_) => unit);
}
