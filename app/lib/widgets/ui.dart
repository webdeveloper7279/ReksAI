import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models.dart';
import '../theme.dart';

/// Fon nurlari, markazlashgan kontent va sarlavhali sahifa.
class AppPage extends StatelessWidget {
  const AppPage({super.key, this.title, this.icon, required this.children, this.maxWidth = 760, this.actions});
  final String? title;
  final IconData? icon;
  final List<Widget> children;
  final double maxWidth;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    return Scaffold(
      body: Stack(children: [
        const Positioned.fill(child: _Backdrop()),
        SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: wide ? 32 : 18, vertical: wide ? 28 : 16),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (title != null) ...[
                    Row(children: [
                      SquareButton(
                        icon: LucideIcons.arrowLeft,
                        tooltip: 'Orqaga',
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 14),
                      if (icon != null) ...[IconBadge(icon!, size: 40), const SizedBox(width: 12)],
                      Expanded(
                        child: Text(title!,
                            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
                      ),
                      ...?actions,
                    ]),
                    const SizedBox(height: 24),
                  ],
                  ...children,
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) {
    Widget glow(Alignment at, Color color) => Align(
          alignment: at,
          child: Container(
            width: 620,
            height: 620,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [color.withValues(alpha: 0.14), color.withValues(alpha: 0)]),
            ),
          ),
        );
    return IgnorePointer(
      child: Stack(children: [
        glow(const Alignment(-1.5, -1.4), AppColors.cyan),
        glow(const Alignment(1.6, -0.6), AppColors.violet),
      ]),
    );
  }
}

class AppCard extends StatefulWidget {
  const AppCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(20), this.accent});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color? accent;

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent ?? AppColors.cyan;
    final radius = BorderRadius.circular(20);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      transform: Matrix4.translationValues(0, _hover ? -3 : 0, 0),
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: const LinearGradient(
          colors: [AppColors.surfaceHigh, AppColors.surface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: _hover ? accent.withValues(alpha: 0.65) : AppColors.border),
        boxShadow: [
          BoxShadow(
            color: _hover ? accent.withValues(alpha: 0.18) : Colors.black.withValues(alpha: 0.22),
            blurRadius: _hover ? 28 : 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: widget.onTap,
          onHover: widget.onTap == null ? null : (v) => setState(() => _hover = v),
          child: Padding(padding: widget.padding, child: widget.child),
        ),
      ),
    );
  }
}

class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.color = AppColors.cyan, this.size = 48});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.3),
          gradient: LinearGradient(
            colors: [color.withValues(alpha: 0.26), color.withValues(alpha: 0.07)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: color.withValues(alpha: 0.32)),
        ),
        child: Icon(icon, color: color, size: size * 0.48),
      );
}

class SquareButton extends StatelessWidget {
  const SquareButton({super.key, required this.icon, required this.onTap, required this.tooltip});
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) => IconButton(
        onPressed: onTap,
        tooltip: tooltip,
        icon: Icon(icon, size: 20),
        style: IconButton.styleFrom(
          backgroundColor: AppColors.surface,
          side: const BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          fixedSize: const Size(42, 42),
        ),
      );
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, required this.icon, this.onTap, this.busy = false, this.danger = false});
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool busy;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !busy;
    final fg = danger ? Colors.white : AppColors.bgDeep;
    return Opacity(
      opacity: enabled || busy ? 1 : 0.4,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: danger ? const LinearGradient(colors: [Color(0xFFDC2626), Color(0xFFB91C1C)]) : AppColors.brand,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: enabled ? onTap : null,
            child: SizedBox(
              height: 56,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                busy
                    ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: fg))
                    : Icon(icon, color: fg, size: 20),
                const SizedBox(width: 10),
                Text(label, style: TextStyle(color: fg, fontSize: 16, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill({super.key, required this.label, required this.icon, required this.color});
  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 7),
          Flexible(child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 13))),
        ]),
      );
}

/// Ogohlantirish / eslatma qutisi.
class Notice extends StatelessWidget {
  const Notice(this.text, {super.key, this.icon = LucideIcons.info, this.color = AppColors.cyan});
  final String text;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13, height: 1.5))),
        ]),
      );
}

const disclaimer = Notice(
  "Natija ehtimoliy: bu 'AI ehtimoli', yakuniy hukm emas. Foiz detektorning aniqligini bildirmaydi.",
);

/// AI foizi ko'rsatiladigan halqa.
class ScoreRing extends StatelessWidget {
  const ScoreRing({super.key, required this.score, this.size = 220, this.caption = 'AI ehtimoli'});
  final double? score;
  final double size;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final color = score == null ? AppColors.muted : Risk.fromScore(score!).color;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: score ?? 0),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => Semantics(
        label: score == null ? caption : '$caption ${(score! * 100).round()} foiz',
        child: SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _RingPainter(value, color),
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(score == null ? '—' : '${(value * 100).round()}%',
                    style: TextStyle(fontSize: size * 0.22, fontWeight: FontWeight.w800, height: 1.1)),
                const SizedBox(height: 4),
                Text(caption, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.color);
  final double value;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.07;
    final rect = (Offset.zero & size).deflate(stroke);
    Paint arc(Color c, [double? width]) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width ?? stroke
      ..color = c;
    canvas.drawArc(rect, 0, math.pi * 2, false, arc(AppColors.bgDeep));
    final sweep = math.pi * 2 * value.clamp(0.0, 1.0);
    if (sweep > 0.01) {
      canvas.drawArc(rect, -math.pi / 2, sweep, false,
          arc(color.withValues(alpha: 0.45))..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
      canvas.drawArc(rect, -math.pi / 2, sweep, false, arc(color));
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.color != color;
}

void showMessage(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
