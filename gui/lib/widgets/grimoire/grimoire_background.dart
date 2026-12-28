import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/grimoire_palette.dart';

/// Discreet aged-paper texture behind grimoire screens (and the map-less home).
///
/// WHAT: a radial vignette plus a sprinkle of faint specks and fibres.
/// WHY procedural: a full-window texture bitmap would weigh megabytes and scale
/// badly; a seeded random field is a few hundred draw calls painted ONCE (the
/// painter never repaints unless the size or brightness changes, and the
/// [RepaintBoundary] caches it as a layer).
/// HOW: the [math.Random] seed is fixed, so the texture is identical on every
/// launch and in screenshots — no "flicker" between rebuilds.
class GrimoireBackground extends StatelessWidget {
  const GrimoireBackground({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return RepaintBoundary(
      child: CustomPaint(
        painter: _PaperPainter(dark: dark),
        child: child ?? const SizedBox.expand(),
      ),
    );
  }
}

class _PaperPainter extends CustomPainter {
  const _PaperPainter({required this.dark});
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.2),
          radius: 1.1,
          colors: dark
              ? const [GrimoireColors.charcoalHigh, GrimoireColors.charcoal, GrimoireColors.abyss]
              : const [GrimoireColors.parchmentPale, GrimoireColors.parchmentLight, Color(0xFFD8C49A)],
          stops: const [0, 0.6, 1],
        ).createShader(rect),
    );

    final rnd = math.Random(1337);
    final speck = Paint();
    final ink = dark ? GrimoireColors.goldBright : GrimoireColors.inkDark;
    // Density scales with the area so a small and a maximised window look alike.
    final specks = (size.width * size.height / 2600).clamp(0, 1600).toInt();
    for (var i = 0; i < specks; i++) {
      speck.color = ink.withValues(alpha: 0.015 + rnd.nextDouble() * 0.035);
      canvas.drawCircle(
        Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height),
        0.4 + rnd.nextDouble() * 1.1,
        speck,
      );
    }
    final fibre = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6;
    for (var i = 0; i < specks ~/ 20; i++) {
      fibre.color = ink.withValues(alpha: 0.02 + rnd.nextDouble() * 0.025);
      final start = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
      final len = 20 + rnd.nextDouble() * 70;
      final angle = (rnd.nextDouble() - 0.5) * 0.6;
      final end = start + Offset(math.cos(angle) * len, math.sin(angle) * len);
      final ctrl = Offset.lerp(start, end, 0.5)! + Offset(0, (rnd.nextDouble() - 0.5) * 10);
      canvas.drawPath(
        Path()
          ..moveTo(start.dx, start.dy)
          ..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy),
        fibre,
      );
    }
  }

  @override
  bool shouldRepaint(_PaperPainter old) => old.dark != dark;
}
