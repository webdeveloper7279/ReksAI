/// Qurilmadagi taxminiy tahlil (server ishlamaganda). Neyron model ishlatilmaydi,
/// shuning uchun aniqligi serverdan ancha past.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../models.dart';

double _clamp(double v) => v.isNaN ? 0.5 : v.clamp(0.0, 1.0);
double _scale(double v, double lo, double hi) => _clamp((v - lo) / (hi - lo));
double _sigmoid(double x) => 1 / (1 + math.exp(-8 * (x.clamp(0.01, 0.99) - 0.5)));

const _aiMarkers = [
  'trainedalgorithmicmedia', 'stable diffusion', 'comfyui', 'midjourney', 'dall-e', 'elevenlabs',
];

bool _hasAiMarker(Uint8List bytes) {
  final head = bytes.length > 262144 ? Uint8List.sublistView(bytes, 0, 262144) : bytes;
  final tail = bytes.length > 262144 ? Uint8List.sublistView(bytes, bytes.length - 65536) : Uint8List(0);
  final text = (latin1.decode(head) + latin1.decode(tail)).toLowerCase();
  return _aiMarkers.any(text.contains);
}

class LocalAnalyzer {
  /// Rasm uchun har doim baho bor; video/audio'da ishonchli signal bo'lmasa `informative` false.
  static ({AnalysisResult result, bool informative}) analyze(MediaKind kind, Uint8List bytes) {
    final (layers, informative) = switch (kind) {
      MediaKind.image => (_image(bytes), true),
      MediaKind.audio => _audio(bytes),
      MediaKind.video => (_fileLevel(bytes), false),
    };
    var score = _sigmoid(layers.values.reduce((a, b) => a + b) / layers.length);
    final marker = _hasAiMarker(bytes);
    if (marker) score = math.max(score, 0.97);
    return (
      result: AnalysisResult(confidence: score, layers: layers, isLocal: true),
      informative: informative || marker,
    );
  }

  static Map<String, double> _fileLevel(Uint8List bytes) {
    final step = math.max(1, bytes.length ~/ 100000);
    final counts = List<int>.filled(256, 0);
    var n = 0;
    for (var i = 0; i < bytes.length; i += step) {
      counts[bytes[i]]++;
      n++;
    }
    var entropy = 0.0;
    for (final c in counts) {
      if (c > 0) entropy -= (c / n) * (math.log(c / n) / math.ln2);
    }
    final head = latin1.decode(Uint8List.sublistView(bytes, 0, math.min(bytes.length, 262144))).toLowerCase();
    final camera = ['apple', 'samsung', 'xiaomi', 'canon', 'nikon', 'android'].any(head.contains);
    return {'metadata': camera ? 0.2 : 0.55, 'byte_entropy': _scale(entropy, 7.0, 8.0)};
  }

  /// Siqilmagan WAV uchun haqiqiy signal statistikasi; boshqa formatlarda fayl darajasida.
  static (Map<String, double>, bool) _audio(Uint8List bytes) {
    final isWav = bytes.length > 4096 && latin1.decode(Uint8List.sublistView(bytes, 0, 4)) == 'RIFF';
    if (!isWav) return (_fileLevel(bytes), false);
    final data = ByteData.sublistView(bytes, 44, math.min(bytes.length, 44 + 320000));
    final energies = <double>[];
    for (var start = 0; start + 1024 <= data.lengthInBytes; start += 1024) {
      var sum = 0.0;
      for (var i = start; i < start + 1024; i += 2) {
        final s = data.getInt16(i, Endian.little) / 32768;
        sum += s * s;
      }
      energies.add(math.sqrt(sum / 512));
    }
    if (energies.length < 8) return (_fileLevel(bytes), false);
    final mean = energies.reduce((a, b) => a + b) / energies.length;
    final variance = energies.map((e) => (e - mean) * (e - mean)).reduce((a, b) => a + b) / energies.length;
    final variation = math.sqrt(variance) / (mean + 1e-6);
    final quietest = (List.of(energies)..sort())[energies.length ~/ 10];
    return (
      {
        'spectral_entropy': 1 - _scale(variation, 0.2, 1.0),
        'pixel_noise': 1 - _scale(quietest, 0.0002, 0.01), // fon shovqini yo'qligi shubhali
      },
      true,
    );
  }

  static Map<String, double> _image(Uint8List bytes) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return _fileLevel(bytes); // masalan HEIC
    final exif = img.decodeJpgExif(bytes);
    var found = 0;
    if (exif != null) {
      final main = exif.imageIfd;
      final sub = exif.exifIfd;
      if (main['Make'] != null || main['Model'] != null) found++;
      if (main['DateTime'] != null || sub['DateTimeOriginal'] != null) found++;
      if (sub['FocalLength'] != null || sub['FNumber'] != null || sub['ExposureTime'] != null) found++;
    }
    final small = img.copyResize(decoded, width: 256, height: 256, interpolation: img.Interpolation.average);
    final gray = List<double>.generate(
        256 * 256, (i) => img.getLuminance(small.getPixel(i % 256, i ~/ 256)).toDouble());

    var fine = 0.0;
    for (var y = 0; y < 255; y++) {
      for (var x = 0; x < 255; x++) {
        final v = gray[y * 256 + x];
        fine += ((gray[y * 256 + x + 1] - v).abs() + (gray[(y + 1) * 256 + x] - v).abs()) / 2;
      }
    }
    fine /= 255 * 255;

    final stds = <double>[];
    for (var by = 0; by < 32; by++) {
      for (var bx = 0; bx < 32; bx++) {
        var sum = 0.0, sq = 0.0;
        for (var y = 0; y < 8; y++) {
          for (var x = 0; x < 8; x++) {
            final v = gray[(by * 8 + y) * 256 + bx * 8 + x];
            sum += v;
            sq += v * v;
          }
        }
        stds.add(math.sqrt(math.max(0, sq / 64 - (sum / 64) * (sum / 64))));
      }
    }
    stds.sort();

    var diff = 0.0;
    for (var y = 0; y < 256; y++) {
      for (var x = 0; x < 128; x++) {
        diff += (gray[y * 256 + x] - gray[y * 256 + 255 - x]).abs();
      }
    }
    diff /= 256 * 128;

    final extremes = gray.where((v) => v < 40 || v > 215).length / gray.length;
    return {
      'exif': const [0.70, 0.45, 0.25, 0.08][found],
      'pixel_noise': 1 - _scale(stds[stds.length ~/ 5], 0.4, 4),
      'fine_detail': 1 - _scale(fine, 1, 8),
      'symmetry': 1 - _scale(diff, 8, 55),
      'tone_distribution': 1 - _scale(extremes, 0.02, 0.30),
    };
  }
}

/// Server va qurilma ballarini aralashtirish (video 80/20, audio 60/40).
double blendScores(MediaKind kind, double server, double local) => switch (kind) {
      MediaKind.video => 0.8 * server + 0.2 * local,
      MediaKind.audio => 0.6 * server + 0.4 * local,
      MediaKind.image => server,
    };
