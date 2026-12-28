import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../screens/dashboard/dashboard_screen.dart';
import '../../screens/civilization/civ_detail_screen.dart';
import '../../screens/civilization/civ_alias_resolver_screen.dart';
import '../../screens/civilization/civ_relations_screen.dart';
import '../../screens/civilization/civ_relation_detail_screen.dart';
import '../../screens/entities/entity_browser_screen.dart';
import '../../screens/entities/entity_detail_screen.dart';
import '../../screens/entities/disabled_entities_screen.dart';
import '../../screens/timeline/timeline_screen.dart';
import '../../screens/timeline/turn_detail_screen.dart';
import '../../screens/graph/graph_screen.dart';
import '../../screens/settings/settings_screen.dart';
import '../../screens/settings/agent_memory_screen.dart';
import '../../screens/settings/trash_screen.dart';
import '../../screens/subjects/subject_browser_screen.dart';
import '../../screens/subjects/subject_detail_screen.dart';
import '../../screens/chat/chat_screen.dart';
import '../../screens/chat/chat_sessions_screen.dart';
import '../../screens/map/map_screen.dart';
import '../navigation/app_shell.dart';
import '../navigation/shell_pages.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _shellNavigatorKey = GlobalKey<NavigatorState>();

/// Routes. Each one picks how it sits on the map stage (see shell_pages.dart):
/// `homePage` (the stage itself), `panelPage` (detail sheet docked right, stage
/// or browser visible behind) or `framePage` (full-frame screen).
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/',
    routes: [
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        // The delegate's configuration includes imperatively pushed routes, so a
        // detail panel pushed from a browser keeps that browser's tab lit.
        builder: (context, state, child) => AppShell(
          location: GoRouter.of(context).routerDelegate.currentConfiguration.uri.path,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/',
            pageBuilder: (context, state) => homePage(key: state.pageKey),
          ),
          GoRoute(
            path: '/dashboard',
            pageBuilder: (context, state) =>
                framePage(const DashboardScreen(), key: state.pageKey),
          ),
          GoRoute(
            path: '/civs/relations',
            pageBuilder: (context, state) {
              // Optional focusCivId — highlights a specific civ in the graph
              final extra = state.extra as Map<String, dynamic>?;
              final focusCivId = extra?['focusCivId'] as int?;
              return framePage(CivRelationsScreen(focusCivId: focusCivId),
                  key: state.pageKey);
            },
          ),
          GoRoute(
            path: '/civs/relations/:id',
            pageBuilder: (context, state) {
              final id = int.parse(state.pathParameters['id']!);
              return panelPage(CivRelationDetailScreen(relationId: id),
                  key: state.pageKey);
            },
          ),
          GoRoute(
            path: '/civs/alias-resolver',
            pageBuilder: (context, state) =>
                framePage(const CivAliasResolverScreen(), key: state.pageKey),
          ),
          GoRoute(
            path: '/agent-memory',
            pageBuilder: (context, state) =>
                framePage(const AgentMemoryScreen(), key: state.pageKey),
          ),
          GoRoute(
            path: '/trash',
            pageBuilder: (context, state) =>
                framePage(const TrashScreen(), key: state.pageKey),
          ),
          GoRoute(
            path: '/civs/:id',
            pageBuilder: (context, state) {
              final id = int.parse(state.pathParameters['id']!);
              return panelPage(CivDetailScreen(civId: id), key: state.pageKey);
            },
          ),
          GoRoute(
            path: '/entities',
            pageBuilder: (context, state) =>
                framePage(const EntityBrowserScreen(), key: state.pageKey),
          ),
          GoRoute(
            path: '/entities/disabled',
            pageBuilder: (context, state) =>
                framePage(const DisabledEntitiesScreen(), key: state.pageKey),
          ),
          GoRoute(
            path: '/entities/:id',
            pageBuilder: (context, state) {
              final id = int.parse(state.pathParameters['id']!);
              return panelPage(EntityDetailScreen(entityId: id), key: state.pageKey);
            },
          ),
          GoRoute(
            path: '/timeline',
            pageBuilder: (context, state) =>
                framePage(const TimelineScreen(), key: state.pageKey),
          ),
          GoRoute(
            path: '/turns/:id',
            pageBuilder: (context, state) {
              final id = int.parse(state.pathParameters['id']!);
              // Optional highlight param: passed via context.push extra {'highlight': 'EntityName'}
              final extra = state.extra as Map<String, dynamic>?;
              final highlight = extra?['highlight'] as String?;
              return panelPage(TurnDetailScreen(turnId: id, highlightText: highlight),
                  key: state.pageKey);
            },
          ),
          GoRoute(
            path: '/graph',
            pageBuilder: (context, state) {
              final extra = state.extra as Map<String, dynamic>?;
              final entityId = extra?['entityId'] as int?;
              return framePage(GraphScreen(initialEntityId: entityId),
                  key: state.pageKey);
            },
          ),
          GoRoute(
            path: '/subjects',
            pageBuilder: (context, state) =>
                framePage(const SubjectBrowserScreen(), key: state.pageKey),
          ),
          GoRoute(
            path: '/subjects/:id',
            pageBuilder: (context, state) {
              final id = int.parse(state.pathParameters['id']!);
              return panelPage(SubjectDetailScreen(subjectId: id), key: state.pageKey);
            },
          ),
          GoRoute(
            path: '/map',
            pageBuilder: (context, state) =>
                framePage(const MapScreen(), key: state.pageKey),
          ),
          GoRoute(
            path: '/chat/sessions',
            pageBuilder: (context, state) =>
                framePage(const ChatSessionsScreen(), key: state.pageKey),
          ),
          GoRoute(
            path: '/chat',
            pageBuilder: (context, state) {
              // Optionally accept a sessionId via extra parameter
              final sessionId = state.extra as String?;
              return framePage(ChatScreen(initialSessionId: sessionId),
                  key: state.pageKey);
            },
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (context, state) =>
                framePage(const SettingsScreen(), key: state.pageKey),
          ),
        ],
      ),
    ],
  );
});
