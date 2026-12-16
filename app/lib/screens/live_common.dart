import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models.dart';
import '../services/history.dart';
import '../theme.dart';
import '../widgets/ui.dart';

/// Jonli rejim bali: 0,65 × oldingi + 0,35 × yangi. Chegara 0,51.
class LiveScore {
  static const threshold = 0.51;
  double? value;
  int count = 0;

  void add(double next) {
    value = value == null ? next : 0.65 * value! + 0.35 * next;
    count++;
  }

  void reset() {
    value = null;
    count = 0;
  }

  Future<void> save(String kind, String name) async {
    if (value == null) return;
    await History.add(HistoryItem(
        kind: kind, name: name, result: Risk.fromScore(value!).label, score: value, date: DateTime.now()));
  }
}

class LiveStats extends StatelessWidget {
  const LiveStats(this.score, {super.key});
  final LiveScore score;

  @override
  Widget build(BuildContext context) {
    final value = score.value;
    final suspicious = value != null && value >= LiveScore.threshold;
    return AppCard(
      child: Row(children: [
        ScoreRing(score: value, size: 130, caption: 'AI'),
        const SizedBox(width: 22),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Pill(
              label: value == null
                  ? "O'lchov kutilmoqda"
                  : suspicious
                      ? 'AI belgisi bor'
                      : 'AI belgisi sezilmadi',
              icon: suspicious ? LucideIcons.triangleAlert : LucideIcons.activity,
              color: value == null ? AppColors.muted : Risk.fromScore(value).color,
            ),
            const SizedBox(height: 12),
            Text("O'lchovlar soni: ${score.count}", style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            const Text("Tekislangan qiymat. Yakuniy hukm emas.",
                style: TextStyle(color: AppColors.muted, fontSize: 12)),
          ]),
        ),
      ]),
    );
  }
}
