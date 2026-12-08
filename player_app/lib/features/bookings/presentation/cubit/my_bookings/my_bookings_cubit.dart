import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/network/failure_messages.dart' as core;
import '../../../domain/repositories/bookings_repository.dart';
import 'my_bookings_state.dart';

/// One instance per tab (upcoming / past).
class MyBookingsCubit extends Cubit<MyBookingsState> {
  final BookingsRepository _repository;
  final BookingScope scope;
  MyBookingsCubit(this._repository, this.scope) : super(const MyBookingsState());

  Future<void> load() async {
    emit(state.copyWith(status: MyBookingsStatus.loading));
    final phone = scope == BookingScope.upcoming ? await _repository.contactPhone() : null;
    final result = await _repository.mine(scope, 1);
    // The screen that owns this cubit can be gone by the time the round trip
    // lands: the tab reloads every time it is shown again, so a player who
    // leaves while it is loading closes the cubit under the response. Emitting
    // then throws "Cannot emit new states after calling close" and fails the
    // walk with a state error nobody asked for (G-PLAYER-14, run 48091770032).
    if (isClosed) return;
    result.fold(
      (failure) => emit(state.copyWith(status: MyBookingsStatus.error, message: core.failureToMessage(failure))),
      (paged) => emit(MyBookingsState(
        status: MyBookingsStatus.loaded,
        items: paged.items,
        page: 1,
        hasMore: paged.hasMore,
        contactPhone: phone?.fold((_) => null, (p) => p),
      )),
    );
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.loadingMore || state.status != MyBookingsStatus.loaded) return;
    emit(state.copyWith(loadingMore: true));
    final result = await _repository.mine(scope, state.page + 1);
    if (isClosed) return;
    result.fold(
      (failure) => emit(state.copyWith(loadingMore: false)),
      (paged) => emit(state.copyWith(items: [...state.items, ...paged.items], page: state.page + 1, hasMore: paged.hasMore, loadingMore: false)),
    );
  }

  Future<String?> cancel(String id) async {
    final result = await _repository.cancel(id);
    return result.fold((failure) => core.failureToMessage(failure), (_) {
      load();
      return null;
    });
  }
}
