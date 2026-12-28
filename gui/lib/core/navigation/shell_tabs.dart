import 'package:flutter/material.dart';

/// One destination of the shell's top bar.
///
/// WHAT: id (stable key for tests: `shell-tab-<id>`), label, icon, target route and
/// the route prefixes that light the tab up.
/// WHY a table: the old NavigationRail kept icons, routes and the "which index is
/// selected" ladder in three parallel lists that had to stay in sync by hand.
@immutable
class ShellTab {
  const ShellTab({
    required this.id,
    required this.label,
    required this.icon,
    required this.route,
    this.prefixes = const [],
  });

  final String id;
  final String label;
  final IconData icon;
  final String route;

  /// Route prefixes owned by this tab (its detail routes included, so a panel
  /// opened from the tab keeps the tab lit).
  final List<String> prefixes;

  bool owns(String path) => prefixes.any(path.startsWith);
}

/// Text tabs, left to right.
const shellTabs = <ShellTab>[
  ShellTab(id: 'home', label: 'Carte', icon: Icons.public, route: '/'),
  ShellTab(
    id: 'dashboard',
    label: 'Tableau',
    icon: Icons.space_dashboard_outlined,
    route: '/dashboard',
    prefixes: ['/dashboard', '/civs/alias-resolver'],
  ),
  ShellTab(
    id: 'entities',
    label: 'Codex',
    icon: Icons.auto_stories_outlined,
    route: '/entities',
    prefixes: ['/entities'],
  ),
  ShellTab(
    id: 'timeline',
    label: 'Chronique',
    icon: Icons.history_edu_outlined,
    route: '/timeline',
    prefixes: ['/timeline', '/turns'],
  ),
  ShellTab(
    id: 'subjects',
    label: 'Intrigues',
    icon: Icons.gesture_outlined,
    route: '/subjects',
    prefixes: ['/subjects'],
  ),
  ShellTab(
    id: 'relations',
    label: 'Factions',
    icon: Icons.groups_outlined,
    route: '/civs/relations',
    prefixes: ['/civs/relations'],
  ),
  ShellTab(
    id: 'graph',
    label: 'Graphe',
    icon: Icons.hub_outlined,
    route: '/graph',
    prefixes: ['/graph'],
  ),
  ShellTab(
    id: 'maps',
    label: 'Atelier',
    icon: Icons.edit_location_alt_outlined,
    route: '/map',
    prefixes: ['/map'],
  ),
];

/// Icon-only actions at the right end of the bar.
const shellActions = <ShellTab>[
  ShellTab(
    id: 'chat',
    label: 'Agent',
    icon: Icons.forum_outlined,
    route: '/chat/sessions',
    prefixes: ['/chat'],
  ),
  ShellTab(
    id: 'settings',
    label: 'Paramètres',
    icon: Icons.settings_outlined,
    route: '/settings',
    prefixes: ['/settings', '/agent-memory', '/trash'],
  ),
];

/// The tab or action lit for [path]; anything unclaimed (home, `/civs/:id`)
/// belongs to the map home.
String activeShellTabId(String path) {
  for (final t in [...shellTabs, ...shellActions]) {
    if (t.owns(path)) return t.id;
  }
  return 'home';
}
