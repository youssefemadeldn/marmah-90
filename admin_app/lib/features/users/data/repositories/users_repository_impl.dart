import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/network/failure.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/users_repository.dart';
import '../datasources/users_remote_data_source.dart';

@LazySingleton(as: UsersRepository)
class UsersRepositoryImpl implements UsersRepository {
  final UsersRemoteDataSource _remote;
  UsersRepositoryImpl(this._remote);

  @override
  Future<Either<Failure, UsersPage>> list({String? query, required int page}) async {
    final result = await _remote.list(query: query, page: page);
    return result.map((p) => UsersPage(p.items.map((e) => e.toEntity()).toList(), hasMore: p.hasMore));
  }

  @override
  Future<Either<Failure, AppUser>> setBlocked(String id, bool isBlocked) async =>
      (await _remote.setBlocked(id, isBlocked)).map((e) => e.toEntity());
}
