import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/api_envelope.dart';
import '../../../../core/network/api_manager.dart';
import '../../../../core/network/failure.dart';
import '../models/auth_response.dart';
import '../models/login_request.dart';

@lazySingleton
class AuthRemoteDataSource {
  final ApiManager _api;
  AuthRemoteDataSource(this._api);

  Future<Either<Failure, AuthResponse>> login(LoginRequest request) => _api.post<AuthResponse>(
        path: ApiConstants.login,
        body: request.toJson(),
        fromJson: (json) => unwrapServiceResult(json, (d) => AuthResponse.fromJson(d as Map<String, dynamic>)),
      );

  Future<Either<Failure, Unit>> logout(String refreshToken) => _api.post<Unit>(
        path: ApiConstants.logout,
        body: {'refreshToken': refreshToken},
        fromJson: (_) => unit,
      );
}
