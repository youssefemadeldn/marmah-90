import 'dart:typed_data';

import 'package:dartz/dartz.dart' show Either;
import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/spacing_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/helpers/media_helper.dart';
import '../../../../core/keys.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/media/downscale.dart';
import '../../../../core/media/media_api.dart';
import '../../../../core/network/api_manager.dart';
import '../../../../core/network/failure.dart';
import '../../../../core/network/failure_messages.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';

/// The club's cover and gallery: the two pictures the admin app owns besides the logo.
///
/// Same rules as the logo block, because they are the same contract: the picture is downscaled on the
/// device before it leaves, the phone uploads straight to the bucket with a ticket, and the API commits
/// what actually landed. The count under the grid is the server's answer, not a local tally, because the
/// twelve-image cap is the server's to enforce.
///
/// Walk builds only: with `--dart-define=WALK_PICKER_ASSET=...` the system picker is replaced by a
/// bundled picture, so a walk can drive the whole chain. The sheet itself is real UI and stays.
class ClubPicturesBlock extends StatefulWidget {
  const ClubPicturesBlock({super.key});

  @override
  State<ClubPicturesBlock> createState() => _ClubPicturesBlockState();
}

enum _Stage { idle, working, failed }

class _ClubPicturesBlockState extends State<ClubPicturesBlock> {
  static const String _walkPickerAsset = String.fromEnvironment('WALK_PICKER_ASSET');

  /// The walk build's run nonce, set from the workflow's run id. The upload key carries the hash of the
  /// bytes, so a later run uploading the same three pictures lands on the same three objects and its adds
  /// are no-ops - run 49897091154 saw the count sit at 3 through all three adds. The nonce moves the encode
  /// by a few quality points, which is invisible on a 1600px picture and deterministic for a given run, so
  /// every run uploads three new objects.
  static const String _walkRunNonce = String.fromEnvironment('WALK_RUN_NONCE');

  /// The gallery's pictures on a walk build. Three distinct files, in a fixed order, so each add is a
  /// new object with a new hash and the walk can assert three different pictures are drawn - one picture
  /// uploaded three times is the same object and the same row, which would prove nothing.
  static const List<String> _walkGalleryAssets = [
    'assets/walk/walk-photo-1.png',
    'assets/walk/walk-photo-2.png',
    'assets/walk/walk-photo-3.png',
  ];
  int _walkGalleryIndex = 0;

  MediaApi get _api => MediaApi(getIt<ApiManager>());

  String? _coverUrl;
  List<ClubPicture> _gallery = const [];
  _Stage _stage = _Stage.idle;
  double _progress = 0;
  String? _message;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    late final Either<Failure, ClubPictures> result;
    try {
      result = await _api.clubPictures();
    } catch (_) {
      // No API to reach - a widget test, or a screen pumped before the app is wired. The block draws
      // empty rather than throwing out of initState, which would take the whole screen with it.
      if (mounted) setState(() => _loaded = true);
      return;
    }
    if (!mounted) return;
    result.fold(
      (failure) => setState(() => _loaded = true),
      (pictures) => setState(() {
        _coverUrl = pictures.coverUrl;
        _gallery = pictures.gallery;
        _loaded = true;
      }),
    );
  }

  /// The picker, with the walk seam behind it: the sheet and the button are real, only the system picker
  /// is replaced on a walk build.
  Future<Uint8List?> _pick(DownscaleTarget target, {String? asset}) async {
    if (_walkPickerAsset.isNotEmpty) {
      final data = await rootBundle.load(asset ?? _walkPickerAsset);
      return downscaleBytesToWebp(bytes: data.buffer.asUint8List(), target: _walkTarget(target));
    }
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: target.maxWidth.toDouble(),
      maxHeight: target.maxHeight.toDouble(),
      imageQuality: 92,
    );
    if (picked == null) return null;
    return downscaleToWebp(path: picked.path, target: target);
  }

  /// The seam's own target for this run: the real one, with the quality moved by the run nonce so the bytes
  /// differ from the last run's. Empty nonce (a hand-built APK) leaves the contract untouched.
  DownscaleTarget _walkTarget(DownscaleTarget target) {
    if (_walkRunNonce.isEmpty) return target;
    var hash = 0;
    for (final unit in _walkRunNonce.codeUnits) {
      hash = (hash * 31 + unit) % 1009;
    }
    return DownscaleTarget(target.maxWidth, target.maxHeight, 60 + hash % 20);
  }

  Future<void> _upload({
    required Future<Either<Failure, MediaUploadTicket>> Function(String sha256, int bytes) presign,
    required Future<Either<Failure, MediaAsset>> Function(String key) commit,
    required DownscaleTarget target,
    String? asset,
  }) async {
    setState(() {
      _stage = _Stage.working;
      _progress = 0;
      _message = null;
    });
    try {
      final bytes = await _pick(target, asset: asset);
      if (bytes == null) {
        if (mounted) setState(() => _stage = _Stage.idle);
        return;
      }
      final ticket = await presign(MediaApi.sha256Of(bytes), bytes.length);
      final ticketFailure = ticket.fold<String?>((f) => failureToMessage(f), (_) => null);
      if (ticketFailure != null) {
        if (mounted) setState(() { _stage = _Stage.failed; _message = ticketFailure; });
        return;
      }
      final issued = ticket.getOrElse(() => throw StateError('no ticket'));
      await _api.putToBucket(
        uploadUrl: issued.uploadUrl,
        bytes: bytes,
        contentType: 'image/webp',
        cancelToken: CancelToken(),
        onProgress: (sent, total) {
          if (mounted && total > 0) setState(() => _progress = sent / total);
        },
      );
      final committed = await commit(issued.key);
      final url = committed.fold<String?>((f) => failureToMessage(f), (a) => a.url);
      if (url == null || committed.isLeft()) {
        if (mounted) setState(() { _stage = _Stage.failed; _message = url; });
        return;
      }
      if (mounted) setState(() => _stage = _Stage.idle);
      await _load();
    } catch (_) {
      if (mounted) {
        setState(() {
          _stage = _Stage.failed;
          _message = context.l10n.clubGalleryFailed;
        });
      }
    }
  }

  Future<void> _addCover() => _upload(
        presign: (sha256, bytes) => _api.presignClubCover(contentType: 'image/webp', bytes: bytes, sha256: sha256),
        commit: _api.commitClubCover,
        target: coverTarget,
      );

  Future<void> _addGalleryImage() {
    // On a walk build each add takes the next of the three pictures; on a real build there is no asset
    // and the picker decides.
    final asset = _walkPickerAsset.isEmpty
        ? null
        : _walkGalleryAssets[_walkGalleryIndex++ % _walkGalleryAssets.length];
    return _upload(
      presign: (sha256, bytes) => _api.presignClubGalleryImage(contentType: 'image/webp', bytes: bytes, sha256: sha256),
      commit: _api.commitClubGalleryImage,
      target: galleryTarget,
      asset: asset,
    );
  }

  Future<void> _removeCover() async {
    final result = await _api.removeClubCover();
    if (!mounted) return;
    result.fold((failure) => setState(() => _message = failureToMessage(failure)), (_) async => _load());
  }

  Future<void> _removeGalleryImage(ClubPicture picture) async {
    final result = await _api.removeClubGalleryImage(picture.id);
    if (!mounted) return;
    result.fold((failure) => setState(() => _message = failureToMessage(failure)), (_) async => _load());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!_loaded) {
      return Padding(
        padding: EdgeInsetsDirectional.symmetric(vertical: AppSpacing.v12),
        child: Center(child: SizedBox(width: 20.r, height: 20.r, child: const CircularProgressIndicator())),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Section(
          title: l10n.clubCoverTitle,
          trailing: _coverUrl == null
              ? null
              : TextButton(
                  key: ClubMediaKeys.coverRemoveButton,
                  onPressed: _stage == _Stage.working ? null : _removeCover,
                  child: Text(l10n.clubCoverRemove, style: AppTextStyles.labelSmall.copyWith(color: AppColors.error)),
                ),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12.r),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_coverUrl == null)
                    Container(
                      color: AppColors.primaryContainer,
                      alignment: Alignment.center,
                      child: Icon(Icons.photo_size_select_actual_outlined, size: 28.r, color: AppColors.onPrimaryContainer),
                    )
                  else
                    Image.network(absoluteMediaUrl(_coverUrl) ?? '', fit: BoxFit.cover),
                  if (_stage == _Stage.working)
                    ColoredBox(
                      color: AppColors.shadow.withValues(alpha: 0.45),
                      child: Center(
                        child: SizedBox(
                          width: 28.r,
                          height: 28.r,
                          child: CircularProgressIndicator(key: ClubMediaKeys.coverProgress, value: _progress),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          action: FilledButton.tonalIcon(
            key: ClubMediaKeys.coverUploadButton,
            onPressed: _stage == _Stage.working ? null : _addCover,
            icon: Icon(Icons.upload_outlined, size: 16.r),
            label: Text(l10n.clubCoverUpload),
          ),
        ),
        SizedBox(height: AppSpacing.v16),
        _Section(
          title: l10n.clubGalleryTitle,
          trailing: Text(
            l10n.clubGalleryCount.replaceAll('{n}', '${_gallery.length}').replaceAll('{max}', '12'),
            key: ClubMediaKeys.galleryCount,
            style: AppTextStyles.labelSmall,
          ),
          child: Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: [
              for (final picture in _gallery)
                SizedBox(
                  width: 88.r,
                  height: 88.r,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        key: ClubMediaKeys.galleryTile,
                        borderRadius: BorderRadius.circular(10.r),
                        child: Image.network(absoluteMediaUrl(picture.url) ?? '', fit: BoxFit.cover),
                      ),
                      PositionedDirectional(
                        top: 2,
                        end: 2,
                        child: IconButton.filledTonal(
                          key: ClubMediaKeys.galleryRemoveButton,
                          iconSize: 14.r,
                          visualDensity: VisualDensity.compact,
                          onPressed: _stage == _Stage.working ? null : () => _removeGalleryImage(picture),
                          icon: const Icon(Icons.close),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          action: FilledButton.tonalIcon(
            key: ClubMediaKeys.galleryAddButton,
            onPressed: _stage == _Stage.working ? null : _addGalleryImage,
            icon: Icon(Icons.add_photo_alternate_outlined, size: 16.r),
            label: Text(l10n.clubGalleryAdd),
          ),
        ),
        if (_message != null) ...[
          SizedBox(height: AppSpacing.v8),
          Text(_message!, style: AppTextStyles.labelSmall.copyWith(color: AppColors.error)),
        ],
      ],
    );
  }
}

/// One titled block with an optional action under it, so the cover and the gallery read the same way.
class _Section extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final Widget child;
  final Widget? action;

  const _Section({required this.title, required this.child, this.trailing, this.action});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsetsDirectional.all(AppSpacing.s12),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: AppTextStyles.labelLarge)),
              if (trailing != null) trailing!,
            ],
          ),
          SizedBox(height: AppSpacing.v8),
          child,
          if (action != null) ...[
            SizedBox(height: AppSpacing.v12),
            Align(alignment: AlignmentDirectional.centerEnd, child: action!),
          ],
        ],
      ),
    );
  }
}
