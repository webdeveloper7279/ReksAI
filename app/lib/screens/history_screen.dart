import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models.dart';
import '../services/history.dart';
import '../theme.dart';
import '../widgets/ui.dart';

const _icons = {
  'image': LucideIcons.image,
  'video': LucideIcons.clapperboard,
  'audio': LucideIcons.audioLines,
  'live_video': LucideIcons.webcam,
  'live_audio': LucideIcons.mic,
  'message': LucideIcons.messageSquareText,
};

String _date(DateTime d) {
  String two(int v) => '$v'.padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)}.${d.year}, ${two(d.hour)}:${two(d.minute)}';
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<HistoryItem>? _items;

  @override
  void initState() {
    super.initState();
    History.load().then((items) {
      if (mounted) setState(() => _items = items);
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return AppPage(
      title: 'Tarix',
      icon: LucideIcons.history,
      actions: [
        if (items != null && items.isNotEmpty)
          TextButton.icon(
            onPressed: () async {
              await History.clear();
              if (mounted) setState(() => _items = []);
            },
            icon: const Icon(LucideIcons.trash2, size: 17),
            label: const Text('Tozalash'),
            style: TextButton.styleFrom(foregroundColor: AppColors.red),
          ),
      ],
      children: [
        if (items == null)
          const Center(child: CircularProgressIndicator())
        else if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 80),
            child: Column(children: [
              IconBadge(LucideIcons.inbox, size: 80, color: AppColors.muted),
              SizedBox(height: 18),
              Text("Hozircha tekshiruvlar yo'q", style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              SizedBox(height: 6),
              Text("Oxirgi 20 ta natija shu yerda saqlanadi.", style: TextStyle(color: AppColors.muted)),
            ]),
          )
        else
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppCard(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  IconBadge(_icons[item.kind] ?? LucideIcons.file,
                      color: item.score == null ? AppColors.cyan : Risk.fromScore(item.score!).color),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 3),
                      Text('${item.result} · ${_date(item.date)}',
                          style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                    ]),
                  ),
                  if (item.score != null)
                    Text('${(item.score! * 100).round()}%',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w800, color: Risk.fromScore(item.score!).color)),
                ]),
              ),
            ),
      ],
    );
  }
}
