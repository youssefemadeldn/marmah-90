import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../../core/network/failure_messages.dart' as core;
import '../../../domain/repositories/clubs_repository.dart';
import 'clubs_list_state.dart';

/// The marketplace: every active club. A club that is waiting for approval, or switched off, is
/// not in this list at all, because the API does not return it.
@injectable
class ClubsListCubit extends Cubit<ClubsListState> {
  final ClubsRepository _repository;
  ClubsListCubit(this._repository) : super(const ClubsListInitial());

  Future<void> load() async {
    emit(const ClubsListLoading());
    final result = await _repository.getClubs();
    result.fold(
      (failure) => emit(ClubsListError(core.failureToMessage(failure), errorCode: failure.errorCode)),
      (clubs) => emit(ClubsListLoaded(clubs)),
    );
  }
}
