import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../../core/network/failure_messages.dart' as core;
import '../../../domain/repositories/users_repository.dart';
import 'block_user_state.dart';

@injectable
class BlockUserCubit extends Cubit<BlockUserState> {
  final UsersRepository _repository;
  BlockUserCubit(this._repository) : super(const BlockUserInitial());

  Future<void> setBlocked(String id, bool isBlocked) async {
    emit(const BlockUserLoading());
    final result = await _repository.setBlocked(id, isBlocked);
    result.fold(
      (failure) => emit(BlockUserError(core.failureToMessage(failure), errorCode: failure.errorCode)),
      (user) => emit(BlockUserSuccess(user)),
    );
  }
}
