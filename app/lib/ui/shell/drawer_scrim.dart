import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/shapes.dart';

/// Keeps the full-screen hit area while skipping opaque drawer pixels in the scrim.
class DrawerScrimPainter extends CustomPainter {
  const DrawerScrimPainter({
    required this.color,
    required this.visibleWidth,
    required this.fromRight,
  });

  final Color color;
  final double visibleWidth;
  final bool fromRight;

  @override
  void paint(Canvas canvas, Size size) {
    if (color.a == 0) return;
    final hidden = math.max(0.0, visibleWidth - 2 * AppShape.xl);
    final rect = fromRight
        ? Rect.fromLTRB(0, 0, size.width - hidden, size.height)
        : Rect.fromLTRB(hidden, 0, size.width, size.height);
    canvas.drawRect(rect, Paint()..color = color);
  }

  @override
  bool shouldRepaint(DrawerScrimPainter old) =>
      color != old.color ||
      visibleWidth != old.visibleWidth ||
      fromRight != old.fromRight;
}
