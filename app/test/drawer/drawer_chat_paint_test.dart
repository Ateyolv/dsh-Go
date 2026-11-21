// Paint isolation of the chat behind the real phone drawer. AnimatedBuilder's
// cached child prevents rebuilding, but must also stay out of ancestor paints.
// Blur is disabled to isolate repaint propagation from backdrop sampling.
import 'package:dsh_app/runtime/runtime_state.dart';
import 'package:dsh_app/state/session_attention_state.dart';
import 'package:dsh_app/state/sessions_state.dart';
import 'package:dsh_app/ui/shell/home_shell.dart';
import 'package:dsh_app/ui/shell/sessions_drawer.dart';
import 'package:dsh_app/ui/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shell/golden_harness.dart';
import 'support.dart';

class _PaintCounts {
  int paints = 0;
}

class _StaticChat extends SingleChildRenderObjectWidget {
  const _StaticChat(this.counts) : super(child: const SizedBox.expand());

  final _PaintCounts counts;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderStaticChat(counts);
}

class _RenderStaticChat extends RenderProxyBox {
  _RenderStaticChat(this.counts);

  final _PaintCounts counts;

  @override
  void paint(PaintingContext context, Offset offset) {
    counts.paints++;
    context.canvas.drawRect(offset & size, Paint()..color = const Color(0xFF254A66));
    super.paint(context, offset);
  }
}

Future<void> _frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<_PaintCounts> _mount(WidgetTester tester, {required bool fluid, bool initiallyOpen = false}) async {
  SharedPreferences.setMockInitialValues({});
  usePhoneSurface(tester);
  final counts = _PaintCounts();
  await tester.pumpWidget(
    goldenApp(
      brightness: Brightness.light,
      animations: true,
      home: Theme(
        data: buildLightTheme(glassBlur: false, fluid: fluid),
        child: AppMotionScope(
          fluid: fluid,
          child: HomeShell(chatBuilder: (_) => _StaticChat(counts), initiallyOpen: initiallyOpen),
        ),
      ),
      overrides: [
        localRuntimeProvider.overrideWith(
          () => FakeRuntime(const LocalRuntimeState(loaded: true, status: runningStatus)),
        ),
        sessionsProvider.overrideWith(() => FakeSessions(sampleSessions().where((s) => !s.running).toList())),
        currentSessionProvider.overrideWith(() => FakeCurrentSession('s2')),
        pendingInteractionsProvider.overrideWith(() => FixedPending(const {})),
        unreadSessionIdsProvider.overrideWithValue(const {}),
      ],
    ),
  );
  await tester.pumpAndSettle(
    const Duration(milliseconds: 50),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 3),
  );
  expect(counts.paints, greaterThan(0), reason: 'the counter must observe a real painted chat');
  // Positive control: a genuine chat invalidation must still reach paint.
  final before = counts.paints;
  tester.renderObject<_RenderStaticChat>(find.byType(_StaticChat)).markNeedsPaint();
  await tester.pump();
  expect(counts.paints, before + 1);
  return counts;
}

void main() {
  for (final fluid in [false, true]) {
    testWidgets('horizontal drawer drag does not repaint static chat: fluid=$fluid', (tester) async {
      final counts = await _mount(tester, fluid: fluid);
      final idle = counts.paints;
      await _frames(tester, 3);
      expect(counts.paints, idle, reason: 'the chat must be static before the drawer moves');

      final gesture = await tester.startGesture(const Offset(20, 420));
      await gesture.moveBy(const Offset(32, 0));
      await tester.pump();
      final drawer = find.byType(SessionsDrawer);
      expect(drawer, findsOneWidget);
      final initialLeft = tester.getRect(drawer).left;
      final before = counts.paints;
      for (var i = 0; i < 6; i++) {
        await gesture.moveBy(const Offset(32, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      final finalLeft = tester.getRect(drawer).left;
      final paintedWhileDragging = counts.paints - before;
      await gesture.up();
      await tester.pumpAndSettle(
        const Duration(milliseconds: 50),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 3),
      );

      expect(
        finalLeft,
        greaterThan(initialLeft + 100),
        reason: 'exercise actual panel movement, not rejected gestures',
      );
      expect(paintedWhileDragging, 0, reason: 'moving the panel and scrim must reuse the unchanged chat display list');
      expect(tester.takeException(), isNull);
    });

    testWidgets('animated drawer close reuses static chat: fluid=$fluid', (tester) async {
      final counts = await _mount(tester, fluid: fluid, initiallyOpen: true);
      expect(find.byType(SessionsDrawer), findsOneWidget);
      await tester.tapAt(const Offset(370, 420)); // Exposed scrim beyond the 320 dp drawer.
      await tester.pump();
      final before = counts.paints;
      await _frames(tester, 24);
      final paintedWhileClosing = counts.paints - before;
      await tester.pumpAndSettle(
        const Duration(milliseconds: 50),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 3),
      );

      expect(find.byType(SessionsDrawer), findsNothing, reason: 'the tap must actually close the drawer');
      expect(paintedWhileClosing, lessThanOrEqualTo(1), reason: 'closing must not repaint the chat once per frame');

      expect(tester.takeException(), isNull);
    });
  }
}
