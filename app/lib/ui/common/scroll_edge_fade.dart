// Soft edges on a sheet's scrolling body: an edge fades only while there is
// more to scroll past it, so content at rest is never dimmed and non-overflowing
// lists allocate no compositing mask layer.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/motion.dart';
import '../theme/surfaces.dart';
import 'edge_fade.dart';

class ScrollEdgeFade extends StatefulWidget {
  const ScrollEdgeFade({super.key, required this.child});

  final Widget child;

  /// How deep an edge fades once there is that much more past it.
  static const extent = 12.0;

  @override
  State<ScrollEdgeFade> createState() => _ScrollEdgeFadeState();
}

class _ScrollEdgeFadeState extends State<ScrollEdgeFade> {
  double _top = 0;
  double _bottom = 0;

  static double _edge(double extent) => extent < 1 ? 0 : math.min(extent / ScrollEdgeFade.extent, 1);

  bool _onScroll(ScrollMetrics metrics, int depth, bool fade) {
    if (depth != 0 || metrics.axis != Axis.vertical) return false;
    final top = _edge(metrics.extentBefore);
    final bottom = _edge(metrics.extentAfter);
    if (top != _top || bottom != _bottom) {
      void update() {
        _top = top;
        _bottom = bottom;
      }

      if (fade) {
        setState(update);
      } else {
        update();
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    // A 12 dp fade otherwise composites the entire viewport. Keep tracking
    // edges without rebuilding so enabling effects preserves the position.
    final fade = !AppMotion.reduced(context) || DshSurfaces.of(context).blurEnabled;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _onScroll(n.metrics, n.depth, fade),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) => _onScroll(n.metrics, n.depth, fade),
        child: EdgeFadeMask(
          start: fade ? _top : 0,
          end: fade ? _bottom : 0,
          axis: Axis.vertical,
          extent: ScrollEdgeFade.extent,
          child: widget.child,
        ),
      ),
    );
  }
}
