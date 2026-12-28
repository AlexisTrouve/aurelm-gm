import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/grimoire_palette.dart';
import '../../../models/map_overlay.dart';
import 'event_kind.dart';
import 'map_medallion.dart';

/// The events of one spot: engraved sign, turn tag, count.
class EventMarker extends StatelessWidget {
  const EventMarker({
    super.key,
    required this.events,
    required this.pickedTurn,
    required this.onTap,
  });

  /// Most relevant first; the first one gives the sign and the turn tag.
  final List<MapEvent> events;

  /// Turn picked on the ribbon, null in the present.
  final int? pickedTurn;
  final VoidCallback onTap;

  static const Size size = Size(72, 68);

  /// It happened on the picked turn: this is what the GM is looking for.
  bool get highlighted => pickedTurn != null && events.first.turnNumber == pickedTurn;

  @override
  Widget build(BuildContext context) {
    final lead = events.first;
    final kind = EventKind.of(lead.type);
    // On a past turn, what happened earlier steps back behind that turn's events.
    final faded = pickedTurn != null && !highlighted;
    return _Tappable(
      label: events.length == 1 ? kind.label : '${events.length} événements',
      onTap: onTap,
      child: SizedBox.fromSize(
        size: size,
        child: Opacity(
          opacity: faded ? 0.7 : 1,
          child: Stack(
            alignment: Alignment.bottomCenter,
            clipBehavior: Clip.none,
            children: [
              if (highlighted) const Positioned(top: -5, child: _Ring()),
              Positioned(
                bottom: 16,
                child: EventGlyph(kind: kind, size: faded ? 40 : 50),
              ),
              if (lead.turnNumber != null)
                _Tag(text: 'T${lead.turnNumber}', bright: highlighted),
              if (events.length > 1)
                Positioned(top: 0, right: 4, child: _Count(events.length)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A named place: the small medallion of its kind and, room permitting, its name on parchment.
class PlaceMarker extends StatelessWidget {
  const PlaceMarker({super.key, required this.place, required this.named, this.onTap});

  final MapPlace place;
  final bool named;

  /// Null when the place has no sheet to open.
  final VoidCallback? onTap;

  /// Longer names are cut; the full one shows on hover.
  static const double maxWidth = 240;

  static const double iconSize = 34;

  @override
  Widget build(BuildContext context) => _Tappable(
        label: place.name,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MapMedallion(name: place.kind.iconName, size: iconSize, own: place.icon),
            if (named) ...[
              const SizedBox(height: 2),
              _Tag(text: place.name, fontSize: 16),
            ],
          ],
        ),
      );
}

/// An entity's pawn: a dark wax disc with the GM's icon, or its initial.
class TokenMarker extends StatelessWidget {
  const TokenMarker({super.key, required this.token, required this.onTap});

  final MapToken token;
  final VoidCallback onTap;

  static const double size = 30;

  @override
  Widget build(BuildContext context) => _Tappable(
        label: token.name,
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          clipBehavior: Clip.antiAlias,
          foregroundDecoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: GrimoireColors.goldBright, width: 2),
          ),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: GrimoireColors.charcoal,
            boxShadow: [BoxShadow(color: Colors.black87, blurRadius: 6, offset: Offset(0, 2))],
          ),
          child: token.image != null
              ? Image.memory(token.image!,
                  width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true)
              : Text(
                  token.name.characters.first.toUpperCase(),
                  style: const TextStyle(
                    fontFamily: GrimoireFonts.serif,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    height: 1,
                    color: GrimoireColors.goldBright,
                  ),
                ),
        ),
      );
}

/// Shared behaviour of the markers: name on hover, click, accessible label.
class _Tappable extends StatelessWidget {
  const _Tappable({required this.label, required this.onTap, required this.child});

  final String label;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: label,
        waitDuration: const Duration(milliseconds: 400),
        excludeFromSemantics: true,
        child: Semantics(
          button: onTap != null,
          label: label,
          child: MouseRegion(
            cursor: onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: ExcludeSemantics(child: child),
            ),
          ),
        ),
      );
}

/// Parchment tag with ink text, as on the mock-up.
class _Tag extends StatelessWidget {
  const _Tag({required this.text, this.bright = false, this.fontSize = 14});

  final String text;
  final bool bright;
  final double fontSize;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        decoration: BoxDecoration(
          color: bright ? GrimoireColors.goldBright : GrimoireColors.parchmentLight,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(color: GrimoireColors.goldDim),
          boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 5)],
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: GrimoireFonts.serif,
            fontWeight: FontWeight.w700,
            fontSize: fontSize,
            height: 1.1,
            color: GrimoireColors.inkDark,
            fontFeatures: GrimoireFonts.liningFigures,
          ),
        ),
      );
}

class _Count extends StatelessWidget {
  const _Count(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 18),
        height: 18,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: GrimoireColors.waxRed,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: GrimoireColors.parchmentLight),
        ),
        child: Text(
          '$count',
          style: const TextStyle(
            fontSize: 10.5,
            height: 1,
            fontWeight: FontWeight.w700,
            color: GrimoireColors.parchmentPale,
          ),
        ),
      );
}

/// Gold ring around the events of the picked turn. A plain glow would drown in the
/// dark halo that detaches the signs from the terrain.
class _Ring extends StatelessWidget {
  const _Ring();

  @override
  Widget build(BuildContext context) => Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: GrimoireColors.abyss.withValues(alpha: 0.35),
          border: Border.all(color: GrimoireColors.goldBright, width: 2.5),
          boxShadow: [
            BoxShadow(color: GrimoireColors.goldBright.withValues(alpha: 0.6), blurRadius: 12),
          ],
        ),
      );
}
