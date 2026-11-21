// A loaded, inactive drawer must settle even with interface motion enabled.
// No chat decoration behind it: distinguish drawer work from background work.
import 'package:dsh_app/runtime/runtime_state.dart';
import 'package:dsh_app/state/session_attention_state.dart';
import 'package:dsh_app/state/sessions_state.dart';
import 'package:dsh_app/ui/shell/home_shell.dart';
import 'package:dsh_app/ui/shell/sessions_drawer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shell/golden_harness.dart';
import 'support.dart';

Future<void> _mount(WidgetTester tester, {required bool animations, required bool initiallyOpen}) async {
  SharedPreferences.setMockInitialValues({});
  usePhoneSurface(tester);
  await tester.pumpWidget(
    goldenApp(
      brightness: Brightness.light,
      animations: animations,
      home: HomeShell(chatBuilder: (_) => const SizedBox.expand(), initiallyOpen: initiallyOpen),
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
  await tester.pump();
  await tester.pump(const Duration(seconds: 2));
  await tester.pump();
}

void main() {
  for (final animations in [false, true]) {
    for (final initiallyOpen in [false, true]) {
      testWidgets('no tasks: open=$initiallyOpen motion=$animations settles', (tester) async {
        await _mount(tester, animations: animations, initiallyOpen: initiallyOpen);
        expect(find.byType(SessionsDrawer, skipOffstage: false), findsOneWidget);
        await tester.pumpAndSettle(
          const Duration(milliseconds: 50),
          EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 3),
        );
        expect(tester.binding.transientCallbackCount, 0);
        expect(tester.binding.hasScheduledFrame, isFalse);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
