import 'package:equatable/equatable.dart';

import '../../../domain/entities/app_user.dart';

sealed class UsersListState extends Equatable {
  const UsersListState();
  @override
  List<Object?> get props => const [];
}

final class UsersListInitial extends UsersListState {
  const UsersListInitial();
}

final class UsersListLoading extends UsersListState {
  const UsersListLoading();
}

final class UsersListLoaded extends UsersListState {
  final List<AppUser> items;
  final bool hasMore;
  final bool loadingMore;
  const UsersListLoaded(this.items, {required this.hasMore, this.loadingMore = false});
  @override
  List<Object?> get props => [items, hasMore, loadingMore];
}

final class UsersListError extends UsersListState {
  final String message;
  final String? errorCode;
  const UsersListError(this.message, {this.errorCode});
  @override
  List<Object?> get props => [message, errorCode];
}
