import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// JPEG 85 da qayta saqlab, piksel farqini rangli xaritaga aylantiradi.
Uint8List? _build(Uint8List bytes) {
  var source = img.decodeImage(bytes);
  if (source == null) return null;
  source = img.bakeOrientation(source);
  if (source.width > 512 || source.height > 512) {
    source = source.width >= source.height
        ? img.copyResize(source, width: 512)
        : img.copyResize(source, height: 512);
  }
  final resaved = img.decodeJpg(img.encodeJpg(source, quality: 85))!;
  final diffs = Float32List(source.width * source.height);
  var max = 1.0;
  for (var y = 0; y < source.height; y++) {
    for (var x = 0; x < source.width; x++) {
      final a = source.getPixel(x, y), b = resaved.getPixel(x, y);
      final d = ((a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs()) / 3;
      diffs[y * source.width + x] = d.toDouble();
      if (d > max) max = d.toDouble();
    }
  }
  const stops = [
    [10, 20, 48],
    [34, 211, 238],
    [226, 85, 240],
    [250, 204, 21],
    [248, 113, 113],
  ];
  final out = img.Image(width: source.width, height: source.height);
  for (var y = 0; y < source.height; y++) {
    for (var x = 0; x < source.width; x++) {
      var t = diffs[y * source.width + x] / max * 2.2;
      t = t.clamp(0, 1) * (stops.length - 1);
      final i = t.floor().clamp(0, stops.length - 2);
      final f = t - i;
      int mix(int c) => (stops[i][c] + (stops[i + 1][c] - stops[i][c]) * f).round();
      out.setPixelRgb(x, y, mix(0), mix(1), mix(2));
    }
  }
  return img.encodePng(out);
}

Future<Uint8List?> buildHeatmap(Uint8List bytes) => compute(_build, bytes);
