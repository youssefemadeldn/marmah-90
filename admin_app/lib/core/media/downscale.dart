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

/// A number that is the same for one run id and different for the next. The walk seam stamps it into the
/// picture so a later run cannot upload the same bytes as an earlier one.
int nonceFromRunId(String runId) {
  var hash = 7;
  for (final unit in runId.codeUnits) {
    hash = (hash * 31 + unit) % 1000003;
  }
  return hash;
}

/// The same picture with a few pixels in its top-left corner carrying [nonce].
///
/// The walk seam needs this. An upload's key is the hash of the bytes, so two runs that upload the same
/// picture land on the same object and the second run's adds are no-ops - which is what made the gallery walk
/// pass while changing nothing. Varying the encode quality was the first attempt and it collided about one run
/// in twenty (run 50013669024 uploaded bytes a removed row already held and the commit broke the unique key).
/// A stamped nonce makes the bytes differ by construction, so no run can repeat another's picture by accident.
///
/// The stamp is a four-pixel strip, one channel of [nonce] per pixel, drawn over the corner of the downscaled
/// picture. It survives the WebP encode, and it is invisible at any size a person sees.
Future<Uint8List> stampNonce({
  required Uint8List bytes,
  required int nonce,
  required DownscaleTarget target,
}) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  final picture = frame.image;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawImage(picture, ui.Offset.zero, ui.Paint());
  for (var i = 0; i < 4; i++) {
    final shift = i * 5;
    final red = ((nonce >> shift) & 0x1F) * 8;
    final green = (nonce >> (shift + 1)) & 0xFF;
    final blue = (nonce >> (shift + 2)) & 0xFF;
    canvas.drawRect(
      ui.Rect.fromLTWH(i * 2.0, 0, 2, 2),
      // The colour is image data stamped into the uploaded bytes, not a theme colour.
      ui.Paint()..color = ui.Color.fromARGB(255, red % 256, green % 256, blue % 256), // non-ui-colour
    );
  }
  final stamped = await recorder.endRecording().toImage(picture.width, picture.height);
  final png = await stamped.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  stamped.dispose();
  final out = await FlutterImageCompress.compressWithList(
    png!.buffer.asUint8List(),
    minWidth: target.maxWidth,
    minHeight: target.maxHeight,
    quality: target.quality,
    format: CompressFormat.webp,
    keepExif: false,
  );
  return out;
}
