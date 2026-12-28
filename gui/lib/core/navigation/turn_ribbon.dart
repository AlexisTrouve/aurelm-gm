import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/current_turn_provider.dart';
import '../theme/app_theme.dart';
import '../theme/grimoire_palette.dart';

/// The turn ribbon at the bottom of the shell: T1 … Tn, one stop per turn number.
///
/// WHAT: reads the real turns of the base ([ribbonTurnsProvider]) and publishes
/// the picked one in [currentTurnProvider]; tapping the picked stop again, or the
/// "présent" button, returns to the present (null).
/// HOW: stops share the width evenly while they fit; past that the track becomes
/// a horizontal list built in REVERSE so it opens on the latest turns (the
/// present), which is where the GM usually works.
class TurnRibbon extends ConsumerWidget {
  const TurnRibbon({super.key});

  static const double height = 66;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final turns = ref.watch(ribbonTurnsProvider).valueOrNull ?? const <int>[];
    final current = ref.watch(currentTurnProvider);

    void pick(int n) =>
        ref.read(currentTurnProvider.notifier).state = current == n ? null : n;

    return Container(
      height: height,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [GrimoireColors.abyss, GrimoireColors.charcoal],
        ),
        border: Border(top: BorderSide(color: GrimoireColors.goldDim)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          const Icon(Icons.auto_awesome, size: 16, color: GrimoireColors.gold),
          const SizedBox(width: 6),
          const Text(
            'Chronologie',
            style: TextStyle(
              fontFamily: GrimoireFonts.serif,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w500,
              fontSize: 20,
              color: GrimoireColors.goldBright,
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: turns.isEmpty
                ? const Text(
                    'Aucun tour dans la base',
                    style: TextStyle(color: GrimoireColors.inkFaint),
                  )
                : _Track(turns: turns, current: current, onPick: pick),
          ),
          const SizedBox(width: 12),
          _CurrentLabel(
            current: current,
            onPresent: () => ref.read(currentTurnProvider.notifier).state = null,
          ),
        ],
      ),
    );
  }
}

class _Track extends StatelessWidget {
  const _Track({required this.turns, required this.current, required this.onPick});

  final List<int> turns;
  final int? current;
  final ValueChanged<int> onPick;

  static const double _minStop = 52;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      Widget stop(int i, double width) => SizedBox(
            width: width,
            child: _Stop(
              number: turns[i],
              first: i == 0,
              last: i == turns.length - 1,
              selected: turns[i] == current,
              // No pick = the present: mark the latest stop as such.
              present: current == null && i == turns.length - 1,
              onTap: () => onPick(turns[i]),
            ),
          );

      if (turns.length * _minStop <= c.maxWidth) {
        final w = c.maxWidth / turns.length;
        return Row(children: [for (var i = 0; i < turns.length; i++) stop(i, w)]);
      }
      return ListView.builder(
        scrollDirection: Axis.horizontal,
        reverse: true,
        itemExtent: _minStop,
        itemCount: turns.length,
        itemBuilder: (_, k) => stop(turns.length - 1 - k, _minStop),
      );
    });
  }
}

class _Stop extends StatelessWidget {
  const _Stop({
    required this.number,
    required this.first,
    required this.last,
    required this.selected,
    required this.present,
    required this.onTap,
  });

  final int number;
  final bool first;
  final bool last;
  final bool selected;
  final bool present;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Tour $number',
      waitDuration: const Duration(milliseconds: 500),
      child: InkWell(
        key: ValueKey('turn-ribbon-T$number'),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: 24,
              width: double.infinity,
              child: CustomPaint(
                painter: _StopPainter(
                  first: first,
                  last: last,
                  selected: selected,
                  present: present,
                ),
              ),
            ),
            // Fixed height: the selected label is larger, and letting it grow the
            // column would lift this stop's line segment off its neighbours'.
            SizedBox(
              height: 22,
              child: Text(
                'T$number',
                style: TextStyle(
                  fontFamily: GrimoireFonts.serif,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  fontSize: selected ? 17 : 15,
                  color: selected ? GrimoireColors.goldBright : GrimoireColors.inkMuted,
                  fontFeatures: GrimoireFonts.liningFigures,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One segment of the ribbon line plus the stop's dot. Adjacent stops' segments
/// meet edge to edge, so the line reads as continuous.
class _StopPainter extends CustomPainter {
  const _StopPainter({
    required this.first,
    required this.last,
    required this.selected,
    required this.present,
  });

  final bool first;
  final bool last;
  final bool selected;
  final bool present;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final line = Paint()
      ..color = GrimoireColors.goldDim
      ..strokeWidth = 1.4;
    canvas.drawLine(Offset(first ? c.dx : 0, c.dy), Offset(last ? c.dx : size.width, c.dy), line);

    if (selected) {
      // Glowing gold bead — the mock-up's "you are here".
      canvas.drawCircle(
        c,
        11,
        Paint()
          ..color = GrimoireColors.goldBright.withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      canvas.drawCircle(c, 8, Paint()..color = GrimoireColors.goldBright);
      canvas.drawCircle(
        c,
        8,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = GrimoireColors.goldShadow,
      );
      return;
    }
    canvas.drawCircle(c, 4, Paint()..color = GrimoireColors.gold);
    if (present) {
      canvas.drawCircle(
        c,
        7.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = GrimoireColors.gold,
      );
    }
  }

  @override
  bool shouldRepaint(_StopPainter old) =>
      old.first != first || old.last != last || old.selected != selected || old.present != present;
}

class _CurrentLabel extends StatelessWidget {
  const _CurrentLabel({required this.current, required this.onPresent});

  final int? current;
  final VoidCallback onPresent;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          current == null ? 'Présent' : 'Tour courant : T$current',
          key: const ValueKey('turn-ribbon-current'),
          style: const TextStyle(
            fontFamily: GrimoireFonts.serif,
            fontWeight: FontWeight.w600,
            fontSize: 17,
            color: GrimoireColors.goldBright,
            fontFeatures: GrimoireFonts.liningFigures,
          ),
        ),
        if (current != null)
          IconButton(
            key: const ValueKey('turn-ribbon-present'),
            tooltip: 'Revenir au présent',
            iconSize: 18,
            color: GrimoireColors.gold,
            onPressed: onPresent,
            icon: const Icon(Icons.fast_forward),
          ),
      ],
    );
  }
}
