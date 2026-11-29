import 'dart:convert';
import 'dart:typed_data';

import 'package:admin_app/core/network/api_envelope.dart';
import 'package:admin_app/core/network/api_manager.dart';
import 'package:admin_app/core/network/failure.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _Adapter implements HttpClientAdapter {
  final int status;
  final Object? body;
  final bool connectionError;
  _Adapter(this.status, this.body, {this.connectionError = false});

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    if (connectionError) throw DioException.connectionError(requestOptions: options, reason: 'offline');
    return ResponseBody.fromString(jsonEncode(body), status, headers: {
      Headers.contentTypeHeader: ['application/json'],
    });
  }

  @override
  void close({bool force = false}) {}
}

ApiManager _manager(_Adapter adapter) => ApiManager(Dio()..httpClientAdapter = adapter);

void main() {
  test('success unwraps the data envelope', () async {
    final api = _manager(_Adapter(200, {'success': true, 'data': {'n': 5}}));
    final result = await api.get<int>(path: '/x', fromJson: (j) => unwrapServiceResult(j, (d) => (d as Map)['n'] as int));
    expect(result.getOrElse(() => -1), 5);
  });

  test('paged response keeps meta', () async {
    final api = _manager(_Adapter(200, {
      'success': true,
      'data': [{'a': 1}],
      'meta': {'page': 1, 'pageSize': 1, 'total': 3},
    }));
    final result = await api.get<PagedData<int>>(path: '/x', fromJson: (j) => unwrapPaged(j, (m) => m['a'] as int));
    final page = result.toOption().toNullable()!;
    expect(page.items, [1]);
    expect(page.hasMore, isTrue);
  });

  test('401 maps to UnauthorizedFailure with errorCode', () async {
    final api = _manager(_Adapter(401, {'success': false, 'message': 'Bad login', 'errorCode': 'AUTH_INVALID_CREDENTIALS'}));
    final result = await api.get<int>(path: '/x', fromJson: (_) => 1);
    expect(result.swap().toOption().toNullable(), const UnauthorizedFailure(message: 'Bad login', errorCode: 'AUTH_INVALID_CREDENTIALS'));
  });

  test('422 maps to ValidationFailure using the first field error', () async {
    final api = _manager(_Adapter(422, {
      'message': 'Validation failed',
      'errorCode': 'VALIDATION_FAILED',
      'errors': {'email': ['Email is invalid']},
    }));
    final result = await api.post<int>(path: '/x', fromJson: (_) => 1);
    expect(result.swap().toOption().toNullable(), const ValidationFailure('Email is invalid', errorCode: 'VALIDATION_FAILED'));
  });

  test('409 keeps status, message and errorCode', () async {
    final api = _manager(_Adapter(409, {'message': 'Slot taken', 'errorCode': 'SLOT_NOT_AVAILABLE'}));
    final result = await api.post<int>(path: '/x', fromJson: (_) => 1);
    expect(result.swap().toOption().toNullable(), const ServerFailure(409, 'Slot taken', errorCode: 'SLOT_NOT_AVAILABLE'));
  });

  test('connection error maps to NetworkFailure', () async {
    final api = _manager(_Adapter(0, null, connectionError: true));
    final result = await api.get<int>(path: '/x', fromJson: (_) => 1);
    expect(result.swap().toOption().toNullable(), const NetworkFailure());
  });

  test('malformed body maps to UnexpectedFailure instead of throwing', () async {
    final api = _manager(_Adapter(200, ['not an object']));
    final result = await api.get<int>(path: '/x', fromJson: (j) => unwrapServiceResult(j, (_) => 1));
    expect(result.swap().toOption().toNullable(), isA<UnexpectedFailure>());
  });
}
