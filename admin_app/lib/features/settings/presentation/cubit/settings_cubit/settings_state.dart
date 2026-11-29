import 'package:equatable/equatable.dart';

import '../../../domain/entities/pitch_settings.dart';

sealed class SettingsState extends Equatable {
  const SettingsState();
  @override
  List<Object?> get props => const [];
}

final class SettingsInitial extends SettingsState {
  const SettingsInitial();
}

final class SettingsLoading extends SettingsState {
  const SettingsLoading();
}

final class SettingsLoaded extends SettingsState {
  final PitchSettings settings;
  const SettingsLoaded(this.settings);
  @override
  List<Object?> get props => [settings];
}

final class SettingsError extends SettingsState {
  final String message;
  final String? errorCode;
  const SettingsError(this.message, {this.errorCode});
  @override
  List<Object?> get props => [message, errorCode];
}
