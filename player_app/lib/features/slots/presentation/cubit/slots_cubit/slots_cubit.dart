import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../../core/network/failure_messages.dart' as core;
import '../../../../../core/monitoring/monitoring_service.dart';
import '../../../domain/repositories/slots_repository.dart';
import 'slots_state.dart';

@injectable
class SlotsCubit extends Cubit<SlotsState> {
  final SlotsRepository _repository;
  SlotsCubit(this._repository) : super(const SlotsInitial());

  /// The club this board belongs to. Null keeps the legacy single-club path, which the app still
  /// uses until the marketplace is the entry point.
  String? _clubId;

  Future<void> load({String? clubId, DateTime? keepSelected}) async {
    _clubId = clubId;
    emit(const SlotsLoading());
    final calendar = await _repository.getCalendar();
    await calendar.fold(
      (failure) async => emit(SlotsError(core.failureToMessage(failure), errorCode: failure.errorCode)),
      (pitch) async {
        final from = pitch.today;
        final to = from.add(Duration(days: pitch.dayCount - 1));
        final days = await _repository.getDays(from, to, clubId: _clubId);
        await days.fold(
          (failure) async => emit(SlotsError(core.failureToMessage(failure), errorCode: failure.errorCode)),
          (list) async {
            final selected = keepSelected != null && !keepSelected.isBefore(from) && !keepSelected.isAfter(to) ? keepSelected : from;
            final slots = await _repository.getSlots(selected, clubId: _clubId);
            slots.fold(
              (failure) => emit(SlotsError(core.failureToMessage(failure), errorCode: failure.errorCode)),
              (s) => emit(SlotsLoaded(days: list, selected: selected, slots: s)),
            );
          },
        );
      },
    );
  }

  Future<void> select(DateTime date) async {
    final current = state;
    if (current is! SlotsLoaded) return;
    AppAnalytics.event('date_selected', {'date_offset': date.difference(DateTime.now()).inDays});
    emit(SlotsLoaded(days: current.days, selected: date, slots: current.slots, refreshingSlots: true));
    final result = await _repository.getSlots(date, clubId: _clubId);
    result.fold(
      (failure) => emit(SlotsError(core.failureToMessage(failure), errorCode: failure.errorCode)),
      (slots) => emit(SlotsLoaded(days: current.days, selected: date, slots: slots)),
    );
  }

  Future<void> refresh() {
    final current = state;
    return load(keepSelected: current is SlotsLoaded ? current.selected : null);
  }

  /// Poll tick: refetch the visible day without loading or error states.
  /// Emits only when the server list actually changed; a failure keeps the
  /// last good list and the next tick retries. Nothing on screen flickers.
  Future<void> silentRefresh() async {
    final current = state;
    if (current is! SlotsLoaded) return;
    final result = await _repository.getSlots(current.selected, clubId: _clubId);
    final latest = state;
    if (latest is! SlotsLoaded || latest.selected != current.selected) return;
    result.fold(
      (_) {},
      (slots) {
        if (listEquals(current.slots, slots)) return;
        emit(SlotsLoaded(days: current.days, selected: current.selected, slots: slots));
      },
    );
  }

  /// App resume: silent when a list is on screen, full load otherwise.
  Future<void> resumeRefresh() {
    final current = state;
    if (current is SlotsLoaded) return silentRefresh();
    return refresh();
  }
}
