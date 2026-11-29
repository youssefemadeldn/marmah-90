import 'package:equatable/equatable.dart';

import '../../../domain/entities/slot_batch_result.dart';

sealed class ScheduleActionState extends Equatable {
  const ScheduleActionState();
  @override
  List<Object?> get props => const [];
}

final class ScheduleActionInitial extends ScheduleActionState {
  const ScheduleActionInitial();
}

final class ScheduleActionLoading extends ScheduleActionState {
  const ScheduleActionLoading();
}

final class ScheduleActionSuccess extends ScheduleActionState {
  final SlotBatchResult? result;
  const ScheduleActionSuccess([this.result]);
  @override
  List<Object?> get props => [result];
}

final class ScheduleActionError extends ScheduleActionState {
  final String message;
  final String? errorCode;
  const ScheduleActionError(this.message, {this.errorCode});
  @override
  List<Object?> get props => [message, errorCode];
}
