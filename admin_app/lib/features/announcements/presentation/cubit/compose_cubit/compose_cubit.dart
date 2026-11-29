import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../../core/network/failure_messages.dart' as core;
import '../../../domain/entities/announcement.dart';
import '../../../domain/repositories/announcements_repository.dart';
import 'compose_state.dart';

@injectable
class ComposeCubit extends Cubit<ComposeState> {
  final AnnouncementsRepository _repository;
  ComposeCubit(this._repository) : super(const ComposeInitial());

  Future<void> preview(String audience) async {
    if (state is ComposeBusy) return;
    emit(const ComposeBusy());
    final result = await _repository.preview(audience);
    result.fold(
      (failure) => emit(ComposeError(core.failureToMessage(failure))),
      (preview) => emit(ComposePreviewed(preview)),
    );
  }

  Future<void> send(AnnouncementDraft draft) async {
    if (state is ComposeBusy) return;
    emit(const ComposeBusy());
    final result = await _repository.create(draft);
    result.fold(
      (failure) => emit(ComposeError(core.failureToMessage(failure))),
      (announcement) => emit(ComposeSent(announcement)),
    );
  }

  /// Back to the form after the confirm dialog is dismissed.
  void reset() => emit(const ComposeInitial());
}
