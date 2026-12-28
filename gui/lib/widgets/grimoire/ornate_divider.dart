import 'package:flutter/material.dart';

import '../../core/theme/grimoire_palette.dart';

/// Ornate gold separator: rules fading out from a central lozenge with dots.
///
/// WHAT: the "—◆—" flourish placed between sections in the mock-ups.
/// WHY painted: a thin gradient rule + lozenge is a few path ops; an image would
/// blur when stretched to arbitrary widths.
class OrnateDivider extends StatelessWidget {
  const OrnateDivider({super.key, this.height = 18, this.color = GrimoireColors.gold});

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _OrnatePainter(color)),
      );
}

class _OrnatePainter extends CustomPainter {
  const _OrnatePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final cx = size.width / 2;
    const lozenge = 5.0;
    // Each half-rule fades towards the outside edge.
    for (final dir in [-1.0, 1.0]) {
      final start = Offset(cx + dir * (lozenge + 10), cy);
      final end = Offset(dir < 0 ? 0 : size.width, cy);
      final paint = Paint()
        ..strokeWidth = 1
        ..shader = LinearGradient(colors: [color, color.withValues(alpha: 0)])
            .createShader(Rect.fromPoints(start, end));
      canvas.drawLine(start, end, paint);
      // Small dot between the lozenge and the rule.
      canvas.drawCircle(Offset(cx + dir * (lozenge + 5), cy), 1.6, Paint()..color = color);
    }
    final d = Path()
      ..moveTo(cx, cy - lozenge)
      ..lineTo(cx + lozenge, cy)
      ..lineTo(cx, cy + lozenge)
      ..lineTo(cx - lozenge, cy)
      ..close();
    canvas.drawPath(d, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_OrnatePainter old) => old.color != color;
}

/// A left-anchored rule that fades out to the right, with a lozenge at its start.
/// Used under section titles (the title "underline" of the mock-ups).
class FadingRule extends StatelessWidget {
  const FadingRule({super.key, this.color = GrimoireColors.gold});
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 8,
        width: double.infinity,
        child: CustomPaint(painter: _FadingRulePainter(color)),
      );
}

class _FadingRulePainter extends CustomPainter {
  const _FadingRulePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final d = Path()
      ..moveTo(0, cy)
      ..lineTo(3.5, cy - 3.5)
      ..lineTo(7, cy)
      ..lineTo(3.5, cy + 3.5)
      ..close();
    canvas.drawPath(d, Paint()..color = color);
    final start = Offset(10, cy);
    final end = Offset(size.width, cy);
    canvas.drawLine(
      start,
      end,
      Paint()
        ..strokeWidth = 1
        ..shader = LinearGradient(colors: [color, color.withValues(alpha: 0)])
            .createShader(Rect.fromPoints(start, end)),
    );
  }

  @override
  bool shouldRepaint(_FadingRulePainter old) => old.color != color;
}
