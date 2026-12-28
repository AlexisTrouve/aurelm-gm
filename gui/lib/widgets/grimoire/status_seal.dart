import 'package:flutter/material.dart';

import '../../core/theme/grimoire_palette.dart';

/// Semantic tone of a [StatusSeal] — mapped to a wax colour.
enum SealTone {
  neutral(GrimoireColors.gold),
  active(GrimoireColors.waxAmber),
  success(GrimoireColors.waxGreen),
  danger(GrimoireColors.waxRed),
  info(GrimoireColors.waxBlue);

  const SealTone(this.wax);
  final Color wax;
}

/// Status pill stamped with a small wax seal ("En cours", "Critique"…).
///
/// WHAT: an outlined pill in the tone's colour, led by a painted wax disc.
/// WHY: thread/subject statuses were plain Material chips; the seal carries the
/// status at a glance (colour) while the label keeps it explicit (text), so the
/// colour is never the only signal.
class StatusSeal extends StatelessWidget {
  const StatusSeal({super.key, required this.label, this.tone = SealTone.neutral});

  final String label;
  final SealTone tone;

  @override
  Widget build(BuildContext context) {
    // Shift the wax tone away from the paper: lighter on dark, darker on light.
    final contrast =
        Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black;
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 3, 12, 3),
      decoration: BoxDecoration(
        color: tone.wax.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tone.wax.withValues(alpha: 0.85)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 16,
            child: CustomPaint(painter: _WaxPainter(tone.wax)),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color.lerp(tone.wax, contrast, 0.35),
            ),
          ),
        ],
      ),
    );
  }
}

/// Wax disc: radial shading for relief + an embossed inner ring.
class _WaxPainter extends CustomPainter {
  const _WaxPainter(this.wax);
  final Color wax;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.35),
          colors: [Color.lerp(wax, Colors.white, 0.3)!, wax, Color.lerp(wax, Colors.black, 0.45)!],
          stops: const [0, 0.55, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(
      c,
      r * 0.55,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Color.lerp(wax, Colors.black, 0.35)!,
    );
  }

  @override
  bool shouldRepaint(_WaxPainter old) => old.wax != wax;
}
