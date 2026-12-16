import 'dart:async';
import 'dart:convert';

import 'package:cross_file/cross_file.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models.dart';

/// Server manzili: flutter run --dart-define=REKS_API=https://...hf.space
const apiBase = String.fromEnvironment('REKS_API', defaultValue: 'http://localhost:7860');

/// Tanlangan fayl: veb'da baytlar, mobil qurilmada yo'l.
class PickedMedia {
  PickedMedia({required this.name, required this.size, this.bytes, this.path});
  final String name;
  final int size;
  final Uint8List? bytes;
  final String? path;

  Future<Uint8List> readBytes() async => bytes ?? await XFile(path!).readAsBytes();
}

class ApiException implements Exception {
  ApiException(this.message, {this.serverDown = false});
  final String message;

  /// true bo'lsa qurilmada taxminiy tahlilga o'tish mumkin.
  final bool serverDown;

  @override
  String toString() => message;
}

class ApiService {
  ApiService._();
  static final instance = ApiService._();

  static const _mediaConnect = Duration(seconds: 15);
  static const _mediaSend = Duration(seconds: 180);
  static const _factConnect = Duration(seconds: 20);
  static const _factSend = Duration(seconds: 200);

  /// Uxlab qolgan serverni uyg'otadi.
  Future<void> wake() async {
    try {
      await http.get(Uri.parse('$apiBase/docs')).timeout(const Duration(seconds: 60));
    } catch (_) {
      // Server o'chiq bo'lsa tahlil vaqtida xabar beriladi.
    }
  }

  Future<void> _ping(Duration timeout) async {
    try {
      final r = await http.get(Uri.parse('$apiBase/')).timeout(timeout);
      if (r.statusCode >= 500) throw ApiException('Server ishlamayapti', serverDown: true);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException("Serverga ulanib bo'lmadi", serverDown: true);
    }
  }

  Future<Map<String, dynamic>> _send(http.MultipartRequest request, Duration timeout) async {
    final http.Response response;
    try {
      response = await () async {
        return http.Response.fromStream(await request.send());
      }()
          .timeout(timeout);
    } on TimeoutException {
      throw ApiException('Server javobi juda kechikdi', serverDown: true);
    } catch (_) {
      throw ApiException("Serverga ulanib bo'lmadi", serverDown: true);
    }
    Object? body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      body = null;
    }
    if (response.statusCode == 200 && body is Map<String, dynamic>) return body;
    final detail = body is Map && body['detail'] is String ? body['detail'] as String : null;
    throw ApiException(
      detail ?? 'Server xatosi (${response.statusCode})',
      serverDown: response.statusCode >= 500,
    );
  }

  Future<AnalysisResult> analyze(MediaKind kind, PickedMedia media) async {
    await _ping(_mediaConnect);
    final request = http.MultipartRequest('POST', Uri.parse('$apiBase/analyze/${kind.path}'));
    request.files.add(media.path != null && !kIsWeb
        ? await http.MultipartFile.fromPath('file', media.path!, filename: media.name)
        : http.MultipartFile.fromBytes('file', media.bytes!, filename: media.name));
    return AnalysisResult.fromJson(await _send(request, _mediaSend));
  }

  /// Jonli rejim: bitta kadr yoki ovoz bo'lagi.
  Future<double> analyzeChunk(MediaKind kind, Uint8List bytes, String name) async {
    final request = http.MultipartRequest('POST', Uri.parse('$apiBase/analyze/${kind.path}'))
      ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: name));
    final body = await _send(request, const Duration(seconds: 30));
    return (body['confidence'] as num).toDouble();
  }

  Future<FactResult> factcheck(String text, PickedMedia? screenshot) async {
    await _ping(_factConnect);
    final request = http.MultipartRequest('POST', Uri.parse('$apiBase/factcheck'));
    request.fields['text'] = text;
    if (screenshot != null) {
      request.files.add(http.MultipartFile.fromBytes('image', await screenshot.readBytes(),
          filename: screenshot.name));
    }
    return FactResult.fromJson(await _send(request, _factSend));
  }
}
