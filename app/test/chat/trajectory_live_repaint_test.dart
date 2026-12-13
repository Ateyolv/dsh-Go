// Live updates must invalidate the scroll-content boundary without returning a reader to the tail.
import 'package:dsh_app/state/chat_state.dart';
import 'package:dsh_app/ui/chat/trajectory_sheet.dart';
import 'package:dsh_app/ui/chat/widgets/live_clock.dart';
import 'package:dsh_app/ui/theme/theme.dart';
import 'package:dsh_client/dsh_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart' as h;

void main() {
  setUpAll(h.loadTestFonts);

  testWidgets('a running trajectory updates its bars and spans while preserving the reader position', (tester) async {
    h.usePhoneView(tester);
    final start = DateTime(2026, 12, 13);
    var now = start.add(const Duration(seconds: 60));
    final previousClock = runClock;
    runClock = () => now;
    addTearDown(() => runClock = previousClock);
    TraceSpan span(int i, {bool open = false}) => TraceSpan(
      kind: i.isEven ? TraceKind.model : TraceKind.tool,
      step: i ~/ 2 + 1,
      seq: i + 1,
      start: start.add(Duration(seconds: i)),
      end: open ? null : start.add(Duration(seconds: i + 1)),
      callId: i.isOdd ? 'call-$i' : null,
      toolName: i.isOdd ? 'bash' : null,
      arguments: i.isOdd ? '{"command":"echo step-$i"}' : null,
    );
    TurnTrace trace(List<TraceSpan> spans) => TurnTrace(turn: 1, startSeq: 0, start: start, spans: spans);
    ChatState state(TurnTrace trace) => ChatState(loading: false, running: true, turns: [trace]);
    final initial = trace([for (var i = 0; i < 40; i++) span(i, open: i == 39)]);
    final harness = h.ChatHarness(session: 's1', states: {'s1': state(initial)});
    await tester.pumpWidget(
      h.testApp(
        Builder(
          builder: (context) => Theme(
            data: buildLightTheme(glassBlur: false).copyWith(textTheme: h.testTheme(Brightness.light).textTheme),
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: const Scaffold(body: TrajectorySheet(sessionId: 's1', turn: 1)),
            ),
          ),
        ),
        overrides: harness.overrides,
      ),
    );
    await h.pumpFrames(tester, 3);
    final list = find.byType(TrajectoryList);
    final context = tester.element(list);
    expect(AppMotion.reduced(context), isTrue);
    expect(DshSurfaces.of(context).blurEnabled, isFalse);
    expect(Theme.of(context).brightness, Brightness.light);
    final listState = tester.state(list);
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(scroll.position.maxScrollExtent, greaterThan(1000));
    scroll.position.jumpTo(scroll.position.maxScrollExtent / 2);
    await tester.pump();
    final offset = scroll.position.pixels;
    expect(offset, greaterThan(0));
    expect(scroll.position.extentAfter, greaterThan(100));
    expect(tester.widget<TrajectoryList>(list).total, const Duration(seconds: 60));

    TimelineBar bar(int seq) => tester.widget<TimelineBar>(
      find.descendant(
        of: find.byWidgetPredicate((widget) => widget is SpanTile && widget.span.seq == seq),
        matching: find.byType(TimelineBar),
      ),
    );
    CustomPainter painter(int seq) => tester
        .widget<CustomPaint>(
          find
              .descendant(
                of: find.byWidgetPredicate((widget) => widget is SpanTile && widget.span.seq == seq),
                matching: find.byType(CustomPaint),
              )
              .last,
        )
        .painter!;
    void expectPositionAndState() {
      expect(tester.state(list), same(listState));
      expect(tester.state<ScrollableState>(find.byType(Scrollable)), same(scroll));
      expect(scroll.position.pixels, closeTo(offset, 0.01));
    }

    final oldClosedBar = bar(21);
    final oldPainter = painter(21);
    final oldOpenDuration = bar(40).duration;
    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 1100));
    expect(tester.widget<TrajectoryList>(list).total, const Duration(seconds: 61));
    expect(bar(21).total, const Duration(seconds: 61));
    expect(bar(21).duration, oldClosedBar.duration);
    expect(
      bar(21).duration.inMilliseconds / bar(21).total.inMilliseconds,
      lessThan(oldClosedBar.duration.inMilliseconds / oldClosedBar.total.inMilliseconds),
    );
    expect(painter(21).shouldRepaint(oldPainter), isTrue);
    expect(bar(40).duration, oldOpenDuration + const Duration(seconds: 1));
    expectPositionAndState();

    final updated = trace([...initial.spans.take(39), span(39), span(40, open: true)]);
    harness.controllers['s1']!.emit(state(updated));
    await h.pumpFrames(tester, 3);
    expect(tester.widget<TrajectoryList>(list).trace, same(updated));
    expect(find.byType(SpanTile), findsNWidgets(41));
    expect(bar(40).open, isFalse);
    expect(bar(40).duration, const Duration(seconds: 1));
    expect(bar(41).open, isTrue);
    expect(bar(41).duration, const Duration(seconds: 21));
    expect(find.text('echo step-39'), findsOneWidget);
    expectPositionAndState();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
