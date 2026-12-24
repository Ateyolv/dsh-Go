import 'package:dsh_app/l10n/l10n.dart';
import 'package:dsh_app/runtime/runtime_state.dart';
import 'package:dsh_app/state/hosts_state.dart';
import 'package:dsh_app/state/settings_state.dart';
import 'package:dsh_app/ui/settings/settings_screen.dart';
import 'package:dsh_app/ui/settings/settings_widgets.dart';
import 'package:dsh_app/ui/shell/page_frame.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../phone/support.dart' show FixedActiveHost, FixedHosts;
import '../safe_mode/support.dart' show RecordingRuntime;
import '../shell/golden_harness.dart';

void main() {
  testWidgets(
    'the settings hub ignores runtime notices but updates engine and fold rows',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      // Keep both rows mounted in the lazy list throughout the state changes.
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(390 * 2, 2600 * 2);
      addTearDown(tester.view.reset);
      final runtime = RecordingRuntime(
        const LocalRuntimeState(loaded: true, status: runningStatus),
      );
      final settings = FakeSettings(
        const AppSettings(loaded: true, foldCompletedTurns: false),
      );
      await tester.pumpWidget(
        goldenApp(
          home: const SettingsScreen(),
          brightness: Brightness.light,
          overrides: [
            activeHostProvider.overrideWith(
              () => FixedActiveHost(HostRef.local),
            ),
            hostsProvider.overrideWith(FixedHosts.new),
            localRuntimeProvider.overrideWith(() => runtime),
            settingsProvider.overrideWith(() => settings),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final page = tester.widget<AppPage>(find.byType(AppPage));
      final engine = find.byKey(
        SpotKey(SettingsIndex.entry(SettingsPageId.engine).id),
      );
      expect(
        find.descendant(of: engine, matching: find.text(appL10n.commonRunning)),
        findsOneWidget,
      );

      runtime.emit(
        runtime.initial.copyWith(notice: const RuntimeNotice(1, 'fixture')),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<AppPage>(find.byType(AppPage)), same(page));

      await runtime.stop();
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: engine, matching: find.text(appL10n.commonStopped)),
        findsOneWidget,
      );

      final fold = find.descendant(
        of: find.byKey(SpotKey(Spots.foldTurns.id)),
        matching: find.byType(Switch),
      );
      expect(tester.widget<Switch>(fold).value, isFalse);
      await settings.setFoldCompletedTurns(true);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(fold).value, isTrue);
    },
  );
}
