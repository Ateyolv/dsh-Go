import 'package:dsh_app/ui/common/edge_fade.dart';
import 'package:dsh_app/ui/common/scroll_edge_fade.dart';
import 'package:dsh_app/ui/theme/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Effects = ({bool blur, bool reduced});

const _full = (blur: true, reduced: false);
const _light = (blur: false, reduced: true);

class _Counts {
  var inits = 0;
  var disposes = 0;
}

class _ScrollProbe extends StatefulWidget {
  const _ScrollProbe(this.counts);

  final _Counts counts;

  @override
  State<_ScrollProbe> createState() => _ScrollProbeState();
}

class _ScrollProbeState extends State<_ScrollProbe> {
  final controller = ScrollController();

  @override
  void initState() {
    super.initState();
    widget.counts.inits++;
  }

  @override
  void dispose() {
    widget.counts.disposes++;
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: controller,
    child: const ColoredBox(
      color: Colors.white,
      child: SizedBox(height: 1200, width: double.infinity),
    ),
  );
}

Widget _app(ValueListenable<_Effects> effects, Widget child) => MaterialApp(
  theme: buildLightTheme(),
  home: ValueListenableBuilder<_Effects>(
    valueListenable: effects,
    child: child,
    builder: (context, value, child) => Theme(
      data: buildLightTheme(glassBlur: value.blur),
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: value.reduced),
        child: Scaffold(
          body: Center(child: SizedBox(width: 300, height: 200, child: child)),
        ),
      ),
    ),
  ),
);

RenderHorizontalEdgeFade _mask(WidgetTester tester) => tester.renderObject(find.byType(EdgeFadeMask));

void _expectEdges(WidgetTester tester, double top, double bottom) {
  final mask = _mask(tester);
  expect(mask.axis, Axis.vertical);
  expect(mask.start, top);
  expect(mask.end, bottom);
  expect(mask.alwaysNeedsCompositing, top > 0 || bottom > 0);
  expect(tester.layers.whereType<ShaderMaskLayer>(), hasLength(top > 0 || bottom > 0 ? 1 : 0));
}

void main() {
  testWidgets('light panels keep overflowing scroll content visible without a mask', (tester) async {
    final effects = ValueNotifier<_Effects>(_light);
    addTearDown(effects.dispose);
    final counts = _Counts();
    await tester.pumpWidget(_app(effects, ScrollEdgeFade(child: _ScrollProbe(counts))));
    await tester.pump();
    final state = tester.state<_ScrollProbeState>(find.byType(_ScrollProbe));
    expect(state.controller.position.maxScrollExtent, greaterThan(0));
    for (final offset in [0.0, 6.0, 100.0, state.controller.position.maxScrollExtent]) {
      state.controller.jumpTo(offset);
      await tester.pump();
      _expectEdges(tester, 0, 0);
      expect(find.byType(_ScrollProbe).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    expect(counts.inits, 1);
    expect(counts.disposes, 0);
  });

  testWidgets('full panels fade only edges with content beyond the viewport', (tester) async {
    final effects = ValueNotifier<_Effects>(_full);
    addTearDown(effects.dispose);
    await tester.pumpWidget(_app(effects, ScrollEdgeFade(child: _ScrollProbe(_Counts()))));
    await tester.pump();
    final state = tester.state<_ScrollProbeState>(find.byType(_ScrollProbe));
    _expectEdges(tester, 0, 1);
    state.controller.jumpTo(ScrollEdgeFade.extent / 2);
    await tester.pump();
    _expectEdges(tester, 0.5, 1);
    state.controller.jumpTo(100);
    await tester.pump();
    _expectEdges(tester, 1, 1);
    state.controller.jumpTo(state.controller.position.maxScrollExtent);
    await tester.pump();
    _expectEdges(tester, 1, 0);
  });

  testWidgets('restoring effects uses edges tracked while disabled without replacing scroll state', (tester) async {
    final effects = ValueNotifier<_Effects>(_full);
    addTearDown(effects.dispose);
    final counts = _Counts();
    await tester.pumpWidget(_app(effects, ScrollEdgeFade(child: _ScrollProbe(counts))));
    await tester.pump();
    final state = tester.state<_ScrollProbeState>(find.byType(_ScrollProbe));
    final controller = state.controller;
    final mask = _mask(tester);
    controller.jumpTo(40);
    await tester.pump();
    _expectEdges(tester, 1, 1);

    for (final (offset, top, bottom) in [
      (controller.position.maxScrollExtent, 1.0, 0.0),
      (0.0, 0.0, 1.0),
      (ScrollEdgeFade.extent / 2, 0.5, 1.0),
    ]) {
      effects.value = _light;
      await tester.pump();
      _expectEdges(tester, 0, 0);
      controller.jumpTo(offset);
      await tester.pump();
      _expectEdges(tester, 0, 0);
      effects.value = _full;
      await tester.pump();
      _expectEdges(tester, top, bottom);
      expect(tester.state<_ScrollProbeState>(find.byType(_ScrollProbe)), same(state));
      expect(state.controller, same(controller));
      expect(controller.offset, offset);
      expect(_mask(tester), same(mask));
      expect(counts.inits, 1);
      expect(counts.disposes, 0);
      expect(tester.takeException(), isNull);
    }
  });

  for (final effects in [(blur: false, reduced: false), (blur: true, reduced: true)]) {
    testWidgets('one remaining effect preserves the fade: $effects', (tester) async {
      final value = ValueNotifier<_Effects>(effects);
      addTearDown(value.dispose);
      await tester.pumpWidget(_app(value, ScrollEdgeFade(child: _ScrollProbe(_Counts()))));
      await tester.pump();
      _expectEdges(tester, 0, 1);
    });
  }

  testWidgets('a light sliding sheet stays visible and keeps its child while motion preferences change', (
    tester,
  ) async {
    final effects = ValueNotifier<_Effects>(_light);
    final motion = AnimationController(vsync: tester, value: 1);
    addTearDown(effects.dispose);
    addTearDown(motion.dispose);
    final counts = _Counts();
    await tester.pumpWidget(
      _app(
        effects,
        SlidingGlass(
          motion: motion,
          tier: GlassTier.sheet,
          borderRadius: const BorderRadius.all(Radius.circular(28)),
          child: _ScrollProbe(counts),
        ),
      ),
    );
    await tester.pump();
    final state = tester.state<_ScrollProbeState>(find.byType(_ScrollProbe));
    state.controller.jumpTo(80);
    await tester.pump();

    final sheetPaints = find.descendant(of: find.byType(SlidingGlass), matching: find.byType(CustomPaint));
    void expectShadow(bool enabled) {
      final paints = tester.widgetList<CustomPaint>(sheetPaints);
      expect(paints.where((p) => p.painter != null), hasLength(enabled ? 1 : 0));
      expect(paints.where((p) => p.foregroundPainter != null), hasLength(1));
    }

    expectShadow(false);
    for (final next in [(blur: false, reduced: false), _light]) {
      effects.value = next;
      await tester.pump();
      motion.value = 0.5;
      await tester.pump();
      expectShadow(!next.reduced);
      motion.value = 1;
      await tester.pump();
      expectShadow(!next.reduced);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.byType(_ScrollProbe).hitTestable(), findsOneWidget);
      expect(tester.state<_ScrollProbeState>(find.byType(_ScrollProbe)), same(state));
      expect(state.controller.offset, 80);
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(counts.inits, 1);
      expect(counts.disposes, 0);
      expect(tester.takeException(), isNull);
    }
  });
}
