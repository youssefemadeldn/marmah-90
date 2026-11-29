import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../../core/network/failure_messages.dart' as core;
import '../../../domain/entities/app_user.dart';
import '../../../domain/repositories/users_repository.dart';
import 'users_list_state.dart';

@injectable
class UsersListCubit extends Cubit<UsersListState> {
  final UsersRepository _repository;
  UsersListCubit(this._repository) : super(const UsersListInitial());

  String _query = '';
  int _page = 1;

  Future<void> load({String? query}) async {
    _query = query ?? _query;
    _page = 1;
    emit(const UsersListLoading());
    final result = await _repository.list(query: _query, page: 1);
    result.fold(
      (failure) => emit(UsersListError(core.failureToMessage(failure), errorCode: failure.errorCode)),
      (page) => emit(UsersListLoaded(page.items, hasMore: page.hasMore)),
    );
  }

  Future<void> loadMore() async {
    final current = state;
    if (current is! UsersListLoaded || !current.hasMore || current.loadingMore) return;
    emit(UsersListLoaded(current.items, hasMore: true, loadingMore: true));
    final result = await _repository.list(query: _query, page: _page + 1);
    result.fold(
      (failure) => emit(UsersListLoaded(current.items, hasMore: true)),
      (page) {
        _page += 1;
        emit(UsersListLoaded([...current.items, ...page.items], hasMore: page.hasMore));
      },
    );
  }

  void replace(AppUser user) {
    final current = state;
    if (current is! UsersListLoaded) return;
    emit(UsersListLoaded([for (final u in current.items) u.id == user.id ? user : u], hasMore: current.hasMore));
  }
}
