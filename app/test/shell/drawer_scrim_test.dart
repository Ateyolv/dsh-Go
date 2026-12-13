import 'dart:ui' as ui;

import 'package:dsh_app/ui/shell/drawer_scrim.dart';
import 'package:dsh_app/ui/theme/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final right in [false, true]) {
    testWidgets('opaque drawer scrim preserves the visible pixels, right=$right', (tester) async {
      const dpr = 2.75;
      const size = Size(1080 / dpr, 2340 / dpr);
      final width = right ? size.width - 56 : 320.0;
      final radius = right
          ? const BorderRadius.horizontal(left: Radius.circular(AppShape.xl))
          : const BorderRadius.horizontal(right: Radius.circular(AppShape.xl));
      final shape = RoundedSuperellipseBorder(borderRadius: radius);
      await tester.runAsync(() async {
        for (final progress in [0.0, 0.23, 0.5, 0.93, 1.0]) {
          final visible = width - (1 - progress) * (width + 24);
          final color = Colors.black.withValues(alpha: 0.32 * progress);
          Future<Uint8List> render(bool crop, bool cover) async {
            final recorder = ui.PictureRecorder();
            final canvas = Canvas(recorder)..scale(dpr);
            canvas.drawColor(Colors.white, BlendMode.src);
            if (crop) {
              DrawerScrimPainter(color: color, visibleWidth: visible, fromRight: right).paint(canvas, size);
            } else {
              canvas.drawRect(Offset.zero & size, Paint()..color = color);
            }
            if (cover) {
              final rect = Rect.fromLTWH(right ? size.width - visible : visible - width, 0, width, size.height);
              canvas.drawPath(shape.getOuterPath(rect), Paint()..color = Colors.blue);
            }
            final picture = recorder.endRecording();
            final image = await picture.toImage(1080, 2340);
            final data = await image.toByteData();
            image.dispose();
            picture.dispose();
            return data!.buffer.asUint8List();
          }

          final reference = await render(false, true);
          final actual = await render(true, true);
          expect(listEquals(reference, actual), isTrue, reason: 'drawer at $progress');
          if (progress == 1) {
            final pixels = await render(true, false);
            final painted = [
              for (var x = 0; x < 1080; x++)
                if (pixels[(1170 * 1080 + x) * 4] < 255) x,
            ];
            expect(painted.length, closeTo((size.width - width + 2 * AppShape.xl) * dpr, 1));
            debugPrint('SCRIM right=$right width=${painted.length}/1080');
          }
        }
      });
    });
  }
}
