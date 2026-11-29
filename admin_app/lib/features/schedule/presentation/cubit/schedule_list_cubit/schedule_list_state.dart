import 'package:equatable/equatable.dart';

import '../../../domain/entities/schedule_slot.dart';

sealed class ScheduleListState extends Equatable {
  const ScheduleListState();
  @override
  List<Object?> get props => const [];
}

final class ScheduleListInitial extends ScheduleListState {
  const ScheduleListInitial();
}

final class ScheduleListLoading extends ScheduleListState {
  const ScheduleListLoading();
}

final class ScheduleListLoaded extends ScheduleListState {
  final DateTime date;
  final List<ScheduleSlot> slots;
  const ScheduleListLoaded(this.date, this.slots);
  @override
  List<Object?> get props => [date, slots];
}

final class ScheduleListError extends ScheduleListState {
  final String message;
  final String? errorCode;
  const ScheduleListError(this.message, {this.errorCode});
  @override
  List<Object?> get props => [message, errorCode];
}
