import 'package:flutter/material.dart';

import '../../widgets/grimoire/grimoire.dart';
import '../theme/app_theme.dart';
import '../theme/grimoire_palette.dart';
import 'shell_tabs.dart';

/// The shell's top bar: emblem + "Aurelm" wordmark, text tabs, icon actions.
///
/// WHY tabs on top instead of the old left rail: the centre is now the map, and a
/// horizontal bar leaves it the full width (mock-up s2).
/// HOW: when the window is too narrow for labelled tabs, they collapse to icons
/// with tooltips rather than overflow — the minimum window is 900 px wide.
class ShellTopBar extends StatelessWidget {
  const ShellTopBar({super.key, required this.activeTabId, required this.onSelect});

  final String activeTabId;
  final ValueChanged<ShellTab> onSelect;

  static const double height = 58;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [GrimoireColors.charcoalRaised, GrimoireColors.abyss],
        ),
        border: Border(bottom: BorderSide(color: GrimoireColors.goldDim)),
        boxShadow: [BoxShadow(color: Colors.black54, blurRadius: 10, offset: Offset(0, 2))],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          const CompassEmblem(size: 30),
          const SizedBox(width: 10),
          const Text(
            'Aurelm',
            style: TextStyle(
              fontFamily: GrimoireFonts.serif,
              fontWeight: FontWeight.w600,
              fontSize: 30,
              height: 1,
              color: GrimoireColors.goldBright,
            ),
          ),
          const SizedBox(width: 16),
          Container(width: 1, height: 30, color: GrimoireColors.goldDim),
          const SizedBox(width: 10),
          Expanded(
            child: LayoutBuilder(builder: (context, c) {
              // ~124 px per labelled tab; below that, icons only.
              final compact = c.maxWidth < shellTabs.length * 124;
              return Row(
                children: [
                  for (final t in shellTabs)
                    _TabButton(
                      tab: t,
                      selected: t.id == activeTabId,
                      compact: compact,
                      onTap: () => onSelect(t),
                    ),
                ],
              );
            }),
          ),
          for (final a in shellActions)
            _TabButton(
              tab: a,
              selected: a.id == activeTabId,
              compact: true,
              onTap: () => onSelect(a),
            ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.tab,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  final ShellTab tab;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? GrimoireColors.goldBright : GrimoireColors.inkMuted;
    final button = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: InkWell(
        key: ValueKey('shell-tab-${tab.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        hoverColor: GrimoireColors.goldShadow.withValues(alpha: 0.35),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: selected ? GrimoireColors.gold : Colors.transparent,
              width: 1.2,
            ),
            gradient: selected
                ? LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      GrimoireColors.goldShadow,
                      GrimoireColors.goldShadow.withValues(alpha: 0.25),
                    ],
                  )
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(tab.icon, size: 19, color: color),
              if (!compact) ...[
                const SizedBox(width: 8),
                Text(
                  tab.label,
                  style: TextStyle(
                    fontFamily: GrimoireFonts.serif,
                    fontWeight: FontWeight.w600,
                    fontSize: 18,
                    color: color,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return compact ? Tooltip(message: tab.label, child: button) : button;
  }
}
