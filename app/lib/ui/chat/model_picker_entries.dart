// SPDX-FileCopyrightText: 2026 CikeSeven
// SPDX-License-Identifier: MIT
// See THIRD_PARTY_NOTICES.md.

import 'package:dsh_client/dsh_client.dart';

import '../../state/workspace_state.dart' show naturalCompare;

/// A display-only model group; each provider keeps its authoritative route.
class ModelPickerEntry {
  const ModelPickerEntry(this.routes);

  final List<ModelInfo> routes;
  ModelInfo get display => routes.first;

  ModelInfo pickRoute(ModelSelection? current) =>
      routes.where((m) => m.provider == current?.provider && m.id == current?.model).firstOrNull ??
      routes.where((m) => m.provider == current?.provider).firstOrNull ??
      display;
}

String _fullName(ModelInfo model) =>
    (model.name.trim().isEmpty ? model.id : model.name).trim().toLowerCase().replaceAll(RegExp(r'[-_\s]+'), ' ');

class _EntryBuilder {
  final routes = <ModelInfo>[];
  final ids = <String>{};
  final names = <String>{};

  bool matches(ModelInfo model) => ids.contains(model.id) || names.contains(_fullName(model));

  // Equal labels are not enough to discard two distinct routes on one provider.
  bool accepts(ModelInfo model) => routes.every((m) => m.provider != model.provider || m.id == model.id);

  void add(ModelInfo model) {
    if (routes.any((m) => m.provider == model.provider && m.id == model.id)) return;
    routes.add(model);
    ids.add(model.id);
    names.add(_fullName(model));
  }
}

List<ModelPickerEntry> modelPickerEntries(Iterable<ProviderGroup> providers) {
  final builders = <_EntryBuilder>[];
  final seen = <(String, String)>{};
  for (final provider in providers) {
    for (final model in provider.models) {
      // Match findModel's first authoritative object even when a duplicate changes its label.
      if (!seen.add((model.provider, model.id))) continue;
      final matches = builders.where((entry) => entry.matches(model) && entry.accepts(model)).toList();
      final entry = matches.firstOrNull ?? (_EntryBuilder()..add(model));
      if (matches.isEmpty) {
        builders.add(entry);
      } else {
        entry.add(model);
        for (final other in matches.skip(1)) {
          if (!other.routes.every(entry.accepts)) continue;
          for (final route in other.routes) {
            entry.add(route);
          }
          builders.remove(other);
        }
      }
    }
  }
  final entries = [for (final builder in builders) ModelPickerEntry(List.unmodifiable(builder.routes))];
  entries.sort((a, b) {
    final order = naturalCompare(shortModelName(a.display.name), shortModelName(b.display.name));
    if (order != 0) return order;
    return naturalCompare('${a.display.provider}\u0000${a.display.id}', '${b.display.provider}\u0000${b.display.id}');
  });
  return entries;
}

/// Preserve other vendor paths so `a/shared` and `b/shared` remain distinguishable.
String shortModelName(String raw) {
  final slash = raw.indexOf('/');
  final vendor = slash > 0 ? raw.substring(0, slash).toLowerCase() : null;
  final name = vendor != null && raw.substring(slash + 1).toLowerCase().startsWith(vendor)
      ? raw.substring(slash + 1)
      : raw;
  final stripped = name.replaceFirst(RegExp(r'^deepseek[-_ ]?', caseSensitive: false), '');
  final words = stripped
      .split(RegExp(r'[-_ ]+'))
      .where((w) => w.isNotEmpty)
      .map((w) => w.length == 1 ? w.toUpperCase() : w[0].toUpperCase() + w.substring(1))
      .join(' ');
  return words.isEmpty ? raw : words;
}
