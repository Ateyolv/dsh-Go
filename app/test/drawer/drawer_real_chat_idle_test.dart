// Check the drawer with the real idle chat underneath, not only an empty box.
import 'package:dsh_app/state/onboarding_state.dart';
import 'package:dsh_app/state/chat_state.dart';
import 'package:dsh_app/state/workspaces_state.dart';
import 'package:dsh_app/state/session_attention_state.dart';
import 'package:dsh_app/ui/shell/home_shell.dart';
import 'package:dsh_app/ui/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../chat/support/harness.dart' as chat;
import '../chat/support/sample_chat.dart' as fixture;
import '../shell/golden_harness.dart' as shell;
import 'support.dart';

class _ReadyWorkspaces extends WorkspacesController {
  @override
  WorkspacesState build() => const WorkspacesState(status: WorkspacesStatus.ready);
}

void main() {
  for (final session in <String?>[null, 'idle-session', 'completed-session']) {
    testWidgets('open drawer and real idle chat settle: session=$session', (tester) async {
      SharedPreferences.setMockInitialValues({});
      shell.usePhoneSurface(tester);
      final harness = chat.ChatHarness(
        session: session,
        states: {
          'completed-session': ChatState(
            loading: false,
            items: [
              fixture.user(1, '检查示例。'),
              fixture.assistant(2, '正在检查。', reasoning: '先读取示例文件。'),
              fixture.tool('finished-read', 'read', {'file_path': 'fixture.dart'}, result: 'done'),
              fixture.assistant(3, '已完成。', isFinalAnswer: true),
            ],
          ),
        },
        extra: [
          workspacesProvider.overrideWith(_ReadyWorkspaces.new),
          onboardingPrefsProvider.overrideWith(shell.FakeOnboardingPrefs.new),
          pendingInteractionsProvider.overrideWith(() => FixedPending(const {})),
          unreadSessionIdsProvider.overrideWithValue(const {}),
        ],
      );
      await tester.pumpWidget(
        chat.testApp(
          Theme(
            data: buildLightTheme(fluid: true),
            child: const AppMotionScope(fluid: true, child: HomeShell(initiallyOpen: true)),
          ),
          overrides: harness.overrides,
        ),
      );
      final context = tester.element(find.byType(HomeShell));
      expect(AppMotion.reduced(context), isFalse);
      expect(AppMotion.fluid(context), isTrue);
      await chat.pumpFrames(tester, 12);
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
