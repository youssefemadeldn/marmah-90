import 'dart:typed_data';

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
import '../../../../core/network/failure_messages.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';

/// The player's own photo. The same flow as everywhere else: pick, crop square, downscale to 512 px
/// WebP on the device, upload straight to the bucket, commit. Initials are the fallback, and the photo
/// is the player's own choice: there is no route that sets it for someone else.
class PlayerAvatarBlock extends StatefulWidget {
  final String initials;
  final String? initialAvatarUrl;
  const PlayerAvatarBlock({super.key, required this.initials, this.initialAvatarUrl});

  @override
  State<PlayerAvatarBlock> createState() => _PlayerAvatarBlockState();
}

class _PlayerAvatarBlockState extends State<PlayerAvatarBlock> {
  late String? _avatarUrl = widget.initialAvatarUrl;
  bool _uploading = false;
  double _progress = 0;
  String? _message;

  MediaApi get _api => MediaApi(getIt<ApiManager>());

  /// Walk builds only: the system picker cannot be driven by an integration test, so
  /// `--dart-define=WALK_PICKER_ASSET=assets/walk/walk-photo.png` runs the flow on a bundled picture.
  /// A build without the define has no seam, and a walk that uses it proves the plumbing, not the picker.
  static const String _walkPickerAsset = String.fromEnvironment('WALK_PICKER_ASSET');

  Future<void> _pick() async {
    final l10n = context.l10n;
    if (_walkPickerAsset.isNotEmpty) {
      final data = await rootBundle.load(_walkPickerAsset);
      await _uploadBytes(data.buffer.asUint8List());
      return;
    }
    try {
      // No separate crop screen in this app: image_cropper's Android module is compiled against an
      // older SDK than the player app's dependency graph allows, so the picker resizes to 512 and the
      // circle draws it with a cover fit. Recorded as a deviation in the phase plan.
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 95,
      );
      if (picked == null) return;
      await _upload(picked.path);
    } catch (_) {
      if (mounted) setState(() => _message = l10n.profilePhotoFailed);
    }
  }

  Future<void> _upload(String path) async {
    final Uint8List bytes = await downscaleToWebp(path: path, target: avatarTarget);
    await _uploadBytes(bytes);
  }

  Future<void> _uploadBytes(Uint8List raw) async {
    final l10n = context.l10n;
    setState(() {
      _uploading = true;
      _progress = 0;
      _message = null;
    });
    try {
      final Uint8List bytes = await downscaleBytesToWebp(bytes: raw, target: avatarTarget);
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
        if (mounted) setState(() { _uploading = false; _message = url ?? l10n.profilePhotoFailed; });
        return;
      }
      if (mounted) setState(() { _avatarUrl = url; _uploading = false; _progress = 1; });
    } catch (_) {
      if (mounted) setState(() { _uploading = false; _message = l10n.profilePhotoFailed; });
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
                width: 96.r,
                height: 96.r,
                child: photo == null || photo.isEmpty
                    ? Container(
                        color: AppColors.primaryContainer,
                        alignment: Alignment.center,
                        child: Text(
                          widget.initials,
                          style: AppTextStyles.headlineMedium.copyWith(color: AppColors.onPrimaryContainer),
                        ),
                      )
                    : Image.network(
                        photo,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          color: AppColors.primaryContainer,
                          alignment: Alignment.center,
                          child: Text(widget.initials, style: AppTextStyles.headlineMedium),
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
                  child: CircularProgressIndicator(key: ProfileKeys.avatarProgress, value: _progress),
                ),
              )
            else
              Padding(
                padding: EdgeInsetsDirectional.only(end: AppSpacing.s4, bottom: AppSpacing.s4),
                child: IconButton.filledTonal(
                  key: ProfileKeys.avatarButton,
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
