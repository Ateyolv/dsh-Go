import 'package:dsh_app/state/github_stars_state.dart';
import 'package:dsh_app/state/talk_backfill.dart';
import 'package:dsh_app/state/visit_days_state.dart';
import 'package:dsh_app/ui/common/edge_fade.dart';
import 'package:dsh_app/ui/shell/visit_calendar.dart';
import 'package:dsh_app/ui/theme/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _today = DateTime(2026, 12, 11, 10);

void main() {
  testWidgets(
    'flat rendering removes the heatmap edge layer and keeps its scroll position',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'talk.days': '{"days":{"20261211":6},"filled":[]}',
      });
      tester.view.physicalSize = const Size(1000, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var flat = false;
      late StateSetter change;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return ProviderScope(
              overrides: [
                visitClockProvider.overrideWithValue(() => _today),
                githubStarsProvider.overrideWith(_Stars.new),
                talkBackfillProvider.overrideWith(_NoBackfill.new),
              ],
              child: MaterialApp(
                home: AppMotionScope(
                  fluid: false,
                  flatRendering: flat,
                  child: const Scaffold(body: VisitCalendar()),
                ),
              ),
            );
          },
        ),
      );
      await tester.runAsync(pumpEventQueue);
      await tester.pumpAndSettle();

      final scrollable = tester
          .stateList<ScrollableState>(find.byType(Scrollable))
          .singleWhere(
            (state) => state.position.axisDirection == AxisDirection.left,
          );
      final position = scrollable.position;
      RenderHorizontalEdgeFade fade() => tester
          .renderObjectList<RenderHorizontalEdgeFade>(find.byType(EdgeFadeMask))
          .singleWhere(
            (render) => render.axis == Axis.horizontal && render.extent == 18,
          );
      final edge = fade();
      expect(position.maxScrollExtent, 0);
      expect(edge.alwaysNeedsCompositing, isFalse);
      tester.view.physicalSize = const Size(390, 1200);
      await tester.pumpAndSettle();
      expect(position.maxScrollExtent, greaterThan(120));
      expect(fade(), same(edge));
      expect((edge.start, edge.end), (1, 0));
      expect(edge.alwaysNeedsCompositing, isTrue);
      scrollable.position.jumpTo(60);
      await tester.pump();
      expect(edge.start, greaterThan(0));
      expect(edge.end, greaterThan(0));

      change(() => flat = true);
      await tester.pump();
      expect(fade(), same(edge));
      expect(edge.alwaysNeedsCompositing, isFalse);
      expect(tester.layers.whereType<ShaderMaskLayer>(), isEmpty);
      expect(scrollable.position, same(position));
      expect(scrollable.position.pixels, 60);
      scrollable.position.jumpTo(120);
      await tester.pump();
      expect(scrollable.position.pixels, 120);
      expect(edge.alwaysNeedsCompositing, isFalse);

      change(() => flat = false);
      await tester.pump();
      expect(fade(), same(edge));
      expect(edge.alwaysNeedsCompositing, isTrue);
      expect(tester.layers.whereType<ShaderMaskLayer>(), hasLength(1));
      expect(scrollable.position, same(position));
      expect(scrollable.position.pixels, 120);
    },
  );
}

class _Stars extends GithubStars {
  @override
  int? build() => null;

  @override
  Future<void> refresh() async {}
}

class _NoBackfill extends TalkBackfill {
  _NoBackfill(super.ref);

  @override
  Future<void> run() async {}
}
