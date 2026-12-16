import 'dart:ui' as ui;

import 'package:dsh_app/ui/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('flat default backdrop and veil share the surface color', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(120, 180);
    addTearDown(tester.view.reset);

    final theme = buildLightTheme();
    final surface = theme.colorScheme.surface;
    final page = GlobalKey();
    final veilHeight = ValueNotifier<double>(20);
    addTearDown(veilHeight.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: AppMotionScope(
          fluid: false,
          flatRendering: true,
          child: RepaintBoundary(
            key: page,
            child: AppBackdrop(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.center,
                      child: SizedBox(
                        height: 170,
                        width: double.infinity,
                        child: ColoredBox(color: Colors.blue),
                      ),
                    ),
                  ),
                  BackdropVeil(solidHeight: veilHeight, feather: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    final pixels = await tester.runAsync(() async {
      final image = await tester.renderObject<RenderRepaintBoundary>(find.byKey(page)).toImage();
      try {
        final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
        Color pixel(int x, int y) {
          final i = (y * image.width + x) * 4;
          return Color.fromARGB(255, bytes[i], bytes[i + 1], bytes[i + 2]);
        }

        return (pixel(60, 2), pixel(60, 80), pixel(60, 120), pixel(60, 150), pixel(60, 170));
      } finally {
        image.dispose();
      }
    });
    expect(pixels!.$1, surface, reason: 'AppBackdrop paints the default flat surface');
    expect(pixels.$2.toARGB32(), Colors.blue.toARGB32(), reason: 'content remains above the veil');
    expect(pixels.$3.toARGB32(), Colors.blue.toARGB32(), reason: 'the feather starts above the content at rest');
    expect(pixels.$4.toARGB32(), isNot(Colors.blue.toARGB32()), reason: 'the feather fades the underlying content');
    expect(pixels.$5, surface, reason: 'the solid band covers content at the bottom');

    veilHeight.value = 50;
    await tester.pump();
    final moved = await tester.runAsync(() async {
      final image = await tester.renderObject<RenderRepaintBoundary>(find.byKey(page)).toImage();
      try {
        final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
        final i = (120 * image.width + 60) * 4;
        return Color.fromARGB(255, bytes[i], bytes[i + 1], bytes[i + 2]);
      } finally {
        image.dispose();
      }
    });
    expect(moved!.toARGB32(), isNot(Colors.blue.toARGB32()), reason: 'changing the solid height moves the feather');
    expect(moved.toARGB32(), isNot(surface.toARGB32()), reason: 'the feather interpolates rather than hard-clips');
    expect(tester.takeException(), isNull);
  });

  for (final flat in [false, true]) {
    testWidgets('a dynamic feather repaints the veil with flat rendering $flat', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(120, 180);
      addTearDown(tester.view.reset);
      final page = GlobalKey();
      final height = ValueNotifier<double>(20);
      final feather = ValueNotifier<double>(0);
      addTearDown(height.dispose);
      addTearDown(feather.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: AppMotionScope(
            fluid: false,
            flatRendering: flat,
            child: RepaintBoundary(
              key: page,
              child: AppBackdrop(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const ColoredBox(color: Colors.blue),
                    BackdropVeil(solidHeight: height, featherListenable: feather),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final veil = tester.widget<BackdropVeil>(find.byType(BackdropVeil));
      Future<int> pixel() async {
        final image = await tester.renderObject<RenderRepaintBoundary>(find.byKey(page)).toImage();
        try {
          final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
          final i = (140 * image.width + 60) * 4;
          return Color.fromARGB(255, bytes[i], bytes[i + 1], bytes[i + 2]).toARGB32();
        } finally {
          image.dispose();
        }
      }

      expect(await tester.runAsync(pixel), Colors.blue.toARGB32());
      feather.value = 60;
      await tester.pump();
      expect(tester.widget<BackdropVeil>(find.byType(BackdropVeil)), same(veil));
      expect(await tester.runAsync(pixel), isNot(Colors.blue.toARGB32()));
      expect(tester.takeException(), isNull);
    });
  }
}
