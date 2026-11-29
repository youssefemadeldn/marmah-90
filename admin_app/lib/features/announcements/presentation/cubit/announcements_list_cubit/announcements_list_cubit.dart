import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../../core/network/failure_messages.dart' as core;
import '../../../domain/repositories/announcements_repository.dart';
import 'announcements_list_state.dart';

@injectable
class AnnouncementsListCubit extends Cubit<AnnouncementsListState> {
  final AnnouncementsRepository _repository;
  AnnouncementsListCubit(this._repository) : super(const AnnouncementsListInitial());

  int _page = 1;

  Future<void> load() async {
    _page = 1;
    emit(const AnnouncementsListLoading());
    final result = await _repository.list(page: 1);
    result.fold(
      (failure) => emit(AnnouncementsListError(core.failureToMessage(failure))),
      (page) => emit(AnnouncementsListLoaded(page.items, hasMore: page.hasMore)),
    );
  }

  Future<void> loadMore() async {
    final current = state;
    if (current is! AnnouncementsListLoaded || !current.hasMore || current.loadingMore) return;
    emit(AnnouncementsListLoaded(current.items, hasMore: true, loadingMore: true));
    final result = await _repository.list(page: _page + 1);
    result.fold(
      (failure) => emit(AnnouncementsListLoaded(current.items, hasMore: true)),
      (page) {
        _page += 1;
        emit(AnnouncementsListLoaded([...current.items, ...page.items], hasMore: page.hasMore));
      },
    );
  }

  /// Cancels a scheduled announcement. Returns an error message, or null on success.
  Future<String?> cancel(String id) async {
    final result = await _repository.cancel(id);
    return result.fold((failure) => core.failureToMessage(failure), (updated) {
      final current = state;
      if (current is AnnouncementsListLoaded) {
        emit(AnnouncementsListLoaded([for (final a in current.items) a.id == id ? updated : a], hasMore: current.hasMore));
      }
      return null;
    });
  }
}
