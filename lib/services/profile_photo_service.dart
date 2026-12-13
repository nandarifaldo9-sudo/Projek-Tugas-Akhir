import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:path_provider/path_provider.dart';

/// Centre crop matching the camera's BoxFit.cover square preview.
Future<File> squareProfilePhoto(String path) async {
  final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
  final frame = await codec.getNextFrame();
  codec.dispose();
  final source = frame.image;
  final side = math.min(source.width, source.height).toDouble();
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawImageRect(
    source,
    ui.Rect.fromLTWH(
      (source.width - side) / 2,
      (source.height - side) / 2,
      side,
      side,
    ),
    const ui.Rect.fromLTWH(0, 0, 512, 512),
    ui.Paint()..filterQuality = ui.FilterQuality.high,
  );
  final picture = recorder.endRecording();
  final output = await picture.toImage(512, 512);
  final bytes = await output.toByteData(format: ui.ImageByteFormat.png);
  source.dispose();
  picture.dispose();
  output.dispose();
  if (bytes == null) throw const FormatException('Cannot encode profile photo');
  final directory = await getTemporaryDirectory();
  final file = File(
    '${directory.path}/flowly_portrait_${DateTime.now().microsecondsSinceEpoch}.png',
  );
  return file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
}
