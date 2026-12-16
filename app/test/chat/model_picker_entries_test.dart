import 'package:dsh_app/ui/chat/model_picker_entries.dart';
import 'package:dsh_client/dsh_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('empty providers contribute no model entries', () {
    expect(modelPickerEntries(const [ProviderGroup('empty', 'Empty', [])]), isEmpty);
  });

  test('full names deduplicate across providers without replacing their routes', () {
    const official = ModelInfo(provider: 'official', id: 'gpt-6.2', name: 'GPT-6.2');
    const relay = ModelInfo(provider: 'relay', id: 'openai/gpt-6.2', name: '  gpt_6.2  ');
    const custom = ModelInfo(provider: 'custom', id: 'custom-6.2', name: 'GPT 6.2');
    final entries = modelPickerEntries(const [
      ProviderGroup('official', 'Official', [official]),
      ProviderGroup('relay', 'Relay', [relay]),
      ProviderGroup('custom', 'Custom', [custom]),
    ]);

    expect(entries, hasLength(1));
    expect(entries.single.display, same(official));
    expect(entries.single.routes, [same(official), same(relay), same(custom)]);
    expect(entries.single.pickRoute(const ModelSelection(provider: 'relay', model: 'openai/gpt-6.2')), same(relay));
  });

  test('the same exact model id also groups different provider display names', () {
    const official = ModelInfo(provider: 'official', id: 'shared-model', name: 'Official Model');
    const gateway = ModelInfo(provider: 'gateway', id: 'shared-model', name: 'Gateway Model');
    final entries = modelPickerEntries(const [
      ProviderGroup('official', 'Official', [official]),
      ProviderGroup('gateway', 'Gateway', [gateway]),
    ]);

    expect(entries, hasLength(1));
    expect(entries.single.routes, [same(official), same(gateway)]);
    expect(entries.single.display, same(official));
  });

  test('a name and id bridge coalesces compatible display groups', () {
    const a = ModelInfo(provider: 'a', id: 'first-id', name: 'First Label');
    const b = ModelInfo(provider: 'b', id: 'second-id', name: 'Second Label');
    const bridge = ModelInfo(provider: 'c', id: 'first-id', name: 'Second Label');
    final entries = modelPickerEntries(const [
      ProviderGroup('a', 'A', [a]),
      ProviderGroup('b', 'B', [b]),
      ProviderGroup('c', 'C', [bridge]),
    ]);

    expect(entries, hasLength(1));
    expect(entries.single.display, same(a));
    expect(entries.single.routes, unorderedEquals([a, b, bridge]));
  });

  test('a bridge preserves all routes when provider conflicts prevent coalescing', () {
    const first = ModelInfo(provider: 'p', id: 'first-id', name: 'First Label');
    const second = ModelInfo(provider: 'p', id: 'second-id', name: 'Second Label');
    const relay = ModelInfo(provider: 'q', id: 'relay-id', name: 'First Label');
    const bridge = ModelInfo(provider: 'r', id: 'relay-id', name: 'Second Label');
    final entries = modelPickerEntries(const [
      ProviderGroup('p', 'P', [first, second]),
      ProviderGroup('q', 'Q', [relay]),
      ProviderGroup('r', 'R', [bridge]),
    ]);

    expect(entries, hasLength(2));
    expect(entries.expand((entry) => entry.routes), unorderedEquals([first, second, relay, bridge]));
    for (final entry in entries) {
      expect(entry.routes.map((route) => route.provider).toSet(), hasLength(entry.routes.length));
    }
    expect(
      entries
          .singleWhere((entry) => entry.routes.contains(second))
          .pickRoute(const ModelSelection(provider: 'p', model: 'second-id')),
      same(second),
    );
  });

  test('same-provider models with equal labels and different ids remain selectable', () {
    const first = ModelInfo(provider: 'gateway', id: 'first-route', name: 'GPT-6.2');
    const second = ModelInfo(provider: 'gateway', id: 'second-route', name: 'GPT 6.2');
    const relay = ModelInfo(provider: 'relay', id: 'relay-route', name: 'gpt_6.2');
    final entries = modelPickerEntries(const [
      ProviderGroup('gateway', 'Gateway', [first, second]),
      ProviderGroup('relay', 'Relay', [relay]),
    ]);

    expect(entries, hasLength(2));
    final routes = entries.expand((entry) => entry.routes).toList();
    expect(routes, unorderedEquals([first, second, relay]));
    for (final entry in entries) {
      expect(entry.routes.where((route) => route.provider == 'gateway'), hasLength(1));
    }
    expect(
      entries
          .singleWhere((entry) => entry.routes.contains(second))
          .pickRoute(const ModelSelection(provider: 'gateway', model: 'second-route')),
      same(second),
    );
  });

  test('a duplicate exact route keeps the first authoritative object', () {
    const first = ModelInfo(provider: 'gateway', id: 'same-id', name: 'GPT 6.2', description: 'Original');
    const duplicate = ModelInfo(provider: 'gateway', id: 'same-id', name: 'GPT 6.2', description: 'Duplicate');
    final entries = modelPickerEntries(const [
      ProviderGroup('gateway', 'Gateway', [first, duplicate]),
    ]);

    expect(entries, hasLength(1));
    expect(entries.single.routes, [same(first)]);
  });

  test('an alias on a duplicate route cannot replace the first authoritative object', () {
    const relay = ModelInfo(provider: 'q', id: 'q', name: 'B');
    const first = ModelInfo(provider: 'p', id: 'p', name: 'A');
    const duplicate = ModelInfo(provider: 'p', id: 'p', name: 'B');
    final entries = modelPickerEntries(const [
      ProviderGroup('q', 'Q', [relay]),
      ProviderGroup('p', 'P', [first, duplicate]),
    ]);

    expect(entries.expand((entry) => entry.routes), unorderedEquals([relay, first]));
    expect(
      entries
          .singleWhere((entry) => entry.routes.contains(first))
          .pickRoute(const ModelSelection(provider: 'p', model: 'p')),
      same(first),
    );
    expect(entries.expand((entry) => entry.routes).contains(duplicate), isFalse);
  });

  test('model versions, variants and dated releases do not collapse', () {
    const models = [
      ModelInfo(provider: 'a', id: 'gpt-6.2', name: 'GPT 6.2'),
      ModelInfo(provider: 'b', id: 'gpt-6.10', name: 'GPT 6.10'),
      ModelInfo(provider: 'c', id: 'gpt-6.2-mini', name: 'GPT 6.2 Mini'),
      ModelInfo(provider: 'd', id: 'gpt-6.2-pro', name: 'GPT 6.2 Pro'),
      ModelInfo(provider: 'e', id: 'gpt-6.2-preview', name: 'GPT 6.2 Preview'),
      ModelInfo(provider: 'f', id: 'gpt-6.2-20261212', name: 'GPT 6.2 2026-12-12'),
    ];
    final entries = modelPickerEntries([
      for (final model in models) ProviderGroup(model.provider, model.provider, [model]),
    ]);

    expect(entries, hasLength(models.length));
    expect(entries.every((entry) => entry.routes.length == 1), isTrue);
    expect(entries.map((entry) => entry.display), unorderedEquals(models));
  });

  test('display-only short names are not model identities', () {
    const deepseek = ModelInfo(provider: 'a', id: 'deepseek-v4-pro', name: 'DeepSeek-V4-Pro');
    const other = ModelInfo(provider: 'b', id: 'v4-pro', name: 'V4-Pro');
    final entries = modelPickerEntries(const [
      ProviderGroup('b', 'B', [other]),
      ProviderGroup('a', 'A', [deepseek]),
    ]);

    expect(shortModelName(deepseek.name), shortModelName(other.name));
    expect(entries, hasLength(2));
    expect(entries.map((entry) => entry.display.provider), ['a', 'b'], reason: 'route key breaks equal display names');
  });

  test('case-insensitive natural order compares each numeric run by value', () {
    const models = [
      ModelInfo(provider: 'p', id: 'gpt-6.10', name: 'gpt-6.10'),
      ModelInfo(provider: 'p', id: 'alpha-10', name: 'alpha-10'),
      ModelInfo(provider: 'p', id: 'beta-1', name: 'beta-1'),
      ModelInfo(provider: 'p', id: 'gpt-6.2', name: 'GPT-6.2'),
      ModelInfo(provider: 'p', id: 'alpha-2', name: 'ALPHA-2'),
    ];
    final entries = modelPickerEntries(const [ProviderGroup('p', 'P', models)]);

    expect(entries.map((entry) => entry.display.id), ['alpha-2', 'alpha-10', 'beta-1', 'gpt-6.2', 'gpt-6.10']);
  });

  test('sorting entries leaves the original provider model list untouched', () {
    const ten = ModelInfo(provider: 'p', id: 'gpt-6.10', name: 'GPT 6.10');
    const two = ModelInfo(provider: 'p', id: 'gpt-6.2', name: 'GPT 6.2');
    final models = <ModelInfo>[ten, two];
    final groups = [ProviderGroup('p', 'P', models)];
    final entries = modelPickerEntries(groups);

    expect(entries.map((entry) => entry.display), [same(two), same(ten)]);
    expect(models, [same(ten), same(two)]);
    expect(groups.single.models, same(models));
  });

  test('route picking preserves the exact current route then its provider then the first route', () {
    const first = ModelInfo(provider: 'a', id: 'original-id', name: 'GPT 6.2');
    const second = ModelInfo(provider: 'b', id: 'relay/gpt-6.2', name: 'GPT 6.2');
    const entry = ModelPickerEntry([first, second]);

    expect(entry.pickRoute(const ModelSelection(provider: 'b', model: 'relay/gpt-6.2')), same(second));
    expect(entry.pickRoute(const ModelSelection(provider: 'b', model: 'another-model')), same(second));
    expect(entry.pickRoute(const ModelSelection(provider: 'a', model: 'relay/gpt-6.2')), same(first));
    expect(entry.pickRoute(const ModelSelection(provider: 'missing', model: 'relay/gpt-6.2')), same(first));
    expect(entry.pickRoute(null), same(first));
  });
}
