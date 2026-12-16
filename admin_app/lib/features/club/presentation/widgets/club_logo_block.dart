import 'dart:typed_data';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/spacing_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/helpers/media_helper.dart';
import '../../../../core/keys.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/media/club_logo_controller.dart';
import '../../../../core/media/downscale.dart';
import '../../../../core/media/media_api.dart';
import '../../../../core/network/api_manager.dart';
import '../../../../core/network/failure_messages.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/brand_logo.dart';

/// The club's logo, and the first upload surface in either app: pick, crop square, a real progress
/// bar, and a retry that does not make the admin pick again. The picture is downscaled on the device
/// before it leaves, which is the upload contract: with no server-side transforms, what is sent is
/// what every screen downloads.
class ClubLogoBlock extends StatefulWidget {
  final String? initialLogoUrl;
  final ClubLogoController? controller;
  const ClubLogoBlock({super.key, this.initialLogoUrl, this.controller});

  @override
  State<ClubLogoBlock> createState() => _ClubLogoBlockState();
}

enum _Stage { idle, picking, uploading, failed }

class _ClubLogoBlockState extends State<ClubLogoBlock> {
  late final ClubLogoController _controller = widget.controller ?? clubLogoController;
  late String? _logoUrl = widget.initialLogoUrl;
  _Stage _stage = _Stage.idle;
  double _progress = 0;
  String? _message;

  /// Resolved on demand, so pumping this widget in a test needs no network stack.
  MediaApi get _api => MediaApi(getIt<ApiManager>());

  /// Walk builds only. The system photo picker is outside the Flutter tree, so an integration test
  /// cannot tap it; with `--dart-define=WALK_PICKER_ASSET=assets/walk/walk-photo.png` the flow runs on a
  /// bundled picture instead. A build without the define has no seam at all, and a walk that uses it
  /// proves the plumbing, never the picker.
  static const String _walkPickerAsset = String.fromEnvironment('WALK_PICKER_ASSET');

  Future<void> _choose() async {
    final l10n = context.l10n;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: ClubMediaKeys.logoPickCamera,
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(l10n.clubLogoCamera),
              onTap: () => Navigator.of(sheet).pop(ImageSource.camera),
            ),
            ListTile(
              key: ClubMediaKeys.logoPickLibrary,
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(l10n.clubLogoLibrary),
              onTap: () => Navigator.of(sheet).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source != null) await _start(source);
  }

  Future<void> _start(ImageSource source) async {
    final l10n = context.l10n;
    setState(() {
      _stage = _Stage.picking;
      _message = null;
    });
    // Walk builds only, and only behind the sheet: the sheet above is the real screen and a walk drives
    // it; what is stubbed is the system picker, which no integration test can tap. With the define set,
    // tapping either source uploads the bundled picture instead of opening the camera or the library.
    if (_walkPickerAsset.isNotEmpty) {
      try {
        final data = await rootBundle.load(_walkPickerAsset);
        await _uploadBytes(data.buffer.asUint8List());
      } catch (_) {
        if (mounted) {
          setState(() {
            _stage = _Stage.failed;
            _message = l10n.clubLogoFailed;
          });
        }
      }
      return;
    }
    try {
      final picked = await ImagePicker().pickImage(source: source);
      if (picked == null) {
        if (mounted) setState(() => _stage = _Stage.idle);
        return;
      }
      final cropped = await ImageCropper().cropImage(
        sourcePath: picked.path,
        aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: l10n.clubLogoTitle,
            lockAspectRatio: true,
            aspectRatioPresets: [CropAspectRatioPreset.square],
          ),
          IOSUiSettings(
            title: l10n.clubLogoTitle,
            aspectRatioLockEnabled: true,
            resetAspectRatioEnabled: false,
          ),
        ],
      );
      if (cropped == null) {
        if (mounted) setState(() => _stage = _Stage.idle);
        return;
      }
      await _upload(cropped.path);
    } catch (_) {
      if (mounted) {
        setState(() {
          _stage = _Stage.failed;
          _message = l10n.clubLogoFailed;
        });
      }
    }
  }

  Future<void> _upload(String path) async {
    final Uint8List bytes = await downscaleToWebp(path: path, target: clubLogoTarget);
    await _uploadBytes(bytes);
  }

  Future<void> _uploadBytes(Uint8List raw) async {
    final l10n = context.l10n;
    setState(() {
      _stage = _Stage.uploading;
      _progress = 0;
    });
    try {
      final Uint8List bytes = await downscaleBytesToWebp(bytes: raw, target: clubLogoTarget);

      final ticket = await _api.presignClubLogo(
        contentType: 'image/webp',
        bytes: bytes.length,
        sha256: MediaApi.sha256Of(bytes),
      );
      final ticketError = ticket.fold<String?>((f) => failureToMessage(f), (_) => null);
      if (ticketError != null) {
        if (mounted) {
          setState(() {
            _stage = _Stage.failed;
            _message = ticketError;
          });
        }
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

      final committed = await _api.commitClubLogo(upload.key);
      final url = committed.fold<String?>((f) => failureToMessage(f), (a) => a.url);
      if (url == null || committed.isLeft()) {
        if (mounted) {
          setState(() {
            _stage = _Stage.failed;
            _message = url ?? l10n.clubLogoFailed;
          });
        }
        return;
      }
      _controller.set(url);
      if (mounted) {
        setState(() {
          _logoUrl = url;
          _stage = _Stage.idle;
          _progress = 1;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _stage = _Stage.failed;
          _message = l10n.clubLogoFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final logo = absoluteMediaUrl(_logoUrl);
    final busy = _stage == _Stage.uploading || _stage == _Stage.picking;
    return Container(
      width: double.infinity,
      padding: EdgeInsetsDirectional.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.clubLogoTitle, style: AppTextStyles.labelLarge),
          SizedBox(height: AppSpacing.v12),
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12.r),
                child: logo == null || logo.isEmpty
                    ? const BrandTile(size: 56, scaled: true)
                    : Image.network(
                        logo,
                        width: 56.w,
                        height: 56.w,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const BrandTile(size: 56, scaled: true),
                      ),
              ),
              SizedBox(width: AppSpacing.s16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (busy)
                      LinearProgressIndicator(
                        key: ClubMediaKeys.logoProgress,
                        value: _stage == _Stage.uploading ? _progress : null,
                      )
                    else
                      FilledButton.icon(
                        key: ClubMediaKeys.logoUploadButton,
                        onPressed: _choose,
                        icon: const Icon(Icons.upload_outlined, size: 18),
                        label: Text(l10n.clubLogoUpload),
                      ),
                    if (_stage == _Stage.failed) ...[
                      SizedBox(height: AppSpacing.v8),
                      Text(
                        _message ?? l10n.clubLogoFailed,
                        style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
                      ),
                      SizedBox(height: AppSpacing.v8),
                      TextButton.icon(
                        key: ClubMediaKeys.logoRetry,
                        onPressed: _choose,
                        icon: const Icon(Icons.refresh, size: 18),
                        label: Text(l10n.clubLogoRetry),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
