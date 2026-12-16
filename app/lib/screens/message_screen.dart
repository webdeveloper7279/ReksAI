import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models.dart';
import '../services/api_service.dart';
import '../services/history.dart';
import '../theme.dart';
import '../widgets/ui.dart';

const _categories = {
  'Tasdiqlangan': (AppColors.green, LucideIcons.badgeCheck),
  "Asossiz yoki yolg'on": (AppColors.red, LucideIcons.badgeX),
  "Chalg'ituvchi": (AppColors.orange, LucideIcons.badgeAlert),
  'Hozircha aniqlanmadi': (AppColors.yellow, LucideIcons.badgeQuestionMark),
};

const _levels = {
  1: ('1-daraja · Davlat manbasi', LucideIcons.landmark, AppColors.green),
  2: ('2-daraja · Rasmiy agentlik', LucideIcons.building2, AppColors.cyan),
  3: ('3-daraja · OAV', LucideIcons.newspaper, AppColors.muted),
};

class MessageScreen extends StatefulWidget {
  const MessageScreen({super.key});

  @override
  State<MessageScreen> createState() => _MessageScreenState();
}

class _MessageScreenState extends State<MessageScreen> {
  final _text = TextEditingController();
  PickedMedia? _screenshot;
  FactResult? _result;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final picked = await FilePicker.pickFiles(type: FileType.image);
    final file = picked.firstOrNull;
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      if (bytes.length > 8 << 20) {
        _error = 'Skrinshot 8 MB dan katta';
      } else {
        _error = null;
        _screenshot = PickedMedia(name: file.name, size: bytes.length, bytes: bytes);
      }
    });
  }

  Future<void> _check() async {
    if (_text.text.trim().isEmpty && _screenshot == null) {
      setState(() => _error = 'Matn kiriting yoki skrinshot yuklang');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await ApiService.instance.factcheck(_text.text, _screenshot);
      await History.add(HistoryItem(
          kind: 'message', name: 'Xabar tekshiruvi', result: result.category, date: DateTime.now()));
      if (mounted) setState(() => _result = result);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = "Javobni o'qib bo'lmadi");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return AppPage(title: 'Xabar tekshiruvi', icon: LucideIcons.messageSquareText, children: [
      const Notice(
        'Yuborishdan oldin skrinshotdagi telefon raqami va ism-shariflarni yopib qo\'ying.',
        icon: LucideIcons.shield,
        color: AppColors.yellow,
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _text,
        maxLength: 5000,
        minLines: 6,
        maxLines: 12,
        enabled: !_busy,
        decoration: const InputDecoration(hintText: 'Tekshiriladigan xabar matnini shu yerga joylang…'),
      ),
      const SizedBox(height: 8),
      AppCard(
        padding: const EdgeInsets.all(14),
        onTap: _busy ? null : _pick,
        child: Row(children: [
          const IconBadge(LucideIcons.imagePlus, size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Text(_screenshot?.name ?? 'Skrinshot yuklash (8 MB gacha)',
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          if (_screenshot != null)
            IconButton(
              tooltip: 'Olib tashlash',
              onPressed: _busy ? null : () => setState(() => _screenshot = null),
              icon: const Icon(LucideIcons.x, size: 18),
            ),
        ]),
      ),
      const SizedBox(height: 16),
      if (_error != null) ...[
        Notice(_error!, icon: LucideIcons.triangleAlert, color: AppColors.red),
        const SizedBox(height: 16),
      ],
      PrimaryButton(
          label: _busy ? 'Manbalar qidirilmoqda' : 'Tekshirish',
          icon: LucideIcons.search,
          busy: _busy,
          onTap: _check),
      if (result != null) ...[const SizedBox(height: 28), ..._resultView(result)],
      const SizedBox(height: 16),
      disclaimer,
    ]);
  }

  List<Widget> _resultView(FactResult r) {
    final (color, icon) = _categories[r.category] ?? _categories['Hozircha aniqlanmadi']!;
    const heading = TextStyle(fontSize: 18, fontWeight: FontWeight.w700);
    return [
      AppCard(
        accent: color,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            IconBadge(icon, color: color, size: 52),
            const SizedBox(width: 16),
            Expanded(
                child: Text(r.category,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color))),
          ]),
          const SizedBox(height: 16),
          Text(r.summary, style: const TextStyle(height: 1.6)),
          if (r.downgraded) ...[
            const SizedBox(height: 12),
            const Text("Aniq xulosa uchun 1–2-darajali manba dalili kerak.",
                style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
          ],
        ]),
      ),
      if (r.claims.isNotEmpty) ...[
        const SizedBox(height: 22),
        const Text("Da'volar", style: heading),
        const SizedBox(height: 10),
        for (final (i, claim) in r.claims.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              padding: const EdgeInsets.all(16),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${i + 1}', style: const TextStyle(color: AppColors.cyan, fontWeight: FontWeight.w800)),
                const SizedBox(width: 14),
                Expanded(child: Text(claim, style: const TextStyle(height: 1.5))),
              ]),
            ),
          ),
      ],
      const SizedBox(height: 16),
      const Text('Dalillar', style: heading),
      const SizedBox(height: 10),
      if (r.evidence.isEmpty) const Notice('Mos dalil havolasi topilmadi.'),
      for (final e in r.evidence)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            padding: const EdgeInsets.all(16),
            onTap: () async {
              final uri = Uri.tryParse(e.url);
              if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
            child: Row(children: [
              IconBadge(_levels[e.level]!.$2, color: _levels[e.level]!.$3, size: 44),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 3),
                  Text(Uri.tryParse(e.url)?.host ?? e.url,
                      style: const TextStyle(color: AppColors.cyan, fontSize: 12)),
                  Text(_levels[e.level]!.$1, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                ]),
              ),
              const Icon(LucideIcons.externalLink, size: 18, color: AppColors.muted),
            ]),
          ),
        ),
    ];
  }
}
