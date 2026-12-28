import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/grimoire_palette.dart';

/// Eight-point compass rose — Aurelm's emblem next to the wordmark.
///
/// HOW: four long and four short kite-shaped rays, each split into a lit and a
/// shaded half (the classic engraved compass look), plus a centre ring.
class CompassEmblem extends StatelessWidget {
  const CompassEmblem({super.key, this.size = 30});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: const CustomPaint(painter: _CompassPainter()),
      );
}

class _CompassPainter extends CustomPainter {
  const _CompassPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final lit = Paint()..color = GrimoireColors.goldBright;
    final shade = Paint()..color = GrimoireColors.goldDim;
    for (var k = 0; k < 8; k++) {
      final long = k.isEven;
      final len = long ? r : r * 0.62;
      final width = long ? r * 0.2 : r * 0.14;
      final a = k * math.pi / 4 - math.pi / 2;
      final tip = c + Offset(math.cos(a), math.sin(a)) * len;
      final left = c + Offset(math.cos(a - math.pi / 2), math.sin(a - math.pi / 2)) * width;
      final right = c + Offset(math.cos(a + math.pi / 2), math.sin(a + math.pi / 2)) * width;
      canvas.drawPath(Path()..moveTo(c.dx, c.dy)..lineTo(left.dx, left.dy)..lineTo(tip.dx, tip.dy)..close(), lit);
      canvas.drawPath(Path()..moveTo(c.dx, c.dy)..lineTo(right.dx, right.dy)..lineTo(tip.dx, tip.dy)..close(), shade);
    }
    canvas.drawCircle(
      c,
      r * 0.42,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = GrimoireColors.gold,
    );
    canvas.drawCircle(c, r * 0.1, Paint()..color = GrimoireColors.abyss);
  }

  @override
  bool shouldRepaint(_CompassPainter old) => false;
}
