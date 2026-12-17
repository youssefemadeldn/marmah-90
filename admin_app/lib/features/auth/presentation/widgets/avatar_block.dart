import 'dart:typed_data';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_cropper/image_cropper.dart';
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
import '../../../../core/network/failure_messages.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';

/// The signed-in staff account's own photo. Same flow as the club logo, at the photo's size: pick,
/// crop square, downscale to 512 px WebP on the device, upload straight to the bucket, commit.
/// Initials stay the fallback, which is what the app drew before this existed.
class AvatarBlock extends StatefulWidget {
  final String initials;
  final String? initialAvatarUrl;
  const AvatarBlock({super.key, required this.initials, this.initialAvatarUrl});

  @override
  State<AvatarBlock> createState() => _AvatarBlockState();
}

class _AvatarBlockState extends State<AvatarBlock> {
  /// Walk builds only: `--dart-define=WALK_PICKER_ASSET=...` replaces the system picker and the cropper with
  /// a bundled picture, because neither is inside the Flutter tree and a walk cannot drive them. The button
  /// and the upload are real, so a walk proves the plumbing and the screen, never the picker itself.
  static const String _walkPickerAsset = String.fromEnvironment('WALK_PICKER_ASSET');

  /// The same per-run nonce the gallery uses: the upload key is the hash of the bytes, so a repeat run has to
  /// send different bytes or it lands on the picture it already uploaded.
  static const String _walkRunNonce = String.fromEnvironment('WALK_RUN_NONCE');

  late String? _avatarUrl = widget.initialAvatarUrl;
  bool _uploading = false;
  double _progress = 0;
  String? _message;

  MediaApi get _api => MediaApi(getIt<ApiManager>());

  @override
  void initState() {
    super.initState();
    // The stored profile is not on the token, so the current photo is read once from /me.
    _load();
  }

  Future<void> _load() async {
    // A host that has not wired the network stack (a widget test) still renders initials.
    try {
      final result = await _api.myProfile();
      result.fold((_) {}, (profile) {
        if (mounted && profile.avatarUrl != null) setState(() => _avatarUrl = profile.avatarUrl);
      });
    } catch (_) {
      return;
    }
  }

  Future<void> _pick() async {
    final l10n = context.l10n;
    if (_walkPickerAsset.isNotEmpty) {
      // The bundled picture goes through the same downscale and the same presign, upload and commit as a
      // picked one; only the picking is stubbed.
      final data = await rootBundle.load(_walkPickerAsset);
      final downscaled = await downscaleBytesToWebp(bytes: data.buffer.asUint8List(), target: avatarTarget);
      final bytes = await stampNonce(bytes: downscaled, nonce: nonceFromRunId(_walkRunNonce), target: avatarTarget);
      await _uploadBytes(bytes);
      return;
    }
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      final cropped = await ImageCropper().cropImage(
        sourcePath: picked.path,
        aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: l10n.accountPhotoTitle,
            lockAspectRatio: true,
            aspectRatioPresets: [CropAspectRatioPreset.square],
          ),
          IOSUiSettings(title: l10n.accountPhotoTitle, aspectRatioLockEnabled: true),
        ],
      );
      if (cropped == null) return;
      await _upload(cropped.path);
    } catch (_) {
      if (mounted) setState(() => _message = l10n.accountPhotoFailed);
    }
  }

  Future<void> _upload(String path) async {
    final Uint8List bytes;
    try {
      bytes = await downscaleToWebp(path: path, target: avatarTarget);
    } catch (_) {
      if (mounted) setState(() => _message = context.l10n.accountPhotoFailed);
      return;
    }
    await _uploadBytes(bytes);
  }

  Future<void> _uploadBytes(Uint8List bytes) async {
    final l10n = context.l10n;
    setState(() {
      _uploading = true;
      _progress = 0;
      _message = null;
    });
    try {
      final ticket = await _api.presignAvatar(
        contentType: 'image/webp',
        bytes: bytes.length,
        sha256: MediaApi.sha256Of(bytes),
      );
      final ticketError = ticket.fold<String?>((f) => failureToMessage(f), (_) => null);
      if (ticketError != null) {
        if (mounted) setState(() { _uploading = false; _message = ticketError; });
        return;
      }
      final upload = ticket.getOrElse(() => throw StateError('no ticket'));
      await _api.putToBucket(
        uploadUrl: upload.uploadUrl,
        bytes: bytes,
        contentType: 'image/webp',
        cancelToken: CancelToken(),
        onProgress: (sent, total) {
          if (mounted && total > 0) setState(() => _progress = sent / total);
        },
      );
      final committed = await _api.commitAvatar(upload.key);
      final url = committed.fold<String?>((f) => failureToMessage(f), (a) => a.url);
      if (url == null || committed.isLeft()) {
        if (mounted) setState(() { _uploading = false; _message = url ?? l10n.accountPhotoFailed; });
        return;
      }
      if (mounted) setState(() { _avatarUrl = url; _uploading = false; _progress = 1; });
    } catch (_) {
      if (mounted) setState(() { _uploading = false; _message = l10n.accountPhotoFailed; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final photo = absoluteMediaUrl(_avatarUrl);
    return Column(
      children: [
        Stack(
          alignment: AlignmentDirectional.bottomEnd,
          children: [
            ClipOval(
              child: SizedBox(
                width: 80.r,
                height: 80.r,
                child: photo == null || photo.isEmpty
                    ? Container(
                        color: AppColors.primaryContainer,
                        alignment: Alignment.center,
                        child: Text(
                          widget.initials,
                          key: AccountKeys.avatarInitials,
                          style: AppTextStyles.headlineMedium.copyWith(color: AppColors.onPrimaryContainer),
                        ),
                      )
                    : Image.network(
                        photo,
                        key: AccountKeys.avatarPhoto,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          color: AppColors.primaryContainer,
                          alignment: Alignment.center,
                          child: Text(widget.initials, key: AccountKeys.avatarInitials, style: AppTextStyles.headlineMedium),
                        ),
                      ),
              ),
            ),
            if (_uploading)
              Padding(
                padding: EdgeInsetsDirectional.only(end: AppSpacing.s8, bottom: AppSpacing.s8),
                child: SizedBox(
                  width: 20.r,
                  height: 20.r,
                  child: CircularProgressIndicator(key: AccountKeys.avatarProgress, value: _progress),
                ),
              )
            else
              Padding(
                padding: EdgeInsetsDirectional.only(end: AppSpacing.s4, bottom: AppSpacing.s4),
                child: IconButton.filledTonal(
                  key: AccountKeys.avatarUploadButton,
                  onPressed: _pick,
                  iconSize: 16.r,
                  icon: const Icon(Icons.photo_camera_outlined),
                ),
              ),
          ],
        ),
        if (_message != null) ...[
          SizedBox(height: AppSpacing.v8),
          Text(_message!, style: AppTextStyles.bodySmall.copyWith(color: AppColors.error)),
        ],
      ],
    );
  }
}
