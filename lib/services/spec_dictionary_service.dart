import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/spec_field.dart';

/// Singleton offline loader & alias normalizer for the Technical Specification
/// Dictionary (`assets/catalogue/spec_dictionary.json`).
///
/// Works 100% offline with zero network calls. Preserves unknown custom keys
/// losslessly alongside canonical definitions.
class SpecDictionaryService {
  SpecDictionaryService._();

  static final SpecDictionaryService instance = SpecDictionaryService._();

  List<SpecDefinition> _specs = const [];
  Map<String, SpecDefinition> _byNormKey = const {};
  bool _loaded = false;

  bool get isLoaded => _loaded;
  List<SpecDefinition> get all => _specs;

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    try {
      final raw =
          await rootBundle.loadString('assets/catalogue/spec_dictionary.json');
      loadFromJsonString(raw);
    } catch (_) {
      _loaded = true;
    }
  }

  void loadFromJsonString(String raw) {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final list = (decoded['specifications'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(SpecDefinition.fromJson)
        .toList();
    final lookup = <String, SpecDefinition>{};
    for (final def in list) {
      lookup[_norm(def.id)] = def;
      lookup[_norm(def.label)] = def;
      for (final a in def.aliases) {
        lookup.putIfAbsent(_norm(a), () => def);
      }
    }
    _specs = list;
    _byNormKey = lookup;
    _loaded = true;
  }

  /// Resolves a canonical definition by key, label, or known alias
  /// (e.g. "GPIO" -> "GPIO Pins"). Returns null for custom user keys.
  SpecDefinition? lookup(String keyOrAlias) {
    return _byNormKey[_norm(keyOrAlias)];
  }

  /// Canonicalises known aliases cleanly while keeping unknown custom keys untouched.
  String canonicalLabel(String rawKey) {
    final def = lookup(rawKey);
    return def != null ? def.label : rawKey.trim();
  }

  /// Returns specifications prioritised for [categoryName] matching [query].
  List<SpecDefinition> search(
    String query, {
    String? categoryName,
  }) {
    final q = query.trim().toLowerCase();
    final matches = _specs.where((s) {
      if (q.isEmpty) return true;
      return s.label.toLowerCase().contains(q) ||
          s.group.toLowerCase().contains(q) ||
          s.aliases.any((a) => a.toLowerCase().contains(q));
    }).toList();

    matches.sort((a, b) {
      if (categoryName != null) {
        final aRec = a.recommendedFor(categoryName) ? 0 : 1;
        final bRec = b.recommendedFor(categoryName) ? 0 : 1;
        if (aRec != bRec) return aRec.compareTo(bRec);
      }
      if (q.isNotEmpty) {
        final aPre = a.label.toLowerCase().startsWith(q) ? 0 : 1;
        final bPre = b.label.toLowerCase().startsWith(q) ? 0 : 1;
        if (aPre != bPre) return aPre.compareTo(bPre);
      }
      return a.label.compareTo(b.label);
    });
    return matches;
  }

  static String _norm(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');
}
