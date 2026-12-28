import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Lets the pointer reach the widget underneath as well as [child].
///
/// WHY: the markers float over the map viewer. A plain overlay would swallow the
/// wheel and the drag whenever the pointer rests on a marker — precisely where the
/// GM zooms in. A click still goes to the marker alone: it sits deeper in the
/// hit-test path, so it wins the tap over the map.
/// HOW: the child is hit-tested normally (its entries are recorded), then the hit
/// is reported as a miss, so the parent Stack carries on to the layer below.
class HitThrough extends SingleChildRenderObjectWidget {
  const HitThrough({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderHitThrough();
}

class _RenderHitThrough extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    super.hitTest(result, position: position);
    return false;
  }
}
