import 'package:equatable/equatable.dart';

import '../../../domain/entities/announcement.dart';

sealed class ComposeState extends Equatable {
  const ComposeState();
  @override
  List<Object?> get props => const [];
}

final class ComposeInitial extends ComposeState {
  const ComposeInitial();
}

final class ComposeBusy extends ComposeState {
  const ComposeBusy();
}

/// The recipient count is ready. The screen asks the admin to confirm.
final class ComposePreviewed extends ComposeState {
  final AudiencePreview preview;
  const ComposePreviewed(this.preview);
  @override
  List<Object?> get props => [preview];
}

final class ComposeSent extends ComposeState {
  final Announcement announcement;
  const ComposeSent(this.announcement);
  @override
  List<Object?> get props => [announcement];
}

final class ComposeError extends ComposeState {
  final String message;
  const ComposeError(this.message);
  @override
  List<Object?> get props => [message];
}
