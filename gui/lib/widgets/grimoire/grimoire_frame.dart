import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/grimoire_palette.dart';

/// Gold double filet with corner flourishes — the frame of every grimoire panel.
///
/// WHAT: an outer gold rule, an inner fainter rule, and at each corner a small
/// lozenge with two curls, as on the mock-ups' parchment sheets.
/// WHY painted (not a 9-patch bitmap): it stays crisp at any DPI and any panel
/// size, costs no asset weight, and recolours with the palette.
/// HOW: everything is drawn relative to [inset] from the edges; the corner motif is
/// drawn once for the top-left corner and mirrored to the other three with canvas
/// transforms, so the four corners are guaranteed identical.
class GrimoireFramePainter extends CustomPainter {
  const GrimoireFramePainter({
    this.color = GrimoireColors.gold,
    this.inset = 6,
    this.ornamentSize = 14,
  });

  final Color color;
  final double inset;
  final double ornamentSize;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final inner = Paint()
      ..color = color.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    final o = Rect.fromLTWH(inset, inset, size.width - 2 * inset, size.height - 2 * inset);
    final i = o.deflate(4);
    // Rules stop short of the corners so the flourish sits in a clean gap.
    final gap = ornamentSize * 0.9;
    _brokenRect(canvas, o, gap, outer);
    _brokenRect(canvas, i, gap - 4, inner);

    final orn = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = color;
    for (var k = 0; k < 4; k++) {
      canvas.save();
      // Mirror the top-left motif onto each corner.
      final dx = (k == 1 || k == 2) ? size.width : 0.0;
      final dy = (k >= 2) ? size.height : 0.0;
      canvas.translate(dx, dy);
      canvas.scale(dx == 0 ? 1 : -1, dy == 0 ? 1 : -1);
      _corner(canvas, Offset(inset, inset), orn, fill);
      canvas.restore();
    }
  }

  void _brokenRect(Canvas c, Rect r, double gap, Paint p) {
    c.drawLine(Offset(r.left + gap, r.top), Offset(r.right - gap, r.top), p);
    c.drawLine(Offset(r.left + gap, r.bottom), Offset(r.right - gap, r.bottom), p);
    c.drawLine(Offset(r.left, r.top + gap), Offset(r.left, r.bottom - gap), p);
    c.drawLine(Offset(r.right, r.top + gap), Offset(r.right, r.bottom - gap), p);
  }

  void _corner(Canvas c, Offset o, Paint stroke, Paint fill) {
    final s = ornamentSize;
    // Lozenge at the very corner.
    final d = Path()
      ..moveTo(o.dx + s * 0.32, o.dy)
      ..lineTo(o.dx + s * 0.64, o.dy + s * 0.32)
      ..lineTo(o.dx + s * 0.32, o.dy + s * 0.64)
      ..lineTo(o.dx, o.dy + s * 0.32)
      ..close();
    c.drawPath(d, fill);
    // Two curls leaving the lozenge along each edge, ending in the rule gap.
    c.drawArc(Rect.fromLTWH(o.dx + s * 0.5, o.dy - s * 0.18, s * 0.7, s * 0.7),
        math.pi * 0.9, math.pi * 0.85, false, stroke);
    c.drawArc(Rect.fromLTWH(o.dx - s * 0.18, o.dy + s * 0.5, s * 0.7, s * 0.7),
        -math.pi * 0.25, -math.pi * 0.85, false, stroke);
  }

  @override
  bool shouldRepaint(GrimoireFramePainter old) =>
      old.color != color || old.inset != inset || old.ornamentSize != ornamentSize;
}
