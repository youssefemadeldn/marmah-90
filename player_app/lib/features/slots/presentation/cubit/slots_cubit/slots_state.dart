import 'package:equatable/equatable.dart';

import '../../../domain/entities/pitch_calendar.dart';
import '../../../domain/entities/slot.dart';

sealed class SlotsState extends Equatable {
  const SlotsState();
  @override
  List<Object?> get props => const [];
}

final class SlotsInitial extends SlotsState {
  const SlotsInitial();
}

final class SlotsLoading extends SlotsState {
  const SlotsLoading();
}

final class SlotsLoaded extends SlotsState {
  final List<DayAvailability> days;
  final DateTime selected;
  final List<Slot> slots;
  final bool refreshingSlots;
  const SlotsLoaded({required this.days, required this.selected, required this.slots, this.refreshingSlots = false});

  @override
  List<Object?> get props => [days, selected, slots, refreshingSlots];
}

final class SlotsError extends SlotsState {
  final String message;
  final String? errorCode;
  const SlotsError(this.message, {this.errorCode});
  @override
  List<Object?> get props => [message, errorCode];
}
