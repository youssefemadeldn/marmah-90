import 'dart:typed_data';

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
