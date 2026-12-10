import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/network/failure_messages.dart' as core;
import '../../../domain/repositories/schedule_repository.dart';
import 'schedule_list_state.dart';

@injectable
class ScheduleListCubit extends Cubit<ScheduleListState> {
  final ScheduleRepository _repository;
  ScheduleListCubit(this._repository) : super(const ScheduleListInitial());

  DateTime _date = FormatHelper.pitchNowDate();

  DateTime get date => _date;

  Future<void> load([DateTime? date]) async {
    if (isClosed) return;
    _date = date ?? _date;
    emit(const ScheduleListLoading());
    final result = await _repository.getSchedule(_date);
    // The screen can be disposed while this fetch is in flight, for instance
    // when a pushed route returns and the board is torn down underneath the
    // reload. Emitting then throws "Cannot emit new states after calling
    // close", so the result is dropped instead.
    if (isClosed) return;
    result.fold(
      (failure) => emit(ScheduleListError(core.failureToMessage(failure), errorCode: failure.errorCode)),
      (slots) => emit(ScheduleListLoaded(_date, slots)),
    );
  }

  /// Poll tick: refetch the visible day without loading or error states.
  /// Emits only when the server list actually changed; a failure keeps the
  /// last good list and the next tick retries. Nothing on screen flickers.
  Future<void> silentRefresh() async {
    final current = state;
    if (current is! ScheduleListLoaded) return;
    final result = await _repository.getSchedule(current.date);
    if (isClosed) return;
    final latest = state;
    if (latest is! ScheduleListLoaded || latest.date != current.date) return;
    result.fold(
      (_) {},
      (slots) {
        if (listEquals(current.slots, slots)) return;
        emit(ScheduleListLoaded(current.date, slots));
      },
    );
  }

  /// App resume: silent when a list is on screen, full load otherwise.
  Future<void> resumeRefresh() {
    final current = state;
    if (current is ScheduleListLoaded) return silentRefresh();
    return load();
  }
}
