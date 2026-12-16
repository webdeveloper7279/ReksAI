import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../models.dart';
import 'api_service.dart';
import 'local_analyzer.dart';

({AnalysisResult result, bool informative}) _runLocal((MediaKind, Uint8List) input) =>
    LocalAnalyzer.analyze(input.$1, input.$2);

/// Serverda tahlil; server javob bermasa qurilmada taxminiy baho.
Future<AnalysisResult> analyzeMedia(MediaKind kind, PickedMedia media) async {
  try {
    final server = await ApiService.instance.analyze(kind, media);
    if (kind == MediaKind.image) return server;
    final local = await compute(_runLocal, (kind, await media.readBytes()));
    // Qurilmada ishonchli signal bo'lmasa server bahosi o'zgarmaydi.
    if (!local.informative) return server;
    var score = blendScores(kind, server.confidence, local.result.confidence);
    if (server.provenance != null) score = math.max(score, server.confidence);
    return AnalysisResult(
      confidence: score,
      layers: server.layers,
      provenance: server.provenance,
      version: server.version,
    );
  } on ApiException catch (e) {
    if (!e.serverDown) rethrow;
    return (await compute(_runLocal, (kind, await media.readBytes()))).result;
  }
}
