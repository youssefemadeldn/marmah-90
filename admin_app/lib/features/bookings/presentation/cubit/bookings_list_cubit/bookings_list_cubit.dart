import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../../core/network/failure_messages.dart' as core;
import '../../../domain/repositories/bookings_repository.dart';
import 'bookings_list_state.dart';

@injectable
class BookingsListCubit extends Cubit<BookingsListState> {
  final BookingsRepository _repository;
  BookingsListCubit(this._repository) : super(const BookingsListInitial());

  DateTime? date;
  String? status;
  String query = '';
  int _page = 1;

  Future<void> load({DateTime? date, bool clearDate = false, String? status, bool clearStatus = false, String? query}) async {
    if (clearDate) this.date = null;
    if (date != null) this.date = date;
    if (clearStatus) this.status = null;
    if (status != null) this.status = status;
    if (query != null) this.query = query;
    _page = 1;
    emit(const BookingsListLoading());
    final result = await _repository.list(date: this.date, status: this.status, query: this.query, page: 1);
    result.fold(
      (failure) => emit(BookingsListError(core.failureToMessage(failure), errorCode: failure.errorCode)),
      (page) => emit(BookingsListLoaded(page.items, hasMore: page.hasMore)),
    );
  }

  Future<void> loadMore() async {
    final current = state;
    if (current is! BookingsListLoaded || !current.hasMore || current.loadingMore) return;
    emit(BookingsListLoaded(current.items, hasMore: true, loadingMore: true));
    final result = await _repository.list(date: date, status: status, query: query, page: _page + 1);
    result.fold(
      (failure) => emit(BookingsListLoaded(current.items, hasMore: true)),
      (page) {
        _page += 1;
        emit(BookingsListLoaded([...current.items, ...page.items], hasMore: page.hasMore));
      },
    );
  }

  /// Poll tick: reload the first page without loading or error states.
  /// Skipped while a page is loading; emits only when the page actually
  /// changed; a failure keeps the last good list. Nothing on screen flickers.
  Future<void> silentRefresh() async {
    final current = state;
    if (current is! BookingsListLoaded || current.loadingMore) return;
    final result = await _repository.list(date: date, status: status, query: query, page: 1);
    if (state is! BookingsListLoaded) return;
    result.fold(
      (_) {},
      (page) {
        if (listEquals(current.items, page.items) && current.hasMore == page.hasMore) return;
        _page = 1;
        emit(BookingsListLoaded(page.items, hasMore: page.hasMore));
      },
    );
  }

  /// App resume: silent when a list is on screen, full load otherwise.
  Future<void> resumeRefresh() {
    final current = state;
    if (current is BookingsListLoaded) return silentRefresh();
    return load();
  }
}
