import 'package:equatable/equatable.dart';

import '../../../domain/entities/app_user.dart';

sealed class BlockUserState extends Equatable {
  const BlockUserState();
  @override
  List<Object?> get props => const [];
}

final class BlockUserInitial extends BlockUserState {
  const BlockUserInitial();
}

final class BlockUserLoading extends BlockUserState {
  const BlockUserLoading();
}

final class BlockUserSuccess extends BlockUserState {
  final AppUser user;
  const BlockUserSuccess(this.user);
  @override
  List<Object?> get props => [user];
}

final class BlockUserError extends BlockUserState {
  final String message;
  final String? errorCode;
  const BlockUserError(this.message, {this.errorCode});
  @override
  List<Object?> get props => [message, errorCode];
}
