import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

class EntityTypeIcon extends StatelessWidget {
  final String entityType;
  final double size;

  const EntityTypeIcon({
    super.key,
    required this.entityType,
    this.size = 20,
  });

  /// Glyph of [type], for callers that draw it in their own colour.
  static IconData iconFor(String type) => _icons[type] ?? Icons.help_outline;

  static const Map<String, IconData> _icons = {
    'person':       Icons.person,
    'place':        Icons.place,
    'technology':   Icons.build,
    'institution':  Icons.account_balance,
    'resource':     Icons.inventory_2,
    'creature':     Icons.pets,
    'event':        Icons.event,
    'civilization': Icons.public,       // globe
    'caste':        Icons.layers,       // social stratification
    'belief':       Icons.self_improvement, // spirituality/philosophy
  };

  @override
  Widget build(BuildContext context) {
    return Icon(
      iconFor(entityType),
      size: size,
      color: AppColors.entityColor(entityType),
    );
  }
}
