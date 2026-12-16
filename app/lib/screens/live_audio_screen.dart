import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:record/record.dart';

import '../models.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'live_common.dart';

const _rate = 16000;
const _chunkBytes = _rate * 2 * 5 ~/ 2; // 2,5 soniya, 16 bit mono

/// PCM ma'lumotiga WAV sarlavhasini qo'shadi.
Uint8List wavFromPcm(Uint8List pcm) {
  final header = ByteData(44);
  void tag(int at, String s) {
    for (var i = 0; i < 4; i++) {
      header.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  header.setUint32(4, 36 + pcm.length, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  header.setUint32(16, 16, Endian.little);
  header.setUint16(20, 1, Endian.little);
  header.setUint16(22, 1, Endian.little);
  header.setUint32(24, _rate, Endian.little);
  header.setUint32(28, _rate * 2, Endian.little);
  header.setUint16(32, 2, Endian.little);
  header.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  header.setUint32(40, pcm.length, Endian.little);
  return (BytesBuilder()
        ..add(header.buffer.asUint8List())
        ..add(pcm))
      .toBytes();
}

class LiveAudioScreen extends StatefulWidget {
  const LiveAudioScreen({super.key});

  @override
  State<LiveAudioScreen> createState() => _LiveAudioScreenState();
}

class _LiveAudioScreenState extends State<LiveAudioScreen> {
  final _score = LiveScore();
  final _recorder = AudioRecorder();
  final _buffer = BytesBuilder();
  final _levels = List<double>.filled(48, 0, growable: true);
  StreamSubscription<Uint8List>? _stream;
  bool _sending = false;
  String? _error;

  bool get _active => _stream != null;

  Future<void> _start() async {
    setState(() => _error = null);
    try {
      if (!await _recorder.hasPermission()) {
        setState(() => _error = 'Mikrofonga ruxsat berilmadi.');
        return;
      }
      final stream = await _recorder.startStream(const RecordConfig(
          encoder: AudioEncoder.pcm16bits, sampleRate: _rate, numChannels: 1));
      _score.reset();
      _buffer.clear();
      setState(() => _stream = stream.listen(_onData));
    } catch (_) {
      if (mounted) setState(() => _error = "Mikrofonni ochib bo'lmadi.");
    }
  }

  void _onData(Uint8List data) {
    _buffer.add(data);
    final view = ByteData.sublistView(data);
    var peak = 0;
    for (var i = 0; i + 1 < view.lengthInBytes; i += 2) {
      peak = math.max(peak, view.getInt16(i, Endian.little).abs());
    }
    setState(() {
      _levels
        ..removeAt(0)
        ..add(math.sqrt(peak / 32768));
    });
    if (_buffer.length >= _chunkBytes) {
      final chunk = _buffer.takeBytes();
      if (!_sending) _send(chunk); // avvalgi so'rov tugamagan bo'lsa tashlab yuboriladi
    }
  }

  Future<void> _send(Uint8List pcm) async {
    _sending = true;
    try {
      final value = await ApiService.instance.analyzeChunk(MediaKind.audio, wavFromPcm(pcm), 'ovoz.wav');
      if (mounted && _active) {
        setState(() {
          _score.add(value);
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = '${e.message}. Jonli rejim faqat server bilan ishlaydi.');
    } finally {
      _sending = false;
    }
  }

  Future<void> _stop() async {
    await _stream?.cancel();
    await _recorder.stop();
    setState(() {
      _stream = null;
      _levels.fillRange(0, _levels.length, 0);
    });
    await _score.save('live_audio', 'Jonli ovoz');
    if (mounted && _score.value != null) showMessage(context, 'Natija tarixga yozildi');
  }

  @override
  void dispose() {
    if (_active) _score.save('live_audio', 'Jonli ovoz');
    _stream?.cancel();
    _recorder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppPage(title: 'Jonli ovoz', icon: LucideIcons.mic, children: [
        AppCard(
          accent: AppColors.violet,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(children: [
            IconBadge(_active ? LucideIcons.mic : LucideIcons.micOff,
                size: 72, color: _active ? AppColors.violet : AppColors.muted),
            const SizedBox(height: 24),
            SizedBox(height: 90, width: double.infinity, child: CustomPaint(painter: _WavePainter(List.of(_levels)))),
            const SizedBox(height: 16),
            Text(_active ? 'Tinglanmoqda…' : 'Mikrofon o\'chiq', style: const TextStyle(color: AppColors.muted)),
          ]),
        ),
        const SizedBox(height: 16),
        if (_error != null) ...[
          Notice(_error!, icon: LucideIcons.triangleAlert, color: AppColors.red),
          const SizedBox(height: 16),
        ],
        LiveStats(_score),
        const SizedBox(height: 16),
        _active
            ? PrimaryButton(label: "To'xtatish", icon: LucideIcons.square, danger: true, onTap: _stop)
            : PrimaryButton(label: 'Boshlash', icon: LucideIcons.play, onTap: _start),
        const SizedBox(height: 16),
        const Notice(
          "Qo'ng'iroqni tekshirish uchun karnay rejimini yoqing, mikrofon suhbatdosh ovozini eshitsin.",
          icon: LucideIcons.volume2,
        ),
      ]);
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.levels);
  final List<double> levels;

  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / levels.length;
    final paint = Paint()
      ..shader = AppColors.brand.createShader(Offset.zero & size)
      ..strokeWidth = step * 0.55
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < levels.length; i++) {
      final h = math.max(2.0, levels[i] * size.height * 0.9);
      final x = step * (i + 0.5);
      canvas.drawLine(Offset(x, (size.height - h) / 2), Offset(x, (size.height + h) / 2), paint);
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => true;
}
