import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../../core/network/failure_messages.dart' as core;
import '../../../domain/entities/profile.dart';
import '../../../domain/repositories/profile_repository.dart';

enum ProfileStatus { loading, loaded, saving, saved, error, loggedOut }

class ProfileState extends Equatable {
  final ProfileStatus status;
  final Profile? profile;
  final String? message;
  const ProfileState({this.status = ProfileStatus.loading, this.profile, this.message});

  @override
  List<Object?> get props => [status, profile, message];
}

@injectable
class ProfileCubit extends Cubit<ProfileState> {
  final ProfileRepository _repository;
  ProfileCubit(this._repository) : super(const ProfileState());

  Future<void> load() async {
    emit(const ProfileState());
    final result = await _repository.get();
    result.fold(
      (f) => emit(ProfileState(status: ProfileStatus.error, message: core.failureToMessage(f))),
      (p) => emit(ProfileState(status: ProfileStatus.loaded, profile: p)),
    );
  }

  Future<void> save({required String fullName, required String phone, String? nickname, required String language}) async {
    final current = state.profile;
    emit(ProfileState(status: ProfileStatus.saving, profile: current));
    final result = await _repository.update(fullName: fullName, phone: phone, nickname: nickname, language: language);
    result.fold(
      (f) => emit(ProfileState(status: ProfileStatus.loaded, profile: current, message: core.failureToMessage(f))),
      (p) => emit(ProfileState(status: ProfileStatus.saved, profile: p)),
    );
  }

  /// Persists the language choice on the server; the UI locale is switched by the caller.
  Future<void> saveLanguage(String language) async {
    final p = state.profile;
    if (p == null) return;
    await _repository.update(fullName: p.fullName, phone: p.phone, nickname: p.nickname, language: language);
  }

  /// Deletes the account. On success the session is gone, so the screen signs out.
  Future<void> deleteAccount() async {
    final current = state.profile;
    emit(ProfileState(status: ProfileStatus.saving, profile: current));
    final result = await _repository.deleteAccount();
    result.fold(
      (f) => emit(ProfileState(status: ProfileStatus.loaded, profile: current, message: core.failureToMessage(f))),
      (_) => emit(const ProfileState(status: ProfileStatus.loggedOut)),
    );
  }

  Future<void> logout() async {
    await _repository.logout();
    emit(const ProfileState(status: ProfileStatus.loggedOut));
  }
}
