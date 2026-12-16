// The model sheet: model cards, provider routes and the capsule effort selector.
// Behaviour, geometry (insets, equal cards, one dismissal handle) and goldens
// (light + dark). Layout changes require visual review before regenerating
// baselines with `flutter test --update-goldens test/chat/model_sheet_test.dart`.

import 'package:dsh_app/state/chat_state.dart';
import 'package:dsh_app/state/models_state.dart';
import 'package:dsh_app/state/settings_state.dart';
import 'package:dsh_app/ui/chat/chat_screen.dart';
import 'package:dsh_app/ui/chat/empty_state.dart';
import 'package:dsh_app/ui/chat/model_sheet.dart';
import 'package:dsh_app/ui/chat/widgets/whale_tail.dart';
import 'package:dsh_app/ui/common/app_sheet.dart';
import 'package:dsh_app/ui/common/segmented_pill.dart';
import 'package:dsh_app/ui/common/sheet_title_bar.dart';
import 'package:dsh_app/ui/theme/theme.dart';
import 'package:dsh_client/dsh_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

const _off = ReasoningEffort('off', 'Off', null);
const _high = ReasoningEffort('high', 'High', null);

/// DeepSeek (two models with efforts) + OpenRouter (one without efforts).
final multiCatalog = ModelCatalog(
  defaultSelection: testCatalog.defaultSelection,
  routableProviders: const ['deepseek-official', 'openrouter'],
  groups: [
    ...testCatalog.groups,
    const ProviderGroup('openrouter', 'OpenRouter', [
      ModelInfo(provider: 'openrouter', id: 'moonshotai/kimi-k2', name: 'Kimi-K2', description: '长上下文，擅长写代码'),
      ModelInfo(
        provider: 'openrouter',
        id: 'z-ai/glm-4.6',
        name: 'GLM-4.6',
        description: '智谱的通用模型',
        efforts: [_off, _high],
        defaultEffort: 'high',
      ),
      ModelInfo(provider: 'openrouter', id: 'qwen/qwen3-coder', name: 'Qwen3-Coder', description: '阿里的代码模型'),
    ]),
  ],
  failures: const [],
);

const _low = ReasoningEffort('low', 'Low', null);
const _medium = ReasoningEffort('medium', 'Medium', null);
const _max = ReasoningEffort('max', 'Max', null);

const _routedCatalog = ModelCatalog(
  defaultSelection: ModelSelection(provider: 'alpha', model: 'alpha-6.2', reasoningEffort: 'high'),
  routableProviders: ['alpha', 'beta', 'plain', 'other'],
  groups: [
    ProviderGroup('alpha', 'Alpha', [
      ModelInfo(provider: 'alpha', id: 'alpha-6.10', name: 'GPT-6.10', efforts: [_off, _high]),
      ModelInfo(
        provider: 'alpha',
        id: 'alpha-6.2',
        name: 'GPT-6.2',
        efforts: [_off, _low, _high, _max],
        defaultEffort: 'high',
      ),
    ]),
    ProviderGroup('beta', 'Beta', [
      ModelInfo(
        provider: 'beta',
        id: 'relay/gpt-6.2',
        name: 'gpt_6.2',
        efforts: [_off, _low, _medium],
        defaultEffort: 'medium',
      ),
      ModelInfo(provider: 'beta', id: 'beta-6.10', name: 'GPT 6.10', efforts: [_off, _high]),
    ]),
    ProviderGroup('plain', 'Plain', [ModelInfo(provider: 'plain', id: 'plain-6.2', name: 'GPT 6.2')]),
    ProviderGroup('other', 'Other', [ModelInfo(provider: 'other', id: 'other-model', name: 'Alpha Only')]),
  ],
  failures: [],
);

/// DeepSeek + a custom provider whose models think but name no default
/// effort (what the pi-ai adapter lists for a hand-declared model).
final customCatalog = ModelCatalog(
  defaultSelection: testCatalog.defaultSelection,
  routableProviders: const ['deepseek-official', 'custom-mygw'],
  groups: [
    ...testCatalog.groups,
    const ProviderGroup('custom-mygw', 'My Gateway', [
      ModelInfo(provider: 'custom-mygw', id: 'qwen3-coder', name: 'Qwen3 Coder', efforts: [_off, _low, _medium, _high]),
      ModelInfo(provider: 'custom-mygw', id: 'glm-4.6', name: 'GLM 4.6', efforts: [_off, _high, _max]),
    ]),
  ],
  failures: const [],
);

/// More channels than one capsule row holds.
final crowdedCatalog = ModelCatalog(
  defaultSelection: testCatalog.defaultSelection,
  routableProviders: const [],
  groups: [
    ...multiCatalog.groups,
    for (final (id, name) in const [('siliconflow', 'SiliconFlow'), ('volcengine', '火山引擎方舟'), ('aliyun', '阿里云百炼')])
      ProviderGroup(id, name, [ModelInfo(provider: id, id: '$id-ds', name: 'DeepSeek-V4-Pro')]),
  ],
  failures: const [],
);

/// A third-party channel whose long names the user saw cut ("GPT 5.6 ···").
/// The name lane is only ~109 dp on a 390 dp phone: 16 on one line does not fit.
const longNameCatalog = ModelCatalog(
  defaultSelection: ModelSelection(provider: 'chatgpt', model: 'gpt-6-astra-pro'),
  routableProviders: ['chatgpt'],
  groups: [
    ProviderGroup('chatgpt', 'ChatGPT', [
      ModelInfo(provider: 'chatgpt', id: 'gpt-5.6-terra', name: 'GPT-5.6 Terra', description: '长上下文，擅长复杂推理'),
      ModelInfo(provider: 'chatgpt', id: 'gpt-6-astra', name: 'GPT-6 Astra', description: '新一代旗舰'),
      ModelInfo(provider: 'chatgpt', id: 'gpt-5.6-mini', name: 'GPT-5.6 Mini', description: '轻量快速'),
      ModelInfo(provider: 'chatgpt', id: 'gpt-6-astra-pro', name: 'GPT-6 Astra Pro', description: '代理与工具调用'),
    ]),
  ],
  failures: [],
);

/// #1627: a gateway's display names carry the price ("GLM-5.3 · x0.79"), a
/// custom channel's may be the full model id.
const priceTagCatalog = ModelCatalog(
  defaultSelection: ModelSelection(provider: 'gw', model: 'glm-5.3'),
  routableProviders: ['gw'],
  groups: [
    ProviderGroup('gw', 'Gateway', [
      ModelInfo(provider: 'gw', id: 'glm-5.3', name: 'GLM-5.3 · x0.79'),
      ModelInfo(provider: 'gw', id: 'qwen3-coder-480b', name: 'Qwen3-Coder-480B-A35B-Instruct · x1.20'),
    ]),
  ],
  failures: [],
);

ChatHarness _harness(ModelCatalog catalog, {ModelSelection? model}) => ChatHarness(
  session: model == null ? null : 's1',
  states: {if (model != null) 's1': ChatState(loading: false, model: model)},
  catalog: catalog,
);

Future<ChatHarness> _openSheet(
  WidgetTester tester,
  ChatHarness harness, {
  Brightness brightness = Brightness.light,
}) async {
  usePhoneView(tester);
  mockClipboard(tester);
  await tester.pumpWidget(testApp(const ChatScreen(), brightness: brightness, overrides: harness.overrides));
  await pumpFrames(tester, 6);
  await tester.tap(find.byType(TextField));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.tap(find.byKey(const ValueKey('composer-model')));
  await pumpFrames(tester, 8);
  return harness;
}

/// Opens the sheet from a bare page, so a large-text test measures the sheet
/// itself rather than the chat shell behind it.
Future<void> _openSheetAlone(
  WidgetTester tester,
  ModelCatalog catalog, {
  double textScale = 1,
  bool confirmSelection = false,
  ValueChanged<ModelSelection>? onSelected,
}) async {
  usePhoneView(tester);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  mockClipboard(tester);
  await tester.pumpWidget(
    testApp(
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showModelSheet(
                context,
                current: catalog.defaultSelection,
                confirmSelection: confirmSelection,
                onSelected: onSelected ?? (_) {},
              ),
              child: const Text('打开模型'),
            ),
          ),
        ),
      ),
      overrides: _harness(catalog).overrides,
    ),
  );
  await pumpFrames(tester, 4);
  await tester.tap(find.text('打开模型'));
  await pumpFrames(tester, 8);
}

Finder _card(String name) => find.ancestor(of: find.text(name), matching: find.byType(GlassSurface)).first;

ModelSelection? _picked(WidgetTester tester, ChatHarness harness) {
  final container = ProviderScope.containerOf(tester.element(find.byType(ChatScreen)));
  return harness.session == null ? container.read(pendingModelProvider) : harness.controllers['s1']!.models.lastOrNull;
}

void main() {
  setUpAll(() async {
    await loadTestFonts();
    await WhaleSprites.load();
    chatClock = () => DateTime(2026, 10, 23, 15, 20);
  });

  testWidgets('a phone\'s model row keeps complete actionable speech', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    final harness = ChatHarness(
      session: 's1',
      states: {'s1': const ChatState(loading: false, title: '修复登录页重复提交并补上连点测试')},
    );
    await tester.pumpWidget(testApp(const ChatScreen(), overrides: harness.overrides));
    await pumpFrames(tester);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      tester.getSemantics(find.bySemanticsLabel('模型：V4 Pro，思考深度高')),
      isSemantics(isButton: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  test('starting effort: the model\'s default, else 中, else the lowest that thinks', () {
    ModelInfo model(List<ReasoningEffort> efforts, {String? defaultEffort}) =>
        ModelInfo(provider: 'p', id: 'm', name: 'M', efforts: efforts, defaultEffort: defaultEffort);
    expect(startingEffort(model(const [])), isNull);
    expect(startingEffort(model(const [_off, _low, _high, _max], defaultEffort: 'high')), 'high');
    expect(startingEffort(model(const [_off, _low, _medium, _high])), 'medium');
    expect(startingEffort(model(const [_off, _high, _max])), 'high');
    expect(startingEffort(model(const [_low, _high])), 'low');
    expect(startingEffort(model(const [_off])), 'off');
    expect(
      startingEffort(model(const [_off, _medium], defaultEffort: 'max')),
      'medium',
      reason: 'a default the model does not list is ignored',
    );
  });

  test('short names drop the DeepSeek prefix', () {
    expect(shortModelName('DeepSeek-V4-Pro'), 'V4 Pro');
    expect(shortModelName('deepseek_v41_flash'), 'V41 Flash');
    expect(shortModelName('GLM-4.6'), 'GLM 4.6');
    expect(shortModelName('DeepSeek'), 'DeepSeek');
    // A relay's vendor/model id keeps only the model's own name.
    expect(shortModelName('deepseek/deepseek-v4.1-flash-1017-free'), 'V4.1 Flash 1017 Free');
    // Another vendor's path stays: two vendors' same-named models still read apart.
    expect(shortModelName('vendor-a/shared'), isNot(shortModelName('vendor-b/shared')));
  });

  group('behaviour', () {
    testWidgets('one provider: model cards, a selected provider and then efforts', (tester) async {
      await _openSheet(tester, _harness(testCatalog));
      expect(find.text('选择模型'), findsOneWidget);
      expect(find.text('服务商'), findsOneWidget);
      expect(find.text('DeepSeek'), findsOneWidget);
      expect(find.text('V4 Pro'), findsOneWidget);
      expect(find.text('V41 Flash'), findsOneWidget);
      expect(find.text('思考深度'), findsOneWidget);
      expect(find.byType(SegmentedPill<String>), findsOneWidget, reason: 'only efforts have multiple options');
      expect(
        tester.getRect(find.byKey(const ValueKey('model-list'))).bottom,
        lessThan(tester.getRect(find.text('服务商')).top),
      );
      expect(tester.getRect(find.text('DeepSeek')).bottom, lessThan(tester.getRect(find.text('思考深度')).top));
      for (final label in ['不思考', '低', '高', '最高']) {
        expect(find.text(label), findsOneWidget);
      }
    });

    testWidgets('all models are visible and providers follow the selected model, not a filter', (tester) async {
      final harness = await _openSheet(
        tester,
        _harness(
          multiCatalog,
          model: const ModelSelection(provider: 'openrouter', model: 'z-ai/glm-4.6', reasoningEffort: 'off'),
        ),
      );
      for (final name in ['GLM 4.6', 'Kimi K2', 'Qwen3 Coder', 'V4 Pro', 'V41 Flash']) {
        expect(find.text(name), findsOneWidget);
      }
      expect(find.text('OpenRouter'), findsOneWidget);
      expect(find.text('DeepSeek'), findsNothing, reason: 'not a provider for the selected GLM');
      expect(harness.controllers['s1']!.models, isEmpty, reason: 'opening does not pick a route');

      await tester.tap(find.text('V41 Flash'));
      await pumpFrames(tester, 4);
      final picked = _picked(tester, harness)!;
      expect(picked.provider, 'deepseek-official');
      expect(picked.model, 'deepseek-flash');
      expect(picked.reasoningEffort, 'off', reason: 'supported: kept');
      expect(find.text('DeepSeek'), findsOneWidget);
      expect(find.text('OpenRouter'), findsNothing);
      expect(find.text('GLM 4.6'), findsOneWidget, reason: 'model cards are never provider-filtered');
      expect(find.text('选择模型'), findsOneWidget, reason: 'stays open');
    });

    testWidgets('agent model ids and labels use the shared generic cards unchanged', (tester) async {
      usePhoneView(tester);
      final picked = <String>[];
      await tester.pumpWidget(
        testApp(
          Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(SheetTitleBar.inset),
              child: ModelCardGrid<String>(
                entries: const [
                  (
                    value: 'anthropic/claude-sonnet-4-5-20250929',
                    key: ValueKey('sonnet'),
                    name: 'Sonnet 4.5',
                    description: 'Agent model',
                  ),
                  (value: 'opus', key: ValueKey('opus'), name: 'Opus 4.5', description: null),
                ],
                selected: const ValueKey('sonnet'),
                onPick: picked.add,
              ),
            ),
          ),
        ),
      );
      await pumpFrames(tester, 4);
      expect(find.text('Sonnet 4.5'), findsOneWidget);
      await tester.tap(find.text('Sonnet 4.5'));
      expect(picked, ['anthropic/claude-sonnet-4-5-20250929']);
      await tester.tap(find.text('Opus 4.5'));
      expect(picked.last, 'opus');
      expect(tester.takeException(), isNull);
    });

    testWidgets('a model without efforts folds the effort selector away', (tester) async {
      final harness = await _openSheet(tester, _harness(multiCatalog));
      await tester.tap(find.text('Kimi K2'));
      await pumpFrames(tester, 6);
      final picked = _picked(tester, harness)!;
      expect(picked.provider, 'openrouter');
      expect(picked.model, 'moonshotai/kimi-k2');
      expect(picked.reasoningEffort, isNull);
      expect(find.text('思考深度'), findsNothing);

      await tester.tap(find.text('GLM 4.6'));
      await pumpFrames(tester, 6);
      expect(find.text('思考深度'), findsOneWidget);
      expect(_picked(tester, harness)!.reasoningEffort, 'high');
    });

    testWidgets('a custom model with no default starts at 中, else its lowest thinking level', (tester) async {
      final harness = await _openSheet(
        tester,
        _harness(
          customCatalog,
          model: const ModelSelection(provider: 'deepseek-official', model: 'deepseek-v4-pro', reasoningEffort: 'max'),
        ),
      );
      await tester.tap(find.text('Qwen3 Coder'));
      await pumpFrames(tester, 6);
      expect(_picked(tester, harness)!.provider, 'custom-mygw');
      expect(_picked(tester, harness)!.reasoningEffort, 'medium', reason: 'not 不思考');
      expect(tester.widget<SegmentedPill<String>>(find.byType(SegmentedPill<String>).last).selected, 'medium');

      await tester.tap(find.text('GLM 4.6'));
      await pumpFrames(tester, 6);
      expect(_picked(tester, harness)!.reasoningEffort, 'high', reason: 'no 中: the lowest that thinks');
    });

    testWidgets('cross-provider duplicates appear once in case-insensitive natural model order', (tester) async {
      await _openSheet(tester, _harness(_routedCatalog));
      expect(find.text('GPT 6.2'), findsOneWidget);
      expect(find.text('GPT 6.10'), findsOneWidget);
      final names = tester
          .widgetList<Text>(find.descendant(of: find.byKey(const ValueKey('model-list')), matching: find.byType(Text)))
          .map((text) => text.data)
          .where((name) => ['Alpha Only', 'GPT 6.2', 'GPT 6.10'].contains(name));
      expect(names, ['Alpha Only', 'GPT 6.2', 'GPT 6.10']);
      final providers = tester.widget<SegmentedPill<String>>(find.byType(SegmentedPill<String>).first);
      expect(providers.segments.map((segment) => segment.value), ['alpha', 'beta', 'plain']);
      expect(providers.selected, 'alpha');
      expect(find.text('Other'), findsNothing, reason: 'only this model\'s providers are offered');
    });

    testWidgets('picking another model keeps the current provider if it offers that model', (tester) async {
      final harness = await _openSheet(
        tester,
        _harness(
          _routedCatalog,
          model: const ModelSelection(provider: 'beta', model: 'relay/gpt-6.2', reasoningEffort: 'off'),
        ),
      );
      await tester.tap(find.text('GPT 6.10'));
      await pumpFrames(tester, 6);
      final picked = _picked(tester, harness)!;
      expect(picked.provider, 'beta');
      expect(picked.model, 'beta-6.10', reason: 'not the display representative\'s alpha route');
      expect(picked.reasoningEffort, 'off');
      final providers = tester.widget<SegmentedPill<String>>(find.byType(SegmentedPill<String>).first);
      expect(providers.segments.map((segment) => segment.value), ['alpha', 'beta']);
      expect(providers.selected, 'beta');
      expect(find.text('Plain'), findsNothing);
    });

    testWidgets('provider switches use original routes and route-specific efforts', (tester) async {
      final semantics = tester.ensureSemantics();
      final harness = await _openSheet(tester, _harness(_routedCatalog));
      await tester.tap(find.text('Beta'));
      await pumpFrames(tester, 6);
      var picked = _picked(tester, harness)!;
      expect(picked.provider, 'beta');
      expect(picked.model, 'relay/gpt-6.2');
      expect(picked.reasoningEffort, 'medium', reason: 'high is unsupported: use the target route default');
      final efforts = tester.widget<SegmentedPill<String>>(find.byType(SegmentedPill<String>).last);
      expect(efforts.segments.map((segment) => segment.value), ['off', 'low', 'medium']);
      expect(efforts.selected, 'medium');
      expect(find.text('最高'), findsNothing, reason: 'not the union of the model\'s provider effort lists');
      expect(
        tester.getSemantics(find.bySemanticsLabel('GPT 6.2')),
        isSemantics(isButton: true, isSelected: true, hasTapAction: true),
      );

      await tester.tap(find.text('Plain'));
      await pumpFrames(tester, 6);
      picked = _picked(tester, harness)!;
      expect(picked.provider, 'plain');
      expect(picked.model, 'plain-6.2');
      expect(picked.reasoningEffort, isNull);
      expect(find.text('思考深度'), findsNothing);

      await tester.tap(find.text('Alpha'));
      await pumpFrames(tester, 6);
      picked = _picked(tester, harness)!;
      expect(picked.provider, 'alpha');
      expect(picked.model, 'alpha-6.2');
      expect(picked.reasoningEffort, 'high', reason: 'thinking resumes from this route\'s default');
      expect(find.text('GPT 6.2'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('GPT 6.2')),
        isSemantics(isButton: true, isSelected: true, hasTapAction: true),
      );
      semantics.dispose();
    });

    testWidgets('switching providers preserves an effort supported by the target route', (tester) async {
      final harness = await _openSheet(
        tester,
        _harness(
          _routedCatalog,
          model: const ModelSelection(provider: 'alpha', model: 'alpha-6.2', reasoningEffort: 'low'),
        ),
      );
      await tester.tap(find.text('Beta'));
      await pumpFrames(tester, 6);
      expect(_picked(tester, harness)!.reasoningEffort, 'low');
    });

    testWidgets('a provider callback from the previous model cannot restore that model', (tester) async {
      final harness = await _openSheet(tester, _harness(_routedCatalog, model: _routedCatalog.defaultSelection));
      final oldProviderPick = tester.widget<SegmentedPill<String>>(find.byType(SegmentedPill<String>).first).onChanged!;
      await tester.tap(find.text('GPT 6.10'));
      await pumpFrames(tester, 6);
      final current = _picked(tester, harness)!;
      expect(current.provider, 'alpha');
      expect(current.model, 'alpha-6.10');
      final calls = harness.controllers['s1']!.models.length;
      oldProviderPick('beta');
      await pumpFrames(tester, 6);
      expect(_picked(tester, harness)!.toJson(), current.toJson());
      expect(harness.controllers['s1']!.models, hasLength(calls), reason: 'the retired provider callback is ignored');
    });

    testWidgets('a quick provider pick cancels the previous effort dismissal timer', (tester) async {
      final harness = await _openSheet(tester, _harness(_routedCatalog));
      await tester.tap(find.text('最高'));
      await tester.pump(const Duration(milliseconds: 16));
      expect(_picked(tester, harness)!.reasoningEffort, 'max');
      await tester.tap(find.text('Beta'));
      await tester.pump(const Duration(milliseconds: 700));
      await pumpFrames(tester, 4);
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(_picked(tester, harness)!.provider, 'beta');
      expect(_picked(tester, harness)!.reasoningEffort, 'medium');
    });

    testWidgets('confirmation keeps model, provider and effort changes local until Save', (tester) async {
      final picked = <ModelSelection>[];
      await _openSheetAlone(tester, _routedCatalog, confirmSelection: true, onSelected: picked.add);
      await tester.tap(find.text('GPT 6.10'));
      await pumpFrames(tester, 4);
      await tester.tap(find.text('Beta'));
      await pumpFrames(tester, 4);
      await tester.tap(find.text('不思考'));
      await pumpFrames(tester, 8);
      expect(picked, isEmpty);
      expect(find.byType(BottomSheet), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, '保存'));
      await pumpFrames(tester, 6);
      expect(picked, hasLength(1));
      expect(picked.single.provider, 'beta');
      expect(picked.single.model, 'beta-6.10');
      expect(picked.single.reasoningEffort, 'off');
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('cancelling confirmation discards the model, provider and effort draft', (tester) async {
      final picked = <ModelSelection>[];
      await _openSheetAlone(tester, _routedCatalog, confirmSelection: true, onSelected: picked.add);
      await tester.tap(find.text('GPT 6.10'));
      await pumpFrames(tester, 4);
      await tester.tap(find.text('Beta'));
      await pumpFrames(tester, 4);
      await tester.tap(find.text('不思考'));
      await pumpFrames(tester, 8);
      await tester.binding.handlePopRoute();
      await pumpFrames(tester, 6);
      expect(picked, isEmpty);
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('an effort applies at once, then the sheet closes', (tester) async {
      final harness = await _openSheet(tester, _harness(testCatalog));
      await tester.tap(find.text('最高'));
      await tester.pump();
      expect(_picked(tester, harness)!.reasoningEffort, 'max');
      expect(find.text('思考深度'), findsOneWidget, reason: 'thumb first');
      await pumpFrames(tester, 8);
      expect(find.text('思考深度'), findsNothing);
      expect(find.text('V4 Pro 最高'), findsOneWidget);
    });

    testWidgets('cards read as selectable buttons to a screen reader', (tester) async {
      final semantics = tester.ensureSemantics();
      final harness = await _openSheet(tester, _harness(testCatalog));
      expect(
        tester.getSemantics(find.bySemanticsLabel('V4 Pro，更强的推理与编码')),
        isSemantics(isButton: true, isSelected: true, hasTapAction: true),
      );
      final flash = find.bySemanticsLabel('V41 Flash，更快、更省');
      expect(tester.getSemantics(flash), isSemantics(isButton: true, isSelected: false, hasTapAction: true));
      tester.semantics.tap(find.semantics.byLabel('V41 Flash，更快、更省'));
      await pumpFrames(tester, 2);
      expect(_picked(tester, harness)!.model, 'deepseek-flash');
      semantics.dispose();
    });

    testWidgets('crowded providers share one model card and scroll sideways', (tester) async {
      final harness = await _openSheet(tester, _harness(crowdedCatalog));
      final model = find.descendant(of: find.byKey(const ValueKey('model-list')), matching: find.text('V4 Pro'));
      expect(model, findsOneWidget, reason: 'the same model on four providers is one card');
      expect(find.byType(SegmentedPill<String>), findsOneWidget, reason: 'the effort selector');
      final providers = find.byWidgetPredicate(
        (widget) => widget is ListView && widget.scrollDirection == Axis.horizontal,
      );
      expect(providers, findsOneWidget);
      expect(find.text('OpenRouter'), findsNothing, reason: 'OpenRouter does not offer the selected model');
      await tester.drag(providers, const Offset(-300, 0));
      await pumpFrames(tester, 4);
      await tester.tap(find.text('阿里云百炼'));
      await pumpFrames(tester, 6);
      expect(_picked(tester, harness)!.provider, 'aliyun');
      expect(_picked(tester, harness)!.model, 'aliyun-ds');
      expect(_picked(tester, harness)!.reasoningEffort, isNull);
      expect(model, findsOneWidget);
      expect(find.text('Kimi K2'), findsOneWidget, reason: 'model cards remain global');
      expect(tester.takeException(), isNull);
    });

    testWidgets('the bounded model list scrolls without moving providers and efforts', (tester) async {
      final catalog = ModelCatalog(
        defaultSelection: const ModelSelection(provider: 'p', model: 'model-0', reasoningEffort: 'high'),
        routableProviders: const ['p'],
        groups: [
          ProviderGroup('p', 'Provider', [
            for (var i = 0; i < 40; i++)
              ModelInfo(provider: 'p', id: 'model-$i', name: 'Model $i', efforts: const [_off, _high]),
          ]),
        ],
        failures: const [],
      );
      await _openSheetAlone(tester, catalog);
      final list = find.byKey(const ValueKey('model-list'));
      final scroll = tester.state<ScrollableState>(find.descendant(of: list, matching: find.byType(Scrollable)).first);
      final providers = tester.getRect(find.text('服务商'));
      final efforts = tester.getRect(find.text('思考深度'));
      final height = tester.view.physicalSize.height / tester.view.devicePixelRatio;
      expect(tester.getRect(list).height, lessThanOrEqualTo(height * 0.4 + 0.5));
      final before = scroll.position.pixels;
      await tester.drag(list, const Offset(0, -250));
      await pumpFrames(tester, 6);
      expect(scroll.position.pixels, greaterThan(before));
      expect(tester.getRect(find.text('服务商')), providers);
      expect(tester.getRect(find.text('思考深度')), efforts);
      expect(tester.takeException(), isNull);
    });

    testWidgets('no key: one line and one button', (tester) async {
      await _openSheet(
        tester,
        ChatHarness(
          settings: const AppSettings(loaded: true),
          catalog: ModelCatalog.fromJson(const {'groups': <Object?>[]}),
        ),
      );
      expect(find.text('需要 API Key'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, '填写 API Key'), findsOneWidget);
      // The other way in: a provider with its own Base URL and key.
      expect(find.widgetWithText(TextButton, '添加其他渠道'), findsOneWidget);
    });

    testWidgets('set up but empty: one way to the channels page', (tester) async {
      await _openSheet(
        tester,
        ChatHarness(
          settings: const AppSettings(loaded: true, customProviderIds: {'custom-mygw'}),
          catalog: ModelCatalog.fromJson(const {'groups': <Object?>[]}),
        ),
      );
      expect(find.text('暂无可用模型'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, '管理渠道'), findsOneWidget);
      expect(find.text('添加其他渠道'), findsNothing);
    });
  });

  group('long names', () {
    testWidgets('a third-party name shows whole instead of one cut line', (tester) async {
      await _openSheet(tester, _harness(longNameCatalog));
      for (final name in const ['GPT 5.6 Terra', 'GPT 6 Astra']) {
        final text = find.text(name);
        expect(text, findsOneWidget);
        expect(tester.widget<Text>(text).maxLines, 2, reason: 'a long name may use a second line');
        expect(tester.renderObject<RenderParagraph>(text).didExceedMaxLines, isFalse, reason: '$name fits whole');
      }
      // The description keeps its single line, cut with an ellipsis.
      expect(tester.widget<Text>(find.text('长上下文，擅长复杂推理')).maxLines, 1);
      expect(tester.takeException(), isNull);
    });

    for (final scale in [1.0, 1.3]) {
      testWidgets('long names wrap whole and the row stays equal (text ×$scale)', (tester) async {
        await _openSheetAlone(tester, longNameCatalog, textScale: scale);
        for (final name in const ['GPT 5.6 Terra', 'GPT 6 Astra']) {
          final text = find.text(name);
          expect(tester.widget<Text>(text).maxLines, 2);
          expect(tester.renderObject<RenderParagraph>(text).didExceedMaxLines, isFalse, reason: '$name fits whole');
        }
        final mini = tester.getRect(_card('GPT 5.6 Mini'));
        final terra = tester.getRect(_card('GPT 5.6 Terra'));
        expect(mini.width, moreOrLessEquals(terra.width, epsilon: 0.5));
        expect(
          mini.height,
          moreOrLessEquals(terra.height, epsilon: 0.5),
          reason: 'the sorted row is as tall as its taller name',
        );
        expect(mini.top, moreOrLessEquals(terra.top, epsilon: 0.5));
        expect(terra.left - mini.right, moreOrLessEquals(12, epsilon: 0.5));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('at 2× text names too long for half a row get the whole row, nothing overflows', (tester) async {
      await _openSheetAlone(tester, longNameCatalog, textScale: 2);
      for (final name in const ['GPT 5.6 Terra', 'GPT 6 Astra']) {
        expect(
          tester.renderObject<RenderParagraph>(find.text(name)).didExceedMaxLines,
          isFalse,
          reason: '$name fits whole',
        );
      }
      final terra = tester.getRect(_card('GPT 5.6 Terra'));
      final astra = tester.getRect(_card('GPT 6 Astra'));
      expect(terra.left, moreOrLessEquals(astra.left, epsilon: 0.5), reason: 'one column');
      expect(terra.width, moreOrLessEquals(astra.width, epsilon: 0.5));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a name with its price after it gets the whole row (#1627)', (tester) async {
      await _openSheetAlone(tester, priceTagCatalog, textScale: 1.3);
      for (final name in const ['GLM 5.3 · X0.79', 'Qwen3 Coder 480B A35B Instruct · X1.20']) {
        expect(
          tester.renderObject<RenderParagraph>(find.text(name)).didExceedMaxLines,
          isFalse,
          reason: '$name fits whole',
        );
      }
      final glm = tester.getRect(_card('GLM 5.3 · X0.79'));
      final qwen = tester.getRect(_card('Qwen3 Coder 480B A35B Instruct · X1.20'));
      expect(glm.left, moreOrLessEquals(qwen.left, epsilon: 0.5), reason: 'one column');
      expect(tester.takeException(), isNull);
    });
  });

  group('geometry', () {
    for (final scale in [1.0, 1.3]) {
      testWidgets('20 in from both sides, equal cards (text ×$scale)', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await _openSheet(tester, _harness(testCatalog));
        final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;

        final pro = tester.getRect(_card('V4 Pro'));
        final flash = tester.getRect(_card('V41 Flash'));
        expect(pro.left, moreOrLessEquals(SheetTitleBar.inset, epsilon: 0.5));
        expect(width - flash.right, moreOrLessEquals(SheetTitleBar.inset, epsilon: 0.5));
        expect(pro.width, moreOrLessEquals(flash.width, epsilon: 0.5));
        expect(pro.height, moreOrLessEquals(flash.height, epsilon: 0.5));
        expect(pro.top, moreOrLessEquals(flash.top, epsilon: 0.5));
        expect(flash.left - pro.right, moreOrLessEquals(12, epsilon: 0.5));

        expect(
          tester.getRect(find.byKey(const ValueKey('model-list'))).bottom,
          lessThan(tester.getRect(find.text('服务商')).top),
        );
        expect(tester.getRect(find.text('DeepSeek')).bottom, lessThan(tester.getRect(find.text('思考深度')).top));

        // The effort pill spans exactly the cards' width.
        final pills = find.byType(SegmentedPill<String>);
        for (var i = 0; i < pills.evaluate().length; i++) {
          final pill = tester.getRect(pills.at(i));
          expect(pill.left, moreOrLessEquals(pro.left, epsilon: 0.5));
          expect(pill.right, moreOrLessEquals(flash.right, epsilon: 0.5));
        }

        // Removing the close key must also reclaim its column and gutter.
        final title = tester.getRect(find.text('选择模型'));
        expect(find.byType(SheetDragHandle), findsOneWidget);
        expect(find.byTooltip('关闭'), findsNothing);
        expect(title.left, moreOrLessEquals(SheetTitleBar.inset, epsilon: 0.5));
        expect(width - title.right, moreOrLessEquals(SheetTitleBar.inset, epsilon: 0.5));
        expect(tester.takeException(), isNull);
      });
    }
  });

  for (final brightness in Brightness.values) {
    final suffix = brightness == Brightness.dark ? 'dark' : 'light';

    group('goldens ($suffix)', () {
      testWidgets('two channels, effort shown', (tester) async {
        await _openSheet(
          tester,
          _harness(
            multiCatalog,
            model: const ModelSelection(provider: 'openrouter', model: 'z-ai/glm-4.6', reasoningEffort: 'high'),
          ),
          brightness: brightness,
        );
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/model_sheet_channels_$suffix.png'));
      });

      testWidgets('a model without efforts', (tester) async {
        await _openSheet(
          tester,
          _harness(
            multiCatalog,
            model: const ModelSelection(provider: 'openrouter', model: 'moonshotai/kimi-k2'),
          ),
          brightness: brightness,
        );
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/model_sheet_no_effort_$suffix.png'));
      });

      testWidgets('crowded channels', (tester) async {
        await _openSheet(tester, _harness(crowdedCatalog), brightness: brightness);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/model_sheet_crowded_$suffix.png'));
      });
    });
  }
}
