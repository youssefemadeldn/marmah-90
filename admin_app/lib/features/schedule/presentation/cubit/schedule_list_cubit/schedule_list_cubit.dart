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
    _date = date ?? _date;
    emit(const ScheduleListLoading());
    final result = await _repository.getSchedule(_date);
    result.fold(
      (failure) => emit(ScheduleListError(core.failureToMessage(failure), errorCode: failure.errorCode)),
      (slots) => emit(ScheduleListLoaded(_date, slots)),
    );
  }

  /// Poll tick: refetch the visible day without loading or error states.
  /// A failure keeps the last good list; the next tick retries.
  Future<void> silentRefresh() async {
    final current = state;
    if (current is! ScheduleListLoaded) return;
    final result = await _repository.getSchedule(current.date);
    final latest = state;
    if (latest is! ScheduleListLoaded || latest.date != current.date) return;
    result.fold(
      (_) {},
      (slots) => emit(ScheduleListLoaded(current.date, slots)),
    );
  }
}
