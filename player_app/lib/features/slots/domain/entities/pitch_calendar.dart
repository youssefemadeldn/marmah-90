import 'package:equatable/equatable.dart';

class DayAvailability extends Equatable {
  final DateTime date;
  final int availableCount;
  const DayAvailability(this.date, this.availableCount);

  @override
  List<Object?> get props => [date, availableCount];
}

class PitchCalendar extends Equatable {
  final DateTime today;
  final int? windowDays;
  const PitchCalendar({required this.today, this.windowDays});

  int get dayCount => windowDays ?? 14;

  @override
  List<Object?> get props => [today, windowDays];
}
