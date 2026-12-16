import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'history_screen.dart';
import 'live_audio_screen.dart';
import 'live_video_screen.dart';
import 'message_screen.dart';
import 'upload_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _open(BuildContext context, Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 700;
    final modes = [
      (LucideIcons.image, 'Rasm', 'Surat sun\'iy yaratilganini tekshiring', 'JPG · PNG · WebP · HEIC',
          AppColors.cyan, const UploadScreen(kind: MediaKind.image)),
      (LucideIcons.clapperboard, 'Video', "Kadrlar va ovoz yo'li tahlili", 'MP4 · MOV · WebM · GIF',
          AppColors.violet, const UploadScreen(kind: MediaKind.video)),
      (LucideIcons.audioLines, 'Audio', 'Soxta yoki klonlangan ovozni aniqlang', 'MP3 · WAV · M4A · OGG',
          const Color(0xFF7C9BFF), const UploadScreen(kind: MediaKind.audio)),
      (LucideIcons.messageSquareText, 'Xabar', "Da'volarni rasmiy manbalardan tekshiring", 'Matn yoki skrinshot',
          AppColors.green, const MessageScreen()),
    ];

    return AppPage(maxWidth: 1080, children: [
      Row(children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(gradient: AppColors.brand, borderRadius: BorderRadius.circular(13)),
          child: const Icon(LucideIcons.scanEye, color: AppColors.bgDeep, size: 23),
        ),
        const SizedBox(width: 12),
        const Text('ReksAI', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
        const Spacer(),
        TextButton.icon(
          onPressed: () => _open(context, const HistoryScreen()),
          icon: const Icon(LucideIcons.history, size: 18),
          label: const Text('Tarix'),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.text,
            backgroundColor: AppColors.surface,
            side: const BorderSide(color: AppColors.border),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ]),
      SizedBox(height: wide ? 64 : 36),
      const Center(child: Pill(label: "O'zbek tilidagi AI detektor", icon: LucideIcons.sparkles, color: AppColors.cyan)),
      const SizedBox(height: 20),
      Text(
        'Media haqiqatini aniqlang',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: wide ? 52 : 34, fontWeight: FontWeight.w800, letterSpacing: -1.4, height: 1.12),
      ),
      const SizedBox(height: 16),
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: const Text(
            "Rasm, video, ovoz va xabarlarda sun'iy intellekt bilan yaratilgan soxta kontent belgilarini toping.",
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, fontSize: 16, height: 1.6),
          ),
        ),
      ),
      SizedBox(height: wide ? 52 : 32),
      LayoutBuilder(builder: (context, box) {
        final columns = box.maxWidth >= 900 ? 4 : box.maxWidth >= 480 ? 2 : 1;
        final cardWidth = (box.maxWidth - 16 * (columns - 1)) / columns;
        return Wrap(spacing: 16, runSpacing: 16, children: [
          for (final (icon, title, text, formats, color, screen) in modes)
            SizedBox(
              width: cardWidth,
              child: AppCard(
                accent: color,
                onTap: () => _open(context, screen),
                child: SizedBox(
                  height: columns == 1 ? null : MediaQuery.textScalerOf(context).scale(216),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      IconBadge(icon, color: color, size: 52),
                      const Spacer(),
                      const Icon(LucideIcons.arrowUpRight, color: AppColors.muted, size: 20),
                    ]),
                    const SizedBox(height: 18),
                    Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text(text, style: const TextStyle(color: AppColors.muted, fontSize: 13.5, height: 1.45)),
                    if (columns == 1) const SizedBox(height: 12) else const Spacer(),
                    Text(formats, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
            ),
        ]);
      }),
      const SizedBox(height: 36),
      Row(children: [
        Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.red, shape: BoxShape.circle)),
        const SizedBox(width: 10),
        const Text('Jonli rejim', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: 14),
      LayoutBuilder(builder: (context, box) {
        final two = box.maxWidth >= 620;
        final itemWidth = two ? (box.maxWidth - 16) / 2 : box.maxWidth;
        Widget live(IconData icon, String title, String text, Color color, Widget screen) => SizedBox(
              width: itemWidth,
              child: AppCard(
                accent: color,
                onTap: () => _open(context, screen),
                child: Row(children: [
                  IconBadge(icon, color: color),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 3),
                      Text(text, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                    ]),
                  ),
                  const Icon(LucideIcons.chevronRight, color: AppColors.muted),
                ]),
              ),
            );
        return Wrap(spacing: 16, runSpacing: 16, children: [
          live(LucideIcons.webcam, 'Jonli video', 'Kamera kadrlarini real vaqtda tekshirish', AppColors.cyan,
              const LiveVideoScreen()),
          live(LucideIcons.mic, 'Jonli ovoz', 'Mikrofondagi ovozni tinglab baholash', AppColors.violet,
              const LiveAudioScreen()),
        ]);
      }),
      const SizedBox(height: 32),
      disclaimer,
    ]);
  }
}
