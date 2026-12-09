import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/network/api_envelope.dart';
import '../../../../core/network/api_manager.dart';
import '../../../../core/network/failure.dart';
import '../../../../core/push/push_service.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/storage/secure_storage_helper.dart';
import '../../domain/entities/profile.dart';
import '../../domain/repositories/profile_repository.dart';

@LazySingleton(as: ProfileRepository)
class ProfileRepositoryImpl implements ProfileRepository {
  final ApiManager _api;
  final SecureStorageHelper _storage;
  final PushService _push;
  ProfileRepositoryImpl(this._api, this._storage, this._push);

  Profile _parse(Object? json) => unwrapServiceResult(json, (d) => Profile.fromJson(d as Map<String, dynamic>));

  @override
  Future<Either<Failure, Profile>> get() => _api.get<Profile>(path: '/me', fromJson: _parse);

  @override
  Future<Either<Failure, Profile>> update({required String fullName, required String phone, String? nickname, required String language}) =>
      _api.put<Profile>(
        path: '/me',
        body: {'fullName': fullName, 'phone': phone, 'nickname': nickname, 'preferredLanguage': language},
        fromJson: _parse,
      );

  // The account row is gone once this returns, so there is nothing left to unregister
  // the push token against: the device row went with the account. Only the local session
  // is cleared here.
  @override
  Future<Either<Failure, bool>> deleteAccount() async {
    final result = await _api.delete<bool>(path: '/me', fromJson: (_) => true);
    if (result.isLeft()) return result;
    await _storage.deleteToken();
    await _storage.deleteRefreshToken();
    return const Right(true);
  }

  @override
  Future<void> logout() async {
    await _push.unregister();
    final refresh = await _storage.getRefreshToken();
    if (refresh != null) {
      await _api.post<bool>(path: ApiConstants.logout, body: {'refreshToken': refresh}, fromJson: (_) => true);
    }
    await _storage.deleteToken();
    await _storage.deleteRefreshToken();
  }
}
