import 'dart:convert';

import 'package:dsh_app/plugins/native/native_state.dart';
import 'package:dsh_app/state/agents_state.dart';
import 'package:dsh_app/state/chat_state.dart';
import 'package:dsh_app/state/drawer_view_state.dart';
import 'package:dsh_app/ui/agents/lineage_sheet.dart';
import 'package:dsh_app/ui/chat/model_sheet.dart';
import 'package:dsh_app/ui/chat/trajectory_sheet.dart';
import 'package:dsh_app/ui/plugins/native/native_panel.dart';
import 'package:dsh_app/ui/plugins/view/plugin_view.dart';
import 'package:dsh_app/ui/session/conversation_overview.dart';
import 'package:dsh_app/ui/session/conversation_panel.dart';
import 'package:dsh_app/ui/shell/home_shell.dart';
import 'package:dsh_app/ui/shell/quick_panel.dart';
import 'package:dsh_app/ui/shell/sessions_drawer.dart';
import 'package:dsh_app/ui/theme/theme.dart';
import 'package:dsh_client/dsh_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../chat/support/harness.dart' as h;
import '../chat/support/run_info_fixture.dart';
import '../plugins/native/support.dart' as n;

const _dpr = 2.75;
const _motionOnly = bool.fromEnvironment('DSH_OVERLAY_MOTION_ONLY');
const _warmup = _motionOnly ? 32 : 4;
const _samples = _motionOnly ? 128 : 24;
const _frame = Duration(microseconds: 16667);

class _ChatPaint extends CustomPainter {
  int paints = 0;

  @override
  void paint(Canvas canvas, Size size) {
    paints++;
    canvas.drawColor(const Color(0xffeef3fc), BlendMode.srcOver);
    for (var i = 0; i < 13; i++) {
      final x = i.isEven ? 84.0 : 18.0;
      final y = i * 66.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, 290, 56), const Radius.circular(18)),
        Paint()..color = const Color(0xffdce4f5),
      );
      canvas.drawRect(Rect.fromLTWH(x + 15, y + 24, 220, 5), Paint()..color = const Color(0xff818997));
    }
  }

  @override
  bool shouldRepaint(_ChatPaint old) => false;
}

final _catalog = ModelCatalog(
  defaultSelection: h.testCatalog.defaultSelection,
  routableProviders: const ['deepseek-official'],
  groups: [
    ProviderGroup('deepseek-official', 'DeepSeek', [
      ...h.testCatalog.groups.first.models,
      for (var i = 0; i < 40; i++)
        ModelInfo(
          provider: 'deepseek-official',
          id: 'catalog-model-$i',
          name: 'Catalog Model ${i.toString().padLeft(2, '0')}',
          description: 'Long-context reasoning and coding model for conversation $i',
          efforts: h.testCatalog.groups.first.models.first.efforts,
          defaultEffort: 'high',
        ),
    ]),
  ],
  failures: const [],
);

List<SessionSummary> _sessions() => [
  for (var i = 0; i < 80; i++)
    SessionSummary(
      sessionId: i == 0 ? 's1' : 'session-$i',
      updatedAt: runInfoT0.subtract(Duration(minutes: i)),
      running: false,
      blank: false,
      agentAvailable: false,
      cwd: '/root/workspace',
      projections: SessionProjections(1, {'title': 'Conversation $i: inspect scrolling and rendering'}),
    ),
];

Map<String, SessionSummary> _lineage() => {
  for (var i = 0; i < 36; i++)
    'child-$i': SessionSummary(
      sessionId: 'child-$i',
      parentSessionId: 's1',
      origin: 'subagent',
      updatedAt: runInfoT0,
      running: false,
      blank: false,
      agentAvailable: false,
      projections: SessionProjections(1, {
        'title': 'Review rendering task $i',
        'subagent': {'mode': 'continuable', 'label': 'Inspect scroll surface $i', 'seq': 0},
        'subagentTiming': {'settledMs': 21000 + i * 1000, 'lastTurnCompleted': true},
      }),
    ),
};

TurnTrace _trajectory() => TurnTrace(
  turn: 1,
  startSeq: 1,
  start: runInfoT0,
  end: runInfoT0.add(const Duration(seconds: 216)),
  endSeq: 200,
  spans: [
    for (var i = 0; i < 36; i++) ...[
      TraceSpan(
        kind: TraceKind.model,
        step: i + 1,
        seq: i * 4 + 2,
        start: runInfoT0.add(Duration(seconds: i * 6)),
        firstToken: runInfoT0.add(Duration(seconds: i * 6 + 1)),
        end: runInfoT0.add(Duration(seconds: i * 6 + 3)),
        provider: 'deepseek-official',
        model: 'deepseek-v4-pro',
        hasText: true,
        usage: const TokenUsage(inputTokens: 1200, outputTokens: 180),
      ),
      TraceSpan(
        kind: TraceKind.tool,
        step: i + 1,
        seq: i * 4 + 3,
        start: runInfoT0.add(Duration(seconds: i * 6 + 3)),
        end: runInfoT0.add(Duration(seconds: i * 6 + 6)),
        toolName: 'read',
        callId: 'read-$i',
        arguments: jsonEncode({'file_path': 'lib/feature_$i.dart'}),
      ),
    ],
  ],
);

n.FakeBridge _bridge() {
  final plugins = [
    for (var i = 0; i < 12; i++)
      n.plugin(
          'bench-plugin-$i',
          title: 'Conversation tools $i',
          panels: [
            if (i == 0) {'id': 'board', 'title': 'Activity board'},
          ],
        )
        ..['contributes'] = {
          'panels': [
            if (i == 0)
              {
                'id': 'board',
                'title': 'Activity board',
                'ready': true,
                'live': false,
                'placement': ['session.tab'],
              },
          ],
          'session.actions': [
            for (var j = 0; j < 2; j++) {'id': 'action-$j', 'label': 'Session action $i/$j', 'ready': true},
          ],
        },
  ];
  return n.FakeBridge(n.contributions(plugins))
    ..views['bench-plugin-0/board'] = DshGoView(
      pkg: 'bench-plugin-0',
      id: 'board',
      title: 'Activity board',
      view: {
        'type': 'stack',
        'children': [
          for (var i = 0; i < 24; i++)
            {'type': 'metric', 'label': 'Completed rendering task $i', 'value': '${i + 12} ms'},
        ],
      },
      rev: 'r1',
      live: false,
      bytes: 4096,
    );
}

ScrollableState _verticalScroll(WidgetTester t, Finder root) => t
    .stateList<ScrollableState>(find.descendant(of: root, matching: find.byType(Scrollable)))
    .where((s) => s.axisDirection == AxisDirection.down && s.position.maxScrollExtent > 300)
    .single;

void main() {
  setUpAll(h.loadTestFonts);
  for (final scene in ['sessions', 'overview', 'plugin', 'model', 'lineage', 'trace', 'left', 'right']) {
    testWidgets('active drag $scene', (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = _dpr;
      t.view.padding = const FakeViewPadding(top: 88, bottom: 66);
      t.view.viewPadding = const FakeViewPadding(top: 88, bottom: 66);
      addTearDown(t.view.reset);
      final page = GlobalKey();
      final screen = GlobalKey();
      final bg = _ChatPaint();
      var paintVisits = 0;
      final previousPaintCallback = debugOnProfilePaint;
      addTearDown(() => debugOnProfilePaint = previousPaintCallback);
      double? sheetExtent;
      double? sheetMaxExtent;
      final trace = _trajectory();
      final sessions = _sessions();
      final bridge = _bridge();
      final fixture = runInfoState(finished: true);
      final harness = h.ChatHarness(
        connected: false,
        session: 's1',
        catalog: _catalog,
        states: {
          's1': ChatState(
            loading: false,
            title: fixture.title,
            items: fixture.items,
            todos: fixture.todos,
            model: fixture.model,
            turns: [trace],
          ),
        },
      )..sessions.listed = sessions;
      final horizontal = scene == 'left' || scene == 'right';
      final shell = horizontal || scene == 'sessions' || scene == 'overview' || scene == 'plugin';
      Widget chat() => CustomPaint(key: page, painter: bg, child: const SizedBox.expand());
      final app = h.testApp(
        shell ? HomeShell(initiallyOpen: scene == 'sessions', chatBuilder: (_) => chat()) : Scaffold(body: chat()),
        overrides: [
          ...harness.overrides,
          ...n.nativeOverrides(bridge),
          drawerScopeProvider.overrideWithValue(DrawerScope(sessions: sessions, bots: const [], scoped: false)),
          hostSessionsProvider.overrideWithValue({for (final s in sessions) s.sessionId: s, ..._lineage()}),
        ],
      ) as ProviderScope;
      final base = app.child as MaterialApp;
      await t.pumpWidget(
        RepaintBoundary(
          key: screen,
          child: ProviderScope(
            overrides: app.overrides,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildLightTheme(
                glassBlur: false,
                fluid: false,
              ).copyWith(textTheme: h.testTheme(Brightness.light).textTheme),
              locale: base.locale,
              supportedLocales: base.supportedLocales,
              localizationsDelegates: base.localizationsDelegates,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: NotificationListener<DraggableScrollableNotification>(
                  onNotification: (notification) {
                    sheetExtent = notification.extent;
                    sheetMaxExtent = notification.maxExtent;
                    return false;
                  },
                  child: child!,
                ),
              ),
              home: base.home,
            ),
          ),
        ),
      );
      await h.pumpFrames(t, 6);
      final context = page.currentContext!;
      if (scene == 'model') showModelSheet(context, current: _catalog.defaultSelection, onSelected: (_) {});
      if (scene == 'lineage') showLineageSheet(context, sessionId: 's1');
      if (scene == 'trace') showTrajectorySheet(context, sessionId: 's1', turn: trace.turn);
      if (scene == 'overview' || scene == 'plugin') {
        if (scene == 'plugin') {
          ProviderScope.containerOf(
            context,
            listen: false,
          ).read(conversationPaneProvider.notifier).select(ConversationPanel.plugins);
        }
        await t.dragFrom(const Offset(380, 420), const Offset(-350, 0));
      }
      await h.pumpFrames(t, 6);
      final root = switch (scene) {
        'sessions' || 'left' => find.byType(SessionsDrawer),
        'overview' => find.byType(ConversationOverview),
        'plugin' => find.byType(ConversationPanel),
        'right' => find.byType(QuickPanel),
        'lineage' => find.byType(LineageSheet),
        'trace' => find.byType(TrajectorySheet),
        _ => find.byType(BottomSheet),
      };
      if (scene == 'overview') {
        expect(ProviderScope.containerOf(context, listen: false).read(nativeSessionActionsProvider), hasLength(24));
      }
      if (scene == 'plugin') {
        expect(find.byType(NativePanelView), findsOneWidget);
        expect(find.byType(PluginView), findsOneWidget);
        expect(find.text('Completed rendering task 0'), findsOneWidget);
      }
      ScrollableState? scroll;
      if (!horizontal) {
        scroll = _verticalScroll(t, root);
        if (scene == 'trace') {
          // Content pixels only advance once the real draggable sheet reaches full height.
          final expand = await t.startGesture(t.getCenter(find.byWidget(scroll.widget)));
          await expand.moveBy(const Offset(0, -40));
          await t.pump(_frame);
          for (var i = 0; i < 16; i++) {
            await expand.moveBy(const Offset(0, -24));
            await t.pump(_frame);
          }
          await expand.up();
          await h.pumpFrames(t, 6);
          expect(sheetExtent, closeTo(sheetMaxExtent!, 0.0001), reason: 'expand TrajectorySheet fully before sampling');
          expect(scroll.position.pixels, greaterThan(0));
          scroll.position.jumpTo(16);
          await t.pump();
        }
      }
      final startPoint = horizontal
          ? Offset(scene == 'left' ? 10 : 380, 420)
          : t.getCenter(find.byWidget(scroll!.widget));
      final delta = horizontal ? Offset(scene == 'left' ? 5 : -5, 0) : const Offset(0, -5);
      final gesture = await t.startGesture(startPoint);
      await gesture.moveBy(delta * 8);
      await t.pump(_frame);
      if (_motionOnly && horizontal) {
        await gesture.moveBy(delta * 20);
        await t.pump(_frame);
      }
      final rb = screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final pumpUs = <int>[];
      final captureUs = <int>[];
      final moves = <double>[];
      final positions = <double>[];
      final masks = <int>[];
      final paints = <int>[];
      double position() => horizontal ? t.getTopLeft(root).dx : scroll!.position.pixels;
      if (!_motionOnly) debugOnProfilePaint = (_) => paintVisits++;
      try {
        for (var i = 0; i < _warmup + _samples; i++) {
          if (i == _warmup) paintVisits = 0;
          final before = position();
          final beforePaints = bg.paints;
          final step = _motionOnly && i % 32 >= 16 ? -delta : delta;
          final pump = Stopwatch()..start();
          await gesture.moveBy(step);
          await t.pump(_frame);
          pump.stop();
          final after = position();
          final motion = (after - before).abs();
          expect(motion, greaterThan(0.1), reason: '$scene must move on every step, including warmup $i');
          final layerCount = t.layers.whereType<ShaderMaskLayer>().length;
          final backgroundPaints = bg.paints - beforePaints;
          final capture = _motionOnly
              ? null
              : await t.runAsync(() async {
                  final watch = Stopwatch()..start();
                  final image = await rb.toImage(pixelRatio: _dpr);
                  watch.stop();
                  expect(image.width, 1080);
                  expect(image.height, 2340);
                  image.dispose();
                  return watch.elapsedMicroseconds;
                });
          if (i >= _warmup) {
            pumpUs.add(pump.elapsedMicroseconds);
            if (capture != null) captureUs.add(capture);
            moves.add(motion);
            positions.add(after);
            masks.add(layerCount);
            paints.add(backgroundPaints);
          }
        }
      } finally {
        debugOnProfilePaint = previousPaintCallback;
      }
      // Count builds in a separate round trip so instrumentation cannot affect pumpUs.
      final builds = <String, int>{};
      if (_motionOnly && horizontal) {
        final previous = debugOnRebuildDirtyWidget;
        try {
          debugOnRebuildDirtyWidget = (element, _) {
            builds.update(element.widget.runtimeType.toString(), (n) => n + 1, ifAbsent: () => 1);
          };
          for (var i = 0; i < 32; i++) {
            await gesture.moveBy(i < 16 ? delta : -delta);
            await t.pump(_frame);
            expect(position(), closeTo(positions[i], 0.01));
          }
        } finally {
          debugOnRebuildDirtyWidget = previous;
        }
        expect(builds, isNotEmpty);
      }
      final ctx = t.element(root);
      expect(AppMotion.reduced(ctx), isTrue);
      expect(DshSurfaces.of(ctx).blurEnabled, isFalse);
      expect(Theme.of(ctx).brightness, Brightness.light);
      debugPrint(
        'OVERLAY ${jsonEncode({
          'case': scene,
          'mode': _motionOnly ? 'motion-only' : 'capture-and-paint-visits',
          'direction': horizontal ? 'horizontal-auxiliary' : 'vertical',
          'dpr': _dpr,
          'physicalSize': [1080, 2340],
          'theme': 'light',
          'blur': false,
          'reduced': true,
          'warmup': _warmup,
          'samples': _samples,
          'pumpUs': pumpUs,
          if (builds.isNotEmpty) 'builds32': builds,
          'captureUs': captureUs,
          'motion': moves.reduce((a, b) => a + b),
          'motionPx': moves,
          'positionPx': positions,
          'maskFrames': masks.where((count) => count > 0).length,
          'masks': masks.reduce((a, b) => a + b),
          'shaderMaskLayers': masks,
          'paintVisits': _motionOnly ? null : paintVisits,
          'bgPaints': paints.reduce((a, b) => a + b),
          'bgPaintsPerFrame': paints,
        })}',
      );
      expect(pumpUs, hasLength(_samples));
      if (_motionOnly) {
        expect(captureUs, isEmpty);
      } else {
        expect(captureUs, hasLength(_samples));
      }
      await gesture.up();
      await h.pumpFrames(t, 5);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
}
