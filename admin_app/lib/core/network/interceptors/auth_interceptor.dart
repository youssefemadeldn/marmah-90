import 'dart:async';

import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';

import '../../constants/api_constants.dart';
import '../../router/app_routes.dart';
import '../../storage/secure_storage_helper.dart';
import '../api_envelope.dart';

class AuthInterceptor extends Interceptor {
  final SecureStorageHelper _storage;
  final GoRouter _router;
  final Dio _bareDio;
  Completer<String?>? _refreshing;

  AuthInterceptor(this._storage, this._router, this._bareDio);

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    final token = await _storage.getToken();
    if (token != null) options.headers['Authorization'] = 'Bearer $token';
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final path = err.requestOptions.path;
    if (err.response?.statusCode != 401 || ApiConstants.publicPaths.contains(path)) {
      return handler.next(err);
    }
    final newToken = await _refreshOnce();
    if (newToken == null) {
      await _logout();
      return handler.next(err);
    }
    try {
      final options = err.requestOptions;
      options.headers['Authorization'] = 'Bearer $newToken';
      final retried = await _bareDio.fetch<Object?>(options);
      handler.resolve(retried);
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }

  Future<String?> _refreshOnce() {
    final running = _refreshing;
    if (running != null) return running.future;
    final completer = Completer<String?>();
    _refreshing = completer;
    _refresh().then(completer.complete).whenComplete(() => _refreshing = null);
    return completer.future;
  }

  Future<String?> _refresh() async {
    final refreshToken = await _storage.getRefreshToken();
    if (refreshToken == null) return null;
    try {
      final response = await _bareDio.post<Object?>(ApiConstants.refreshToken, data: {'refreshToken': refreshToken});
      final tokens = unwrapServiceResult(response.data, (d) => d as Map<String, dynamic>);
      final access = tokens['accessToken'] as String;
      await _storage.saveToken(access);
      await _storage.saveRefreshToken(tokens['refreshToken'] as String);
      return access;
    } on DioException {
      return null;
    } on FormatException {
      return null;
    }
  }

  Future<void> _logout() async {
    await _storage.deleteToken();
    await _storage.deleteRefreshToken();
    _router.go(AppRoutes.login);
  }
}
