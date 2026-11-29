import 'package:equatable/equatable.dart';

sealed class SettingsSaveState extends Equatable {
  const SettingsSaveState();
  @override
  List<Object?> get props => const [];
}

final class SettingsSaveInitial extends SettingsSaveState {
  const SettingsSaveInitial();
}

final class SettingsSaveLoading extends SettingsSaveState {
  const SettingsSaveLoading();
}

final class SettingsSaveSuccess extends SettingsSaveState {
  const SettingsSaveSuccess();
}

final class SettingsSaveError extends SettingsSaveState {
  final String message;
  final String? errorCode;
  const SettingsSaveError(this.message, {this.errorCode});
  @override
  List<Object?> get props => [message, errorCode];
}
