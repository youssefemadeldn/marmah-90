import 'package:equatable/equatable.dart';

import '../../../domain/entities/club_card.dart';

sealed class ClubsListState extends Equatable {
  const ClubsListState();
  @override
  List<Object?> get props => const [];
}

final class ClubsListInitial extends ClubsListState {
  const ClubsListInitial();
}

final class ClubsListLoading extends ClubsListState {
  const ClubsListLoading();
}

final class ClubsListLoaded extends ClubsListState {
  final List<ClubCard> clubs;
  const ClubsListLoaded(this.clubs);
  @override
  List<Object?> get props => [clubs];
}

final class ClubsListError extends ClubsListState {
  final String message;
  final String? errorCode;
  const ClubsListError(this.message, {this.errorCode});
  @override
  List<Object?> get props => [message, errorCode];
}
