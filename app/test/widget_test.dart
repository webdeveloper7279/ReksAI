import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:reksai/main.dart';
import 'package:reksai/models.dart';
import 'package:reksai/screens/history_screen.dart';
import 'package:reksai/screens/live_audio_screen.dart';
import 'package:reksai/screens/live_common.dart';
import 'package:reksai/screens/result_screen.dart';
import 'package:reksai/services/local_analyzer.dart';
import 'package:reksai/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final size in const [Size(360, 740), Size(600, 900), Size(1400, 900)]) {
    testWidgets('bosh sahifa ${size.width.toInt()} px da toshib ketmaydi', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const ReksApp());
      expect(find.text('Media haqiqatini aniqlang'), findsOneWidget);
      for (final title in ['Rasm', 'Video', 'Audio', 'Xabar', 'Jonli video', 'Jonli ovoz']) {
        expect(find.text(title), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('natija ekrani tor telefonda ishlaydi', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: ResultScreen(
        kind: MediaKind.image,
        name: 'juda_uzun_fayl_nomi_bilan_surat_2026_12_16.jpg',
        result: AnalysisResult(confidence: 0.9, layers: {'model_b': 0.9, 'exif': 0.2}, isLocal: true),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('90%'), findsWidgets);
    expect(find.text('Kritik xavf'), findsOneWidget);
    expect(find.text('Faol: 1/2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("bo'sh tarix", (tester) async {
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: const HistoryScreen()));
    await tester.pumpAndSettle();
    expect(find.text("Hozircha tekshiruvlar yo'q"), findsOneWidget);
  });

  test('jonli rejim bali tekislanadi', () {
    final score = LiveScore()
      ..add(1)
      ..add(0);
    expect(score.value, closeTo(0.65, 1e-9));
    expect(score.count, 2);
  });

  test('WAV sarlavhasi', () {
    final wav = wavFromPcm(Uint8List(100));
    expect(wav.length, 144);
    expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
  });

  test('mahalliy rasm tahlili va AI belgisi', () {
    final png = img.encodePng(img.Image(width: 64, height: 64));
    final out = LocalAnalyzer.analyze(MediaKind.image, png);
    expect(out.result.isLocal, isTrue);
    expect(out.result.confidence, inInclusiveRange(0, 1));
    final marked = Uint8List.fromList([...png, ...'trainedAlgorithmicMedia'.codeUnits]);
    expect(LocalAnalyzer.analyze(MediaKind.image, marked).result.confidence, greaterThanOrEqualTo(0.97));
  });

  test('server va qurilma ballarini aralashtirish', () {
    expect(blendScores(MediaKind.video, 1, 0), closeTo(0.8, 1e-9));
    expect(blendScores(MediaKind.audio, 1, 0), closeTo(0.6, 1e-9));
  });
}
