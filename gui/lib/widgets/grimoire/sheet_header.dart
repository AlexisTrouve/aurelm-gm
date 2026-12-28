import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/grimoire_palette.dart';
import 'ornate_divider.dart';

/// Header of a detail sheet: a discreet toolbar, the engraved title under it, and
/// a wax-red pennant carrying the sheet's [emblem].
///
/// WHY not an AppBar: in a 440 px panel an AppBar makes the title share its line
/// with the actions, so any real name gets cut. Here the title owns its line.
class SheetHeader extends StatelessWidget {
  const SheetHeader({
    super.key,
    required this.title,
    required this.leading,
    this.actions = const [],
    this.emblem,
  });

  final String title;
  final Widget leading;
  final List<Widget> actions;

  /// Glyph on the pennant; no pennant when null.
  final IconData? emblem;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [leading, const Spacer(), ...actions]),
                    const SizedBox(height: 2),
                    Tooltip(
                      message: title,
                      waitDuration: const Duration(milliseconds: 700),
                      child: Text(
                        title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: GrimoireFonts.serif,
                          fontWeight: FontWeight.w700,
                          // Long names step down instead of eating the sheet.
                          fontSize: title.length > 26 ? 27 : 34,
                          height: 1.08,
                          color: scheme.primary,
                          fontFeatures: GrimoireFonts.liningFigures,
                          // One-pixel relief: the letters look cut in the paper.
                          shadows: [
                            Shadow(
                              offset: const Offset(0, 1),
                              color: dark ? Colors.black : Colors.white70,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (emblem != null) ...[
                const SizedBox(width: 10),
                Pennant(icon: emblem!),
              ],
            ],
          ),
          const SizedBox(height: 4),
          OrnateDivider(height: 14, color: scheme.primary),
        ],
      ),
    );
  }
}

/// Compact toolbar button of a [SheetHeader]: ink-coloured, or [activeColor] when
/// the state it toggles is on.
class SheetAction extends StatelessWidget {
  const SheetAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.activeColor,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) => IconButton(
        icon: Icon(icon),
        iconSize: 19,
        color: activeColor ?? Theme.of(context).colorScheme.onSurfaceVariant,
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 36, height: 36),
        style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        onPressed: onPressed,
      );
}

/// A swallow-tailed red ribbon with a gold rim, hanging from the top of a sheet.
class Pennant extends StatelessWidget {
  const Pennant({super.key, required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 42,
        height: 64,
        child: CustomPaint(
          painter: const _PennantPainter(),
          child: Align(
            alignment: const Alignment(0, -0.35),
            child: Icon(icon, size: 22, color: GrimoireColors.goldBright),
          ),
        ),
      );
}

class _PennantPainter extends CustomPainter {
  const _PennantPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width / 2, size.height - 13)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawShadow(path, Colors.black, 3, false);
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF5C1B14), Color(0xFF8E2F24)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = GrimoireColors.gold,
    );
  }

  @override
  bool shouldRepaint(_PennantPainter old) => false;
}
