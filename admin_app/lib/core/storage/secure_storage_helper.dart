import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:injectable/injectable.dart';

import '../constants/app_constants.dart';

@lazySingleton
class SecureStorageHelper {
  final FlutterSecureStorage _storage;
  SecureStorageHelper(this._storage);

  Future<void> saveToken(String value) => _storage.write(key: kTokenKey, value: value);
  Future<String?> getToken() => _storage.read(key: kTokenKey);
  Future<void> deleteToken() => _storage.delete(key: kTokenKey);

  Future<void> saveRefreshToken(String value) => _storage.write(key: kRefreshTokenKey, value: value);
  Future<String?> getRefreshToken() => _storage.read(key: kRefreshTokenKey);
  Future<void> deleteRefreshToken() => _storage.delete(key: kRefreshTokenKey);

  Future<void> saveClub(String json) => _storage.write(key: kClubKey, value: json);
  Future<String?> getClub() => _storage.read(key: kClubKey);
  Future<void> deleteClub() => _storage.delete(key: kClubKey);

  Future<void> saveString(String key, String value) => _storage.write(key: key, value: value);
  Future<String?> getString(String key) => _storage.read(key: key);
  Future<void> deleteKey(String key) => _storage.delete(key: key);
  Future<void> clearAll() => _storage.deleteAll();
}
