import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/network/failure_messages.dart' as core;
import '../../../../../core/monitoring/monitoring_service.dart';
import '../../../domain/repositories/bookings_repository.dart';
import 'hold_flow_state.dart';

/// Drives the hold screen: countdown, confirm and cancel.
class HoldFlowCubit extends Cubit<HoldFlowState> {
  final BookingsRepository _repository;
  final String bookingId;
  final DateTime holdExpiresAt;
  final DateTime Function() _now;
  Timer? _timer;

  HoldFlowCubit(this._repository, {required this.bookingId, required this.holdExpiresAt, DateTime Function()? now})
      : _now = now ?? DateTime.now,
        super(HoldFlowState(phase: HoldPhase.holding, remaining: _diff(holdExpiresAt, now ?? DateTime.now))) {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    if (state.remaining == Duration.zero) emit(state.copyWith(phase: HoldPhase.expired));
  }

  static Duration _diff(DateTime end, DateTime Function() now) {
    final d = end.difference(now());
    return d.isNegative ? Duration.zero : d;
  }

  void tick() {
    if (state.finished || state.busy) return;
    final remaining = _diff(holdExpiresAt, _now);
    if (remaining == Duration.zero) {
      _timer?.cancel();
      emit(state.copyWith(phase: HoldPhase.expired, remaining: Duration.zero));
    } else {
      emit(state.copyWith(remaining: remaining));
    }
  }

  Future<void> confirm() async {
    if (state.phase != HoldPhase.holding) return;
    emit(state.copyWith(phase: HoldPhase.confirming, clearError: true));
    final result = await _repository.confirm(bookingId);
    result.fold(
      (failure) {
        if (failure.errorCode == 'HOLD_EXPIRED') {
          _timer?.cancel();
          emit(state.copyWith(phase: HoldPhase.expired, remaining: Duration.zero));
        } else {
          emit(state.copyWith(phase: HoldPhase.holding, errorMessage: core.failureToMessage(failure), errorCode: failure.errorCode));
        }
      },
      (_) {
        AppAnalytics.event('booking_confirmed');
        _timer?.cancel();
        emit(state.copyWith(phase: HoldPhase.confirmed));
      },
    );
  }

  Future<void> cancel() async {
    if (state.phase != HoldPhase.holding) return;
    emit(state.copyWith(phase: HoldPhase.cancelling, clearError: true));
    final result = await _repository.cancel(bookingId);
    result.fold(
      (failure) => emit(state.copyWith(phase: HoldPhase.holding, errorMessage: core.failureToMessage(failure), errorCode: failure.errorCode)),
      (_) {
        AppAnalytics.event('hold_cancelled');
        _timer?.cancel();
        emit(state.copyWith(phase: HoldPhase.cancelled));
      },
    );
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
