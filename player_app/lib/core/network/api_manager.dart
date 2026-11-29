import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';

import 'api_result.dart';
import 'failure.dart';
import '../monitoring/monitoring_service.dart';

typedef JsonMapper<T> = T Function(Object? json);

@lazySingleton
class ApiManager {
  final Dio _dio;
  ApiManager(this._dio);

  Future<Either<Failure, T>> get<T>({required String path, required JsonMapper<T> fromJson, Map<String, dynamic>? query}) =>
      _send(() => _dio.get<Object?>(path, queryParameters: query), fromJson);

  Future<Either<Failure, T>> post<T>({required String path, required JsonMapper<T> fromJson, Object? body}) =>
      _send(() => _dio.post<Object?>(path, data: body), fromJson);

  Future<Either<Failure, T>> put<T>({required String path, required JsonMapper<T> fromJson, Object? body}) =>
      _send(() => _dio.put<Object?>(path, data: body), fromJson);

  Future<Either<Failure, T>> patch<T>({required String path, required JsonMapper<T> fromJson, Object? body}) =>
      _send(() => _dio.patch<Object?>(path, data: body), fromJson);

  Future<Either<Failure, T>> delete<T>({required String path, required JsonMapper<T> fromJson, Object? body}) =>
      _send(() => _dio.delete<Object?>(path, data: body), fromJson);

  Future<Either<Failure, T>> _send<T>(Future<Response<Object?>> Function() call, JsonMapper<T> fromJson) async {
    final ApiResult<T> result = await _execute(call, fromJson);
    return switch (result) {
      ApiSuccess(:final data) => Right(data),
      ApiFailure(:final failure) => Left(failure),
    };
  }

  Future<ApiResult<T>> _execute<T>(Future<Response<Object?>> Function() call, JsonMapper<T> fromJson) async {
    try {
      final response = await call();
      return ApiSuccess(fromJson(response.data));
    } on DioException catch (e, s) {
      final failure = _mapDioError(e);
      if ((failure is ServerFailure && failure.statusCode >= 500) || e.type == DioExceptionType.badCertificate) {
        AppCrash.nonFatal(e, s, 'api ${e.requestOptions.path}');
      }
      return ApiFailure(failure);
    } on FormatException catch (e, s) {
      AppCrash.nonFatal(e, s, 'api parse');
      return ApiFailure(UnexpectedFailure(e.message));
    } on TypeError catch (e, s) {
      AppCrash.nonFatal(e, s, 'api parse');
      return ApiFailure(UnexpectedFailure(e.toString()));
    }
  }

  Failure _mapDioError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return const NetworkFailure();
      case DioExceptionType.badResponse:
        return _mapBadResponse(e.response);
      case DioExceptionType.transformTimeout:
      case DioExceptionType.cancel:
      case DioExceptionType.badCertificate:
      case DioExceptionType.unknown:
        return UnexpectedFailure(e.message ?? 'Unexpected error');
    }
  }

  Failure _mapBadResponse(Response<Object?>? response) {
    final status = response?.statusCode;
    if (status == null) return const UnexpectedFailure('Bad response without status');
    final body = response?.data;
    final map = body is Map<String, dynamic> ? body : const <String, dynamic>{};
    final message = map['message'] is String ? map['message'] as String : '';
    final code = map['errorCode'] is String ? map['errorCode'] as String : null;
    if (status == 401) return UnauthorizedFailure(message: message.isEmpty ? null : message, errorCode: code);
    if (status == 422) return ValidationFailure(_validationText(map, message), errorCode: code);
    return ServerFailure(status, message, errorCode: code);
  }

  String _validationText(Map<String, dynamic> map, String message) {
    final errors = map['errors'];
    if (errors is Map<String, dynamic>) {
      for (final value in errors.values) {
        if (value is List && value.isNotEmpty && value.first is String) return value.first as String;
      }
    }
    return message;
  }
}
