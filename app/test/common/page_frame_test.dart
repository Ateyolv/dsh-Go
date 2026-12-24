import 'package:dsh_app/ui/common/page_hero.dart';
import 'package:dsh_app/ui/shell/page_frame.dart';
import 'package:dsh_app/ui/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/golden_harness.dart';

void main() {
  testWidgets(
    'page title is a route heading and scrolled content has a backdrop veil',
    (tester) async {
      final semantics = tester.ensureSemantics();
      usePhoneSurface(tester);
      await tester.pumpWidget(
        goldenApp(
          brightness: Brightness.light,
          home: AppPage.list(
            title: '设置',
            children: [
              for (var i = 0; i < 30; i++)
                SizedBox(height: 60, child: Text('正文 $i')),
            ],
          ),
        ),
      );
      expect(
        tester.getSemantics(find.text('设置').first),
        isSemantics(label: '设置', isHeader: true, namesRoute: true),
      );
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.byType(BackdropVeil), findsOneWidget);
      final opacity = tester.widget<Opacity>(
        find
            .ancestor(
              of: find.byType(BackdropVeil),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(opacity.opacity, 1);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );

  testWidgets(
    'flat page chrome updates only at scroll thresholds and preserves position',
    (tester) async {
      usePhoneSurface(tester);
      final flat = ValueNotifier(true);
      addTearDown(flat.dispose);
      await tester.pumpWidget(
        goldenApp(
          brightness: Brightness.light,
          home: ValueListenableBuilder<bool>(
            valueListenable: flat,
            builder: (context, isFlat, _) => AppMotionScope(
              fluid: false,
              flatRendering: isFlat,
              child: AppPage(
                title: '二级设置',
                hero: const SizedBox(
                  key: ValueKey('page-header'),
                  height: 120,
                  child: Text('页面头部'),
                ),
                slivers: [
                  SliverList.list(
                    children: [
                      for (var i = 0; i < 30; i++)
                        SizedBox(height: 60, child: Text('设置项 $i')),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      final header = find.byKey(const ValueKey('page-header'));
      final veilBottom = tester.getRect(find.byType(NavigationToolbar)).bottom;
      expect(
        tester
            .widget<BackdropVeil>(find.byType(BackdropVeil))
            .solidHeight
            .value,
        veilBottom,
      );
      final handoffAt = tester.getRect(header).bottom - veilBottom;
      expect(handoffAt, greaterThan(0));
      final headerChrome = tester
          .widgetList<ValueListenableBuilder<({double opacity, double scale})>>(
            find.byType(
              ValueListenableBuilder<({double opacity, double scale})>,
            ),
          )
          .single
          .valueListenable;
      final titleChrome = tester
          .widgetList<ValueListenableBuilder<double>>(
            find.ancestor(
              of: find.text('二级设置').last,
              matching: find.byType(ValueListenableBuilder<double>),
            ),
          )
          .single
          .valueListenable;
      final veilChrome = tester
          .widgetList<ValueListenableBuilder<double>>(
            find.ancestor(
              of: find.byType(BackdropVeil),
              matching: find.byType(ValueListenableBuilder<double>),
            ),
          )
          .single
          .valueListenable;
      var headerUpdates = 0, titleUpdates = 0, veilUpdates = 0;
      headerChrome.addListener(() => headerUpdates++);
      titleChrome.addListener(() => titleUpdates++);
      veilChrome.addListener(() => veilUpdates++);
      Opacity headerOpacity() => tester.widget<Opacity>(
        find
            .ancestor(of: find.text('页面头部'), matching: find.byType(Opacity))
            .first,
      );
      Opacity titleOpacity() => tester.widget<Opacity>(
        find
            .ancestor(
              of: find.text('二级设置').last,
              matching: find.byType(Opacity),
            )
            .first,
      );

      final pageState = tester.state<State<AppPage>>(find.byType(AppPage));
      scroll.jumpTo(1);
      await tester.pump();
      expect(scroll.pixels, 1);
      expect(headerUpdates, 0);
      expect(titleUpdates, 0);
      expect(veilUpdates, 1);
      expect(headerOpacity().opacity, 1);
      expect(titleOpacity().opacity, 0);
      final veilOpacity = tester.widget<Opacity>(
        find
            .ancestor(
              of: find.byType(BackdropVeil),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(veilOpacity.opacity, 1);

      scroll.jumpTo(70);
      await tester.pump();
      expect(headerUpdates, 0);
      expect(titleUpdates, 0);
      expect(veilUpdates, 1);
      expect(headerOpacity().opacity, 1);
      expect(titleOpacity().opacity, 0);

      flat.value = false;
      await tester.pump();
      expect(
        tester.state<State<AppPage>>(find.byType(AppPage)),
        same(pageState),
      );
      expect(
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .pixels,
        70,
      );
      expect(headerOpacity().opacity, closeTo(1 - 70 / 72, 0.001));
      expect(titleOpacity().opacity, 1);

      flat.value = true;
      await tester.pump();
      expect(
        tester.state<State<AppPage>>(find.byType(AppPage)),
        same(pageState),
      );
      expect(
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .pixels,
        70,
      );
      expect(headerOpacity().opacity, 1);
      expect(titleOpacity().opacity, 0);

      scroll.jumpTo(handoffAt - 1);
      await tester.pump();
      expect(headerOpacity().opacity, 1);
      expect(titleOpacity().opacity, 0);
      expect(headerUpdates, 2);
      expect(titleUpdates, 2);
      expect(veilUpdates, 1);

      scroll.jumpTo(handoffAt);
      await tester.pump();
      expect(headerOpacity().opacity, 0);
      expect(titleOpacity().opacity, 1);
      expect(headerUpdates, 3);
      expect(titleUpdates, 3);
      expect(veilUpdates, 1);

      scroll.jumpTo(600);
      await tester.pump();
      expect(scroll.pixels, 600);
      expect(headerUpdates, 3);
      expect(titleUpdates, 3);
      expect(veilUpdates, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'flat hero with a long heading keeps titles opaque at the handoff',
    (tester) async {
      usePhoneSurface(tester);
      await tester.pumpWidget(
        goldenApp(
          brightness: Brightness.light,
          home: AppMotionScope(
            fluid: false,
            flatRendering: true,
            child: AppPage(
              title: '设置',
              hero: const PageHero(
                title: '这是一个很长的页面标题，会在手机上占据两行空间',
                subtitle: Text('当前状态和详细信息也会随标题一起滚出'),
                stats: [('123', '运行中的会话'), ('45', '完成的步骤'), ('6', '需要关注的状态')],
              ),
              slivers: [
                SliverList.list(
                  children: [
                    for (var i = 0; i < 30; i++)
                      SizedBox(height: 80, child: Text('设置项 $i')),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      final heroTitle = find.text('这是一个很长的页面标题，会在手机上占据两行空间');
      final stats = find.text('运行中的会话');
      final veilBottom = tester.getRect(find.byType(NavigationToolbar)).bottom;
      expect(
        tester
            .widget<BackdropVeil>(find.byType(BackdropVeil))
            .solidHeight
            .value,
        veilBottom,
      );
      final handoffAt = tester.getRect(heroTitle).bottom - veilBottom;
      expect(handoffAt, greaterThan(0));
      final title = find.text('设置').last;
      Opacity heroOpacity() => tester.widget<Opacity>(
        find.ancestor(of: heroTitle, matching: find.byType(Opacity)).first,
      );
      Opacity barOpacity() => tester.widget<Opacity>(
        find.ancestor(of: title, matching: find.byType(Opacity)).first,
      );
      final coveredAt =
          tester.getRect(find.byType(PageHero)).bottom - veilBottom;
      expect(coveredAt, greaterThan(handoffAt));
      scroll.jumpTo(handoffAt - 1);
      await tester.pump();
      expect(tester.getRect(heroTitle).bottom, closeTo(veilBottom + 1, 0.01));
      expect(heroOpacity().opacity, 1);
      expect(barOpacity().opacity, 0);
      scroll.jumpTo(handoffAt);
      await tester.pump();
      expect(tester.getRect(heroTitle).bottom, closeTo(veilBottom, 0.01));
      expect(heroOpacity().opacity, 1);
      expect(barOpacity().opacity, 1);
      expect(tester.getRect(stats).top, greaterThan(veilBottom));
      scroll.jumpTo(coveredAt);
      await tester.pump();
      expect(heroOpacity().opacity, 0);
      expect(barOpacity().opacity, 1);
      scroll.jumpTo(handoffAt - 1);
      await tester.pump();
      expect(heroOpacity().opacity, 1);
      expect(barOpacity().opacity, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a hero scrolled out of sight stops asking for frames', (
    tester,
  ) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(
      goldenApp(
        brightness: Brightness.light,
        animations: true,
        home: AppPage(
          title: '引擎',
          hero: const SizedBox(
            height: 120,
            child: Center(child: CircularProgressIndicator()),
          ),
          slivers: [
            SliverList.list(
              children: [
                for (var i = 0; i < 30; i++)
                  SizedBox(height: 60, child: Text('日志 $i')),
              ],
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isTrue);
    Opacity header() => tester.widget<Opacity>(
      find
          .ancestor(
            of: find.byType(CircularProgressIndicator),
            matching: find.byType(Opacity),
          )
          .first,
    );
    // Half faded: still spinning.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -30));
    await tester.pump(const Duration(seconds: 1));
    expect(header().opacity, inExclusiveRange(0, 1));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    // Settles only because the faded-out spinner holds still.
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 600));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isTrue);
  });
}
