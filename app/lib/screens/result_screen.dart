import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import '../models.dart';
import '../services/heatmap.dart';
import '../theme.dart';
import '../widgets/ui.dart';

class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.kind, required this.name, required this.result, this.image});
  final MediaKind kind;
  final String name;
  final AnalysisResult result;
  final Uint8List? image;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  late final Future<Uint8List?>? _heatmap = widget.image == null ? null : buildHeatmap(widget.image!);

  AnalysisResult get r => widget.result;

  Future<void> _share() async {
    final text = 'ReksAI natijasi\n'
        'Fayl: ${widget.name}\n'
        'AI ehtimoli: ${(r.confidence * 100).round()}% (${r.risk.label})\n'
        'Faol signallar: ${r.activeSignals}/${r.layers.length}\n'
        '${r.verdict}\n'
        '${r.isLocal ? "Qurilmadagi taxminiy baho.\n" : ""}'
        'Eslatma: natija ehtimoliy, yakuniy hukm emas.';
    try {
      await SharePlus.instance.share(ShareParams(text: text));
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) showMessage(context, 'Natija nusxalandi');
    }
  }

  @override
  Widget build(BuildContext context) {
    final sorted = r.layers.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final provenance = r.provenance;
    return AppPage(
      title: 'Natija',
      icon: widget.kind.icon,
      actions: [SquareButton(icon: LucideIcons.share2, tooltip: 'Ulashish', onTap: _share)],
      children: [
        if (r.isLocal) ...[
          const Notice(
            "Server javob bermadi: bu qurilmada hisoblangan TAXMINIY baho. Neyron modellar ishlatilmadi.",
            icon: LucideIcons.wifiOff,
            color: AppColors.orange,
          ),
          const SizedBox(height: 16),
        ],
        AppCard(
          accent: r.risk.color,
          padding: const EdgeInsets.all(28),
          child: Column(children: [
            ScoreRing(score: r.confidence),
            const SizedBox(height: 20),
            Pill(label: r.risk.label, icon: r.risk.icon, color: r.risk.color),
            const SizedBox(height: 14),
            Text(r.verdict,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.45)),
            const SizedBox(height: 8),
            Text(widget.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
          ]),
        ),
        if (provenance != null) ...[
          const SizedBox(height: 16),
          Notice(
            "Metama'lumotda AI belgisi topildi: ${provenance['type']} "
            "(${provenance['source']}: ${provenance['detail']}). Imzo kriptografik tekshirilmagan.",
            icon: LucideIcons.fingerprint,
            color: AppColors.violet,
          ),
        ],
        const SizedBox(height: 28),
        Row(children: [
          const Expanded(child: Text('Signallar', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
          Pill(
              label: 'Faol: ${r.activeSignals}/${r.layers.length}',
              icon: LucideIcons.activity,
              color: AppColors.cyan),
        ]),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          child: Column(children: [
            for (final (i, e) in sorted.indexed) ...[
              if (i > 0) const Divider(height: 1, color: AppColors.border),
              _SignalRow(e.key, e.value),
            ],
          ]),
        ),
        if (_heatmap != null) ...[
          const SizedBox(height: 28),
          const Text('Shubha xaritasi', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text("Yorqin joylar qayta siqishda ko'proq o'zgargan hududlar. Bu o'zi dalil emas.",
              style: TextStyle(color: AppColors.muted, fontSize: 13)),
          const SizedBox(height: 14),
          FutureBuilder<Uint8List?>(
            future: _heatmap,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()));
              }
              if (snap.data == null) {
                return const Notice("Bu formatdagi rasm uchun xarita tuzib bo'lmadi.");
              }
              Widget pane(String label, Uint8List bytes, double width) => SizedBox(
                    width: width,
                    child: Column(children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.memory(bytes, height: 260, width: width, fit: BoxFit.contain),
                      ),
                      const SizedBox(height: 8),
                      Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                    ]),
                  );
              return LayoutBuilder(builder: (context, box) {
                final width = box.maxWidth >= 560 ? (box.maxWidth - 14) / 2 : box.maxWidth;
                return Wrap(spacing: 14, runSpacing: 14, children: [
                  pane('Asl rasm', widget.image!, width),
                  pane('Xarita', snap.data!, width),
                ]);
              });
            },
          ),
        ],
        const SizedBox(height: 24),
        AppCard(
          padding: EdgeInsets.zero,
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              leading: const Icon(LucideIcons.slidersHorizontal, size: 20, color: AppColors.cyan),
              title: const Text('Texnik tafsilotlar', style: TextStyle(fontWeight: FontWeight.w600)),
              childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(
                  'Aniq ball: ${r.confidence.toStringAsFixed(4)}\n'
                  'Tahlil versiyasi: ${r.version}\n'
                  'Manba: ${r.isLocal ? "qurilma" : "server"}\n'
                  '${r.layers.entries.map((e) => "${e.key}: ${e.value.toStringAsFixed(3)}").join("\n")}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.7),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        disclaimer,
        const SizedBox(height: 16),
        PrimaryButton(label: 'Ulashish', icon: LucideIcons.share2, onTap: _share),
      ],
    );
  }
}

class _SignalRow extends StatelessWidget {
  const _SignalRow(this.id, this.score);
  final String id;
  final double score;

  @override
  Widget build(BuildContext context) {
    final info = signals[id] ?? SignalInfo(id, '', LucideIcons.activity);
    final color = Risk.fromScore(score).color;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(children: [
        IconBadge(info.icon, color: color, size: 40),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(info.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14))),
              Text('${(score * 100).round()}%', style: TextStyle(color: color, fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 3),
            Text(info.description, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                  value: score, minHeight: 5, color: color, backgroundColor: AppColors.bgDeep),
            ),
          ]),
        ),
      ]),
    );
  }
}
