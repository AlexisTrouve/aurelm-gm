import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/chat_provider.dart';
import '../../screens/home/map_stage.dart';
import 'shell_tabs.dart';
import 'shell_top_bar.dart';
import 'turn_ribbon.dart';

/// The application frame: top bar, map stage + routed screens, turn ribbon.
///
/// WHAT (layout, mock-up s2):
///   ┌ ShellTopBar ─────────────────────────────────────┐
///   │ MapStage (map / map-less home)  ← always mounted  │
///   │   └ routed screen on top: full-frame, right       │
///   │     panel, or nothing (see shell_pages.dart)      │
///   └ TurnRibbon ──────────────────────────────────────┘
/// WHY the stage sits UNDER the navigator rather than being a route: a detail
/// panel must open over the live map without rebuilding it, and the map renderer
/// plugs into the stage (map_layer.dart), never into the router.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});

  /// Current router path (pushed routes included) — selects the lit tab.
  final String location;

  /// The shell navigator built by GoRouter.
  final Widget child;

  void _select(BuildContext context, WidgetRef ref, ShellTab tab) {
    // The agent tab resumes the open conversation when there is one, otherwise
    // lands on the session list (same rule as the old rail).
    if (tab.id == 'chat' && ref.read(chatProvider).sessionId != null) {
      context.go('/chat');
      return;
    }
    context.go(tab.route);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Column(
        children: [
          ShellTopBar(
            activeTabId: activeShellTabId(location),
            onSelect: (t) => _select(context, ref, t),
          ),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                const MapStage(),
                child,
              ],
            ),
          ),
          const TurnRibbon(),
        ],
      ),
    );
  }
}
