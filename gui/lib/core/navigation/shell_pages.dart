import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../widgets/grimoire/grimoire.dart';

// ---------------------------------------------------------------------------
// Page kinds of the shell — how a routed screen sits relative to the map stage.
// ---------------------------------------------------------------------------
//
// The shell paints the map stage (map or map-less home) UNDER its navigator.
// Every route picks one of three page kinds:
//  - full-frame  → an ordinary opaque page: the screen covers the stage
//                  (browsers, graph, map editor, chat, settings…).
//  - panel       → a TRANSPARENT page: the screen is framed as a parchment sheet
//                  docked right; whatever is below (the stage, or the browser it
//                  was pushed from) stays visible AND interactive.
//  - home        → a transparent, empty page: the stage itself is the screen.
//
// WHY custom routes: a standard PageRoute, even non-opaque, inserts a modal
// barrier that swallows every pointer outside the page — the map under a detail
// panel would be painted but dead. [_PassThroughRoute] drops that barrier.

/// A full-frame screen: covers the map stage. No transition — tabs switch
/// instantly, as before the redesign. The screen's scaffold is made transparent
/// over the grimoire paper texture, so untouched screens already sit on the new
/// background while they wait for their own redesign.
Page<void> framePage(Widget child, {LocalKey? key}) =>
    NoTransitionPage<void>(key: key, child: _GrimoireFrame(child: child));

class _GrimoireFrame extends StatelessWidget {
  const _GrimoireFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GrimoireBackground(
      child: Theme(
        data: theme.copyWith(scaffoldBackgroundColor: Colors.transparent),
        child: child,
      ),
    );
  }
}

/// A detail screen docked in the right-hand parchment panel.
Page<void> panelPage(Widget child, {LocalKey? key}) =>
    _PassThroughPage(key: key, child: DetailPanel(child: child));

/// The map home: nothing over the stage.
Page<void> homePage({LocalKey? key}) =>
    _PassThroughPage(key: key, child: const SizedBox.shrink());

class _PassThroughPage extends Page<void> {
  const _PassThroughPage({super.key, required this.child});
  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => _PassThroughRoute(page: this);
}

/// Non-opaque route without a modal barrier, sliding in from the right.
class _PassThroughRoute extends PageRoute<void> {
  _PassThroughRoute({required _PassThroughPage page}) : super(settings: page);

  _PassThroughPage get _page => settings as _PassThroughPage;

  @override
  bool get opaque => false;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 160);

  // The whole point: no barrier, so pointers outside the panel reach the stage
  // (or the browser) underneath.
  @override
  Widget buildModalBarrier() => const SizedBox.shrink();

  @override
  Widget buildPage(BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation) =>
      _page.child;

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween(begin: const Offset(0.04, 0), end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  }
}

/// The right-hand grimoire panel hosting a detail screen.
///
/// HOW: the hosted screen keeps its own Scaffold/AppBar (this is a shell change,
/// not a screen rewrite); a local Theme makes its scaffold and app bar transparent
/// so the parchment shows through. Width tracks the window (≈36 %) within bounds
/// that keep both the map and the sheet usable.
class DetailPanel extends StatelessWidget {
  const DetailPanel({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(builder: (context, c) {
      final width = (c.maxWidth * 0.36).clamp(440.0, 640.0).clamp(0.0, c.maxWidth - 24);
      return Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 12, 12, 12),
          child: SizedBox(
            key: const ValueKey('shell-detail-panel'),
            width: width,
            child: ParchmentPanel(
              padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
              child: Theme(
                data: theme.copyWith(
                  scaffoldBackgroundColor: Colors.transparent,
                  appBarTheme: theme.appBarTheme.copyWith(
                    backgroundColor: Colors.transparent,
                  ),
                ),
                // Clip: hosted screens were laid out for a full window and may
                // scroll content under the frame's rounded corners.
                child: ClipRect(child: child),
              ),
            ),
          ),
        ),
      );
    });
  }
}
