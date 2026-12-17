import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_image_compress/flutter_image_compress.dart';

/// The pixels and quality a surface uploads at. This is the upload contract from the design: with no
/// server-side transforms, what the phone sends is what every screen downloads, so the phone resizes
/// and re-encodes before the upload starts and the size ceiling is never the thing that gets sent.
class DownscaleTarget {
  final int maxWidth;
  final int maxHeight;
  final int quality;
  const DownscaleTarget(this.maxWidth, this.maxHeight, this.quality);
}

/// Club logo: 512 px square, quality 82.
const clubLogoTarget = DownscaleTarget(512, 512, 82);

/// An account photo, player or staff: 512 px square, quality 80.
const avatarTarget = DownscaleTarget(512, 512, 80);

/// A club cover: 1600x900, quality 78.
const coverTarget = DownscaleTarget(1600, 900, 78);

/// A gallery image: 1600 px on the long edge, quality 78.
const galleryTarget = DownscaleTarget(1600, 1600, 78);

/// Re-encodes the picture at the target size as WebP. Re-encoding is also what strips the EXIF block,
/// so a photo of the pitch does not publish where the photographer lives.
Future<Uint8List> downscaleToWebp({required String path, required DownscaleTarget target}) async {
  final bytes = await FlutterImageCompress.compressWithFile(
    path,
    minWidth: target.maxWidth,
    minHeight: target.maxHeight,
    quality: target.quality,
    format: CompressFormat.webp,
    keepExif: false,
  );
  if (bytes == null) throw StateError('The picture could not be read.');
  return bytes;
}

/// The same contract for bytes already in memory. The walk seam uses it: an integration test cannot
/// drive the system photo picker, so the picture comes from a bundled asset instead of a file.
Future<Uint8List> downscaleBytesToWebp({required Uint8List bytes, required DownscaleTarget target}) async {
  final out = await FlutterImageCompress.compressWithList(
    bytes,
    minWidth: target.maxWidth,
    minHeight: target.maxHeight,
    quality: target.quality,
    format: CompressFormat.webp,
    keepExif: false,
  );
  return out;
}

/// The visible avatar is a square. A minimum width and height in the platform
/// compressor preserve aspect ratio; they do not enforce a square output.
Future<Uint8List> squareAvatarPng(Uint8List source) async {
  final edge = avatarTarget.maxWidth;
  final buffer = await ui.ImmutableBuffer.fromUint8List(source);
  final codec = await ui.instantiateImageCodecWithSize(buffer, getTargetSize: (width, height) {
    // Decode near the final crop size rather than expanding a whole phone photo.
    // Bound the long edge as well, including when the source is a panorama.
    final factor = math.min(1.0, math.min(edge / math.min(width, height), 4096 / math.max(width, height)));
    return ui.TargetImageSize(
      width: math.max(1, (width * factor).round()),
      height: math.max(1, (height * factor).round()),
    );
  });
  try {
    final frame = await codec.getNextFrame();
    final image = frame.image;
    try {
      final side = math.min(image.width, image.height).toDouble();
      final src = ui.Rect.fromLTWH((image.width - side) / 2, (image.height - side) / 2, side, side);
      final dst = ui.Rect.fromLTWH(0, 0, edge.toDouble(), edge.toDouble());
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawImageRect(image, src, dst, ui.Paint()..filterQuality = ui.FilterQuality.medium);
      final picture = recorder.endRecording();
      try {
        final square = await picture.toImage(edge, edge);
        try {
          final png = await square.toByteData(format: ui.ImageByteFormat.png);
          if (png == null) throw StateError('The cropped picture could not be encoded.');
          return Uint8List.sublistView(png);
        } finally {
          square.dispose();
        }
      } finally {
        picture.dispose();
      }
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

/// Encode the same centered square for the picker and the staging walk. Do not
/// submit an oversized object to the bucket if none of the encodes meet the goal.
Future<Uint8List> downscaleAvatarToWebp(Uint8List source) async {
  final square = await squareAvatarPng(source);
  for (final quality in [avatarTarget.quality, 72, 64, 56, 48, 40]) {
    final webp = await FlutterImageCompress.compressWithList(
      square,
      minWidth: avatarTarget.maxWidth,
      minHeight: avatarTarget.maxHeight,
      quality: quality,
      format: CompressFormat.webp,
      keepExif: false,
    );
    if (webp.isNotEmpty && webp.length < 120000) return webp;
  }
  throw StateError('The picture could not be encoded within the avatar size limit.');
}
