import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'ornate_divider.dart';

/// Serif section title underlined by a fading gold rule ("Chronique du lieu").
///
/// WHY a widget and not a TextStyle: the title and its ornament always travel
/// together; a [trailing] slot keeps actions (filters, "voir tout") aligned on
/// the title's baseline without each screen rebuilding the Row.
class GrimoireSectionTitle extends StatelessWidget {
  const GrimoireSectionTitle(this.title, {super.key, this.trailing, this.size = 24});

  final String title;
  final Widget? trailing;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontFamily: GrimoireFonts.serif,
                  fontWeight: FontWeight.w600,
                  fontSize: size,
                  height: 1.1,
                  color: scheme.primary,
                ),
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
        const SizedBox(height: 4),
        FadingRule(color: scheme.primary),
      ],
    );
  }
}
