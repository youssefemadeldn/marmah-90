import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:player_app/core/media/downscale.dart';

Future<Uint8List> sourcePng({required bool portrait}) async {
  final width = portrait ? 512 : 1024;
  final height = portrait ? 1024 : 512;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawColor(const ui.Color(0xffff0000), ui.BlendMode.src);
  final center = ui.Rect.fromLTWH(portrait ? 0 : 256, portrait ? 256 : 0, 512, 512);
  canvas.drawRect(center, ui.Paint()..color = const ui.Color(0xff00ff00));
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  try {
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    return Uint8List.sublistView(bytes);
  } finally {
    image.dispose();
    picture.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final portrait in [false, true]) {
    test('avatar center-crops a ${portrait ? 'portrait' : 'landscape'} source to 512x512', () async {
      final png = await squareAvatarPng(await sourcePng(portrait: portrait));
      final codec = await ui.instantiateImageCodec(png);
      final image = (await codec.getNextFrame()).image;
      try {
        expect((image.width, image.height), (512, 512));
        final pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        for (final (x, y) in [(10, 10), (256, 256), (500, 500)]) {
          expect(pixels.getUint32(4 * (y * 512 + x)), 0x00ff00ff);
        }
      } finally {
        image.dispose();
        codec.dispose();
      }
    });
  }
}
