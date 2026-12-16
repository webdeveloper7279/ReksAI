import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'live_common.dart';

class LiveVideoScreen extends StatefulWidget {
  const LiveVideoScreen({super.key});

  @override
  State<LiveVideoScreen> createState() => _LiveVideoScreenState();
}

class _LiveVideoScreenState extends State<LiveVideoScreen> {
  final _score = LiveScore();
  CameraController? _camera;
  Timer? _timer;
  bool _starting = false;
  bool _sending = false;
  String? _error;

  Future<void> _start() async {
    setState(() {
      _starting = true;
      _error = null;
    });
    try {
      final cameras = await availableCameras(); // ruxsat shu yerda so'raladi
      if (cameras.isEmpty) throw CameraException('none', 'Kamera topilmadi');
      final controller = CameraController(cameras.first, ResolutionPreset.medium, enableAudio: false);
      await controller.initialize();
      if (!kIsWeb) await controller.setFlashMode(FlashMode.off);
      if (!mounted) return await controller.dispose();
      _score.reset();
      _camera = controller;
      _timer = Timer.periodic(const Duration(milliseconds: 1500), (_) => _capture());
    } catch (_) {
      _error = 'Kamerani ochib bo\'lmadi. Brauzer yoki qurilmada ruxsat bering.';
    }
    if (mounted) setState(() => _starting = false);
  }

  Future<void> _capture() async {
    final camera = _camera;
    if (camera == null || _sending) return; // avvalgi so'rov tugamagan
    _sending = true;
    try {
      final frame = await camera.takePicture();
      final value = await ApiService.instance
          .analyzeChunk(MediaKind.image, await frame.readAsBytes(), 'kadr.jpg');
      if (mounted && _camera == camera) {
        setState(() {
          _score.add(value);
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = '${e.message}. Jonli rejim faqat server bilan ishlaydi.');
    } catch (_) {
      // Kamera to'xtatilgan paytdagi xato e'tiborsiz.
    } finally {
      _sending = false;
    }
  }

  Future<void> _stop() async {
    _timer?.cancel();
    final camera = _camera;
    setState(() => _camera = null);
    await camera?.dispose();
    await _score.save('live_video', 'Jonli video');
    if (mounted && _score.value != null) showMessage(context, 'Natija tarixga yozildi');
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_camera != null) {
      _camera!.dispose();
      _score.save('live_video', 'Jonli video');
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    return AppPage(title: 'Jonli video', icon: LucideIcons.webcam, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: AspectRatio(
          aspectRatio: 4 / 3,
          child: ColoredBox(
            color: AppColors.bgDeep,
            child: camera == null
                ? const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    IconBadge(LucideIcons.videoOff, size: 68, color: AppColors.muted),
                    SizedBox(height: 14),
                    Text("Kamera o'chiq", style: TextStyle(color: AppColors.muted)),
                  ])
                : Stack(fit: StackFit.expand, children: [
                    Center(child: CameraPreview(camera)),
                    const Positioned(
                      left: 14,
                      top: 14,
                      child: Pill(label: 'JONLI', icon: LucideIcons.radio, color: AppColors.red),
                    ),
                  ]),
          ),
        ),
      ),
      const SizedBox(height: 16),
      if (_error != null) ...[
        Notice(_error!, icon: LucideIcons.triangleAlert, color: AppColors.red),
        const SizedBox(height: 16),
      ],
      LiveStats(_score),
      const SizedBox(height: 16),
      camera == null
          ? PrimaryButton(label: 'Boshlash', icon: LucideIcons.play, busy: _starting, onTap: _start)
          : PrimaryButton(label: "To'xtatish", icon: LucideIcons.square, danger: true, onTap: _stop),
      const SizedBox(height: 16),
      const Notice('Har 1,5 soniyada bitta kadr serverga yuboriladi va saqlanmaydi.', icon: LucideIcons.lock),
    ]);
  }
}
