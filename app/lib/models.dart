import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'theme.dart';

enum MediaKind {
  image('image', 'Rasm', LucideIcons.image, ['jpg', 'jpeg', 'png', 'webp', 'heic'], 20),
  video('video', 'Video', LucideIcons.clapperboard, ['mp4', 'mov', 'avi', 'mkv', 'webm', 'gif'], 100),
  audio('audio', 'Audio', LucideIcons.audioLines,
      ['mp3', 'wav', 'm4a', 'aac', 'flac', 'ogg', 'opus', 'aiff'], 30);

  const MediaKind(this.path, this.title, this.icon, this.extensions, this.maxMb);
  final String path;
  final String title;
  final IconData icon;
  final List<String> extensions;
  final int maxMb;
}

enum Risk {
  low('Past xavf', AppColors.green, LucideIcons.shieldCheck),
  medium("O'rta xavf", AppColors.yellow, LucideIcons.shieldQuestion),
  high('Yuqori xavf', AppColors.orange, LucideIcons.shieldAlert),
  critical('Kritik xavf', AppColors.red, LucideIcons.octagonAlert);

  const Risk(this.label, this.color, this.icon);
  final String label;
  final Color color;
  final IconData icon;

  static Risk fromScore(double s) => s >= 0.80
      ? critical
      : s >= 0.55
          ? high
          : s >= 0.35
              ? medium
              : low;
}

String verdictFor(Risk risk) => switch (risk) {
      Risk.low => "AI belgilari kam: kontent haqiqiyga o'xshaydi",
      Risk.medium => "Shubhali belgilar bor: qo'shimcha tekshiring",
      Risk.high => "Kontent AI bilan yaratilgan bo'lishi ehtimoli yuqori",
      Risk.critical => "Kuchli AI belgilari: ehtimol sun'iy yaratilgan",
    };

class AnalysisResult {
  AnalysisResult({
    required this.confidence,
    required this.layers,
    this.isLocal = false,
    this.provenance,
    this.version = '1.0.0',
    String? verdict,
  }) : verdict = verdict ?? verdictFor(Risk.fromScore(confidence));

  final double confidence;
  final Map<String, double> layers;
  final bool isLocal;
  final Map<String, dynamic>? provenance;
  final String version;
  final String verdict;

  Risk get risk => Risk.fromScore(confidence);
  int get activeSignals => layers.values.where((v) => v >= 0.60).length;

  factory AnalysisResult.fromJson(Map<String, dynamic> j) => AnalysisResult(
        confidence: (j['confidence'] as num).toDouble(),
        layers: (j['layerScores'] as Map<String, dynamic>)
            .map((k, v) => MapEntry(k, (v as num).toDouble())),
        provenance: j['provenance'] as Map<String, dynamic>?,
        version: '${j['analysisVersion'] ?? '1.0.0'}',
        verdict: j['verdict'] as String?,
      );
}

class Evidence {
  Evidence(this.url, this.title, this.level);
  final String url;
  final String title;
  final int level;
}

class FactResult {
  FactResult.fromJson(Map<String, dynamic> j)
      : claims = [for (final c in j['claims'] as List) '$c'],
        category = j['category'] as String,
        summary = '${j['summary'] ?? ''}',
        extractedText = '${j['extractedText'] ?? ''}',
        downgraded = j['downgraded'] == true,
        evidence = [
          for (final e in j['evidence'] as List)
            Evidence('${e['url']}', '${e['title']}', (e['level'] as num?)?.toInt() ?? 3),
        ];

  final List<String> claims;
  final String category;
  final String summary;
  final String extractedText;
  final bool downgraded;
  final List<Evidence> evidence;
}

class SignalInfo {
  const SignalInfo(this.title, this.description, this.icon);
  final String title;
  final String description;
  final IconData icon;
}

const signals = <String, SignalInfo>{
  'model_b': SignalInfo('Neyron model B', "AI-image-detector modelining bahosi", LucideIcons.brainCircuit),
  'model_a': SignalInfo('Neyron model A', 'SDXL detektor modelining bahosi', LucideIcons.cpu),
  'exif': SignalInfo('Kamera ma\'lumoti (EXIF)', 'Kamera, sana va obyektiv yozuvlari borligi', LucideIcons.camera),
  'edge_sharpness': SignalInfo('Qirra keskinligi', "Hududlar orasidagi fokus farqi", LucideIcons.focus),
  'pixel_noise': SignalInfo('Piksel shovqini', "Kichik bo'laklarda yorqinlik o'zgarishi", LucideIcons.grip),
  'dct_blocks': SignalInfo('DCT bloklari', "8×8 bloklarda yuqori chastota energiyasi", LucideIcons.grid3x3),
  'ela': SignalInfo('Xatolik darajasi (ELA)', 'Qayta saqlagandagi farqning bir xilligi', LucideIcons.layers),
  'color_shift': SignalInfo('Rang siljishi', "Qirralarda qizil va ko'k kanal siljishi", LucideIcons.blend),
  'tone_distribution': SignalInfo('Tonlar taqsimoti', "Qorong'i, yorug' va o'rta tonlar ulushi", LucideIcons.contrast),
  'texture': SignalInfo('Tekstura', "Bo'laklarda tus xilma-xilligi", LucideIcons.brickWall),
  'fine_detail': SignalInfo('Mayda detallar', "Qo'shni nuqtalar farqi", LucideIcons.scanSearch),
  'color_coherence': SignalInfo('Rang izchilligi', "R, G, B kanallar bog'liqligi", LucideIcons.palette),
  'symmetry': SignalInfo('Simmetriya', "Chap va o'ng tomon mosligi", LucideIcons.flipHorizontal2),
  'frequency_1f': SignalInfo('1/f statistikasi', 'Furye spektrida amplituda pasayishi', LucideIcons.chartSpline),
  'jpeg_structure': SignalInfo('JPEG tuzilishi', 'Markerlar va siqish jadvallari', LucideIcons.binary),
  'temporal': SignalInfo('Vaqt izchilligi', "Qo'shni kadrlar orasidagi yorqinlik sakrashi", LucideIcons.timer),
  'audio_track': SignalInfo("Ovoz yo'li", 'Videodagi ovozning tahlili', LucideIcons.volume2),
  'wav2vec2': SignalInfo('Ovoz modeli', 'Wav2Vec2 deepfake detektori', LucideIcons.brainCircuit),
  'spectral_entropy': SignalInfo('Spektral entropiya', "Tovush spektrining o'zgaruvchanligi", LucideIcons.audioWaveform),
  'metadata': SignalInfo('Metama\'lumot', 'Fayldagi qurilma va AI belgilari', LucideIcons.fileSearch),
  'byte_entropy': SignalInfo('Fayl tuzilishi', "Ma'lumot zichligining bir xilligi", LucideIcons.binary),
};
