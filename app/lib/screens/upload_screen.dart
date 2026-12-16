import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models.dart';
import '../services/analysis.dart';
import '../services/api_service.dart';
import '../services/history.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'result_screen.dart';

String formatSize(int bytes) => bytes >= 1 << 20
    ? '${(bytes / (1 << 20)).toStringAsFixed(1)} MB'
    : '${(bytes / 1024).ceil()} KB';

class UploadScreen extends StatefulWidget {
  const UploadScreen({super.key, required this.kind});
  final MediaKind kind;

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  PickedMedia? _media;
  bool _busy = false;
  bool _dragging = false;
  String? _error;

  MediaKind get kind => widget.kind;

  void _select(PickedMedia media) {
    final ext = media.name.split('.').last.toLowerCase();
    setState(() {
      _error = null;
      _media = null;
      if (!kind.extensions.contains(ext)) {
        _error = "Bu format qo'llab-quvvatlanmaydi: .$ext";
      } else if (media.size > kind.maxMb << 20) {
        _error = 'Fayl ${kind.maxMb} MB dan katta';
      } else {
        _media = media;
      }
    });
  }

  Future<void> _pick() async {
    final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: kind.extensions);
    final file = picked.firstOrNull;
    if (file == null) return;
    final path = kIsWeb ? null : file.path;
    final bytes = path == null ? await file.readAsBytes() : null;
    final size = bytes?.length ?? await file.length() ?? 0;
    if (!mounted) return;
    _select(PickedMedia(name: file.name, size: size, bytes: bytes, path: path));
  }

  Future<void> _analyze() async {
    final media = _media!;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await analyzeMedia(kind, media);
      await History.add(HistoryItem(
        kind: kind.path,
        name: media.name,
        result: result.isLocal ? '${result.risk.label} (taxminiy)' : result.risk.label,
        score: result.confidence,
        date: DateTime.now(),
      ));
      final preview = kind == MediaKind.image ? await media.readBytes() : null;
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ResultScreen(kind: kind, name: media.name, result: result, image: preview),
      ));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = "Faylni tahlil qilib bo'lmadi");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = _media;
    final zone = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      decoration: BoxDecoration(
        color: _dragging ? AppColors.cyan.withValues(alpha: 0.08) : AppColors.surface.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _dragging ? AppColors.cyan : AppColors.border, width: 1.5),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: _busy ? null : _pick,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
            child: Column(children: [
              const IconBadge(LucideIcons.cloudUpload, size: 76),
              const SizedBox(height: 20),
              Text(kIsWeb ? 'Faylni shu yerga sudrab tashlang' : 'Faylni tanlang',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              const Text(kIsWeb ? 'yoki tanlash uchun bosing' : 'Tanlash uchun bosing',
                  style: TextStyle(color: AppColors.muted)),
              const SizedBox(height: 22),
              Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                for (final e in kind.extensions)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                        color: AppColors.bgDeep, borderRadius: BorderRadius.circular(8)),
                    child: Text(e.toUpperCase(),
                        style: const TextStyle(color: AppColors.muted, fontSize: 11, fontWeight: FontWeight.w600)),
                  ),
              ]),
              const SizedBox(height: 14),
              Text('Eng katta hajm: ${kind.maxMb} MB',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            ]),
          ),
        ),
      ),
    );

    return AppPage(title: '${kind.title} tekshiruvi', icon: kind.icon, children: [
      DropTarget(
        onDragEntered: (_) => setState(() => _dragging = true),
        onDragExited: (_) => setState(() => _dragging = false),
        onDragDone: (details) async {
          if (_busy || details.files.isEmpty) return;
          final file = details.files.first;
          final bytes = await file.readAsBytes();
          if (mounted) _select(PickedMedia(name: file.name, size: bytes.length, bytes: bytes));
        },
        child: zone,
      ),
      const SizedBox(height: 16),
      if (media != null) ...[
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            IconBadge(kind.icon, size: 44),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(media.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(formatSize(media.size), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
              ]),
            ),
            IconButton(
              tooltip: 'Olib tashlash',
              onPressed: _busy ? null : () => setState(() => _media = null),
              icon: const Icon(LucideIcons.x, size: 18),
            ),
          ]),
        ),
        const SizedBox(height: 16),
      ],
      if (_error != null) ...[
        Notice(_error!, icon: LucideIcons.triangleAlert, color: AppColors.red),
        const SizedBox(height: 16),
      ],
      if (_busy) ...[
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: const LinearProgressIndicator(minHeight: 6, backgroundColor: AppColors.surface),
        ),
        const SizedBox(height: 10),
        const Text('Tahlil qilinmoqda… Bu bir necha daqiqa olishi mumkin.',
            textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 13)),
        const SizedBox(height: 16),
      ],
      PrimaryButton(
        label: _busy ? 'Tekshirilmoqda' : 'Tekshirish',
        icon: LucideIcons.scanSearch,
        busy: _busy,
        onTap: media == null ? null : _analyze,
      ),
      const SizedBox(height: 20),
      const Notice('Fayl serverda saqlanmaydi: tahlil tugashi bilan o\'chiriladi.', icon: LucideIcons.lock),
    ]);
  }
}
