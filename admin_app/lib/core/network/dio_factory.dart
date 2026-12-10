import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:injectable/injectable.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';

import '../constants/api_constants.dart';
import '../storage/secure_storage_helper.dart';
import 'interceptors/auth_interceptor.dart';
import 'interceptors/language_interceptor.dart';

/// Method, URL, status and the server's error body only: no request or response
/// bodies and no headers, so passwords and tokens never reach the log. It goes
/// to the platform log (logcat), never to Crashlytics and never to the screen.
void _logHttp(Object line) => debugPrint('[http] $line');

@lazySingleton
class DioFactory {
  final SecureStorageHelper _storage;
  final GoRouter _router;
  DioFactory(this._storage, this._router);

  Dio create() {
    final bare = _newDio()..interceptors.add(LanguageInterceptor());
    final dio = _newDio();
    dio.interceptors.add(LanguageInterceptor());
    if (ApiConstants.httpLogEnabled) {
      dio.interceptors.add(PrettyDioLogger(
        requestHeader: false,
        requestBody: false,
        responseHeader: false,
        responseBody: false,
        error: true,
        logPrint: _logHttp,
      ));
    }
    dio.interceptors.add(AuthInterceptor(_storage, _router, bare));
    return dio;
  }

  Dio _newDio() => Dio(BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: ApiConstants.connectTimeout,
        receiveTimeout: ApiConstants.receiveTimeout,
        sendTimeout: ApiConstants.sendTimeout,
        headers: {'Accept': 'application/json'},
      ));
}
