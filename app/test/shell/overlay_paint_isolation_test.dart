import 'package:dsh_app/ui/shell/home_shell.dart';
import 'package:dsh_app/ui/shell/quick_panel.dart';
import 'package:dsh_app/ui/shell/sessions_drawer.dart';
import 'package:dsh_app/ui/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../chat/support/harness.dart' as h;

class _BackgroundPaint extends CustomPainter {
  _BackgroundPaint(this.repaint) : super(repaint: repaint);

  final Listenable repaint;
  var paints = 0;

  @override
  void paint(Canvas canvas, Size size) {
    paints++;
    canvas.drawColor(const Color(0xffeef3fc), BlendMode.srcOver);
  }

  @override
  bool shouldRepaint(_BackgroundPaint old) => false;
}

class _ChatProbe extends StatefulWidget {
  const _ChatProbe({
    required this.painter,
    required this.onInit,
    required this.onDispose,
  });

  final _BackgroundPaint painter;
  final VoidCallback onInit;
  final VoidCallback onDispose;

  @override
  State<_ChatProbe> createState() => _ChatProbeState();
}

class _ChatProbeState extends State<_ChatProbe> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: widget.painter, child: const SizedBox.expand());
}

void main() {
  for (final side in ['left', 'right']) {
    testWidgets('HomeShell $side overlay keeps static chat paint isolated', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.padding = const FakeViewPadding(top: 48, bottom: 32);
      tester.view.viewPadding = const FakeViewPadding(top: 48, bottom: 32);
      addTearDown(tester.view.reset);

      final repaint = ChangeNotifier();
      addTearDown(repaint.dispose);
      final painter = _BackgroundPaint(repaint);
      final reduced = ValueNotifier(true);
      addTearDown(reduced.dispose);
      var inits = 0;
      var disposes = 0;
      final harness = h.ChatHarness(connected: false, session: null);

      await tester.pumpWidget(
        h.testApp(
          Builder(
            builder: (context) => ValueListenableBuilder<bool>(
              valueListenable: reduced,
              builder: (context, disableAnimations, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(disableAnimations: disableAnimations),
                child: Theme(
                  data: buildLightTheme(glassBlur: false, fluid: false),
                  child: AppMotionScope(fluid: true, child: child!),
                ),
              ),
              child: HomeShell(
                chatBuilder: (_) => _ChatProbe(
                  painter: painter,
                  onInit: () => inits++,
                  onDispose: () => disposes++,
                ),
              ),
            ),
          ),
          overrides: harness.overrides,
        ),
      );
      await h.pumpFrames(tester, 4);

      final shellContext = tester.element(find.byType(HomeShell));
      expect(AppMotion.reduced(shellContext), isTrue);
      expect(AppMotion.fluid(shellContext), isFalse);
      expect(DshSurfaces.of(shellContext).blurEnabled, isFalse);
      expect(inits, 1);
      expect(disposes, 0);
      final initialPaints = painter.paints;
      expect(initialPaints, greaterThan(0));

      final panel = find.byType(side == 'left' ? SessionsDrawer : QuickPanel);
      final start = side == 'left'
          ? const Offset(10, 420)
          : const Offset(195, 420);
      final delta = side == 'left' ? const Offset(8, 0) : const Offset(-8, 0);
      final finger = await tester.startGesture(start);
      await finger.moveBy(delta * 5);
      await tester.pump();
      final before = tester.getTopLeft(panel).dx;
      for (var i = 0; i < 19; i++) {
        await finger.moveBy(delta);
        await tester.pump(const Duration(milliseconds: 16));
      }
      final opened = tester.getTopLeft(panel).dx;
      expect((opened - before).abs(), greaterThan(100));
      for (var i = 0; i < 8; i++) {
        await finger.moveBy(-delta);
        await tester.pump(const Duration(milliseconds: 16));
      }
      final reversed = tester.getTopLeft(panel).dx;
      expect((reversed - opened).abs(), greaterThan(40));
      for (var i = 0; i < 8; i++) {
        await finger.moveBy(delta);
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(tester.getTopLeft(panel).dx, closeTo(opened, 0.1));
      await finger.up();
      await tester.pump();

      expect(
        painter.paints,
        initialPaints,
        reason: 'scrim and panel motion must not repaint the chat boundary',
      );

      repaint.notifyListeners();
      await tester.pump();
      expect(
        painter.paints,
        initialPaints + 1,
        reason: 'a real repaint request must still reach the chat',
      );

      reduced.value = false;
      await tester.pump();
      expect(AppMotion.reduced(shellContext), isFalse);
      expect(AppMotion.fluid(shellContext), isTrue);
      expect(
        tester.getTopLeft(find.byType(_ChatProbe)).dx,
        side == 'left' ? greaterThan(1) : lessThan(-1),
      );
      reduced.value = true;
      await tester.pump();
      expect(AppMotion.fluid(shellContext), isFalse);
      expect(tester.getTopLeft(find.byType(_ChatProbe)).dx, closeTo(0, 0.01));
      expect(
        inits,
        1,
        reason:
            'changing reduced-motion must preserve the HomeShell child State',
      );
      expect(disposes, 0);
      expect(tester.takeException(), isNull);
    });
  }
}
