import 'package:injectable/injectable.dart';
import 'package:dartz/dartz.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/api_envelope.dart';
import '../../../../core/network/api_manager.dart';
import '../../../../core/network/failure.dart';
import '../models/user_response.dart';

@lazySingleton
class UsersRemoteDataSource {
  final ApiManager _api;
  UsersRemoteDataSource(this._api);

  Future<Either<Failure, PagedData<UserResponse>>> list({String? query, required int page}) => _api.get<PagedData<UserResponse>>(
        path: '/admin/users',
        query: {if (query != null && query.isNotEmpty) 'q': query, 'page': page, 'pageSize': kDefaultPageSize},
        fromJson: (json) => unwrapPaged(json, UserResponse.fromJson),
      );

  Future<Either<Failure, UserResponse>> setBlocked(String id, bool isBlocked) => _api.put<UserResponse>(
        path: '/admin/users/$id/block',
        body: {'isBlocked': isBlocked},
        fromJson: (json) => unwrapServiceResult(json, (d) => UserResponse.fromJson(d as Map<String, dynamic>)),
      );
}
