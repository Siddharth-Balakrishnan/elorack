import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import '../models/catalogue_entry.dart';
import '../services/local_storage_service.dart';

/// Offline searchable Hardware Component Catalogue provider.
///
/// Separate from visual asset illustrations (`HardwareAssetRegistry`) so any
/// electronic part is searchable even without a dedicated studio render.
/// User-created custom entries are stored in a separate local extension key
/// without modifying the bundled read-only catalogue.
class CatalogueProvider with ChangeNotifier {
  final LocalStorageService _storage;
  final _uuid = const Uuid();

  List<CatalogueEntry> _bundled = const [];
  List<CatalogueEntry> _custom = [];
  bool _loaded = false;

  CatalogueProvider(this._storage) {
    _custom = _storage.loadCustomCatalogue();
  }

  bool get isLoaded => _loaded;
  int get bundledCount => _bundled.length;
  int get customCount => _custom.length;
  int get totalCount => _bundled.length + _custom.length;

  List<CatalogueEntry> get allEntries => [..._custom, ..._bundled];

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    try {
      final raw = await rootBundle
          .loadString('assets/catalogue/component_catalogue.json');
      loadBundledFromJson(raw);
    } catch (_) {
      _loaded = true;
      notifyListeners();
    }
  }

  void loadBundledFromJson(String raw) {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final list = (decoded['entries'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(CatalogueEntry.fromJson)
        .toList();
    _bundled = list;
    _loaded = true;
    notifyListeners();
  }

  CatalogueEntry? findById(String id) {
    for (final e in _custom) {
      if (e.id == id) return e;
    }
    for (final e in _bundled) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// Searches bundled + custom entries with exact, prefix, alias, tag, and
  /// fuzzy misspelling scoring (e.g. "Ardiuno R3" -> Arduino Uno/Nano/Mega R3).
  List<CatalogueEntry> search(
    String query, {
    String? categoryFilter,
    int limit = 40,
  }) {
    final pool = allEntries.where((e) {
      if (categoryFilter == null || categoryFilter.isEmpty) return true;
      return e.category.toLowerCase() == categoryFilter.toLowerCase();
    });

    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      // Prioritize curated/custom maker parts when browsing without a query
      final list = pool.toList();
      list.sort((a, b) {
        final aScore = a.isCustom
            ? 0
            : a.sourceIds.contains('elorack_curated')
                ? 1
                : a.hardwareAssetId != null
                    ? 2
                    : 3;
        final bScore = b.isCustom
            ? 0
            : b.sourceIds.contains('elorack_curated')
                ? 1
                : b.hardwareAssetId != null
                    ? 2
                    : 3;
        if (aScore != bScore) return aScore.compareTo(bScore);
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      return list.take(limit).toList();
    }

    final qNorm = _norm(q);
    final qTokens = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    final scored = <(CatalogueEntry, int)>[];

    for (final entry in pool) {
      final score = _scoreEntry(entry, q, qNorm, qTokens);
      if (score > 0) {
        scored.add((entry, score));
      }
    }

    scored.sort((a, b) {
      if (a.$2 != b.$2) return b.$2.compareTo(a.$2);
      return a.$1.name.length.compareTo(b.$1.name.length);
    });
    return scored.take(limit).map((e) => e.$1).toList();
  }

  int _scoreEntry(
    CatalogueEntry e,
    String q,
    String qNorm,
    List<String> qTokens,
  ) {
    final name = e.name.toLowerCase();
    final nameNorm = _norm(name);
    final mpnNorm = e.manufacturerPartNumber != null
        ? _norm(e.manufacturerPartNumber!)
        : '';
    final mfg = (e.manufacturer ?? '').toLowerCase();
    final aliasesNorm = e.aliases.map(_norm).toList();
    final tags = e.suggestedTags.map((t) => t.toLowerCase()).toList();
    final cat = e.category.toLowerCase();
    final desc = (e.description ?? '').toLowerCase();

    // Exact matches
    if (nameNorm == qNorm || (mpnNorm.isNotEmpty && mpnNorm == qNorm)) {
      return 1000;
    }
    if (aliasesNorm.contains(qNorm)) return 920;

    // Prefix & substring matches
    if (nameNorm.startsWith(qNorm)) return 820;
    if (name.contains(q)) return 720;
    if (mpnNorm.isNotEmpty && mpnNorm.contains(qNorm)) return 700;
    if (aliasesNorm.any((a) => a.contains(qNorm))) return 660;

    // Multi-token match with typo tolerance (handles "Ardiuno R3" -> "Arduino Uno R3")
    final hayTokens = <String>[
      ...name.split(RegExp(r'[\s\-_/]+')),
      ...mfg.split(RegExp(r'[\s\-_/]+')),
      ...e.aliases.expand((a) => a.toLowerCase().split(RegExp(r'[\s\-_/]+'))),
      ...tags,
      cat,
    ].where((t) => t.isNotEmpty).toList();

    var tokenHits = 0;
    var fuzzyBonus = 0;
    for (final qt in qTokens) {
      if (hayTokens.any((ht) => ht == qt)) {
        tokenHits++;
        fuzzyBonus += 80;
      } else if (hayTokens.any((ht) => ht.contains(qt) || qt.contains(ht) && ht.length >= 3)) {
        tokenHits++;
        fuzzyBonus += 50;
      } else if (qt.length >= 4) {
        final bestDist = hayTokens
            .where((ht) => (ht.length - qt.length).abs() <= 2)
            .fold<int>(99, (best, ht) => math.min(best, _levenshtein(qt, ht)));
        if (bestDist <= 2) {
          tokenHits++;
          fuzzyBonus += (bestDist == 1 ? 60 : 38);
        }
      }
    }

    if (tokenHits == qTokens.length && tokenHits > 0) {
      return 400 + fuzzyBonus + (e.hardwareAssetId != null ? 15 : 0);
    }
    if (desc.contains(q) && q.length >= 4) return 220;
    if (qTokens.length == 1 && fuzzyBonus >= 38) return 200 + fuzzyBonus;
    return 0;
  }

  /// Adds a user-defined component identity into the separate local extension.
  Future<CatalogueEntry> addCustomEntry({
    required String name,
    required String category,
    String? manufacturer,
    String? description,
    List<String> tags = const [],
  }) async {
    final clean = name.trim();
    final existing = _custom.where(
      (e) => _norm(e.name) == _norm(clean),
    );
    if (existing.isNotEmpty) return existing.first;

    final entry = CatalogueEntry(
      id: 'custom_${_uuid.v4()}',
      name: clean,
      manufacturer: manufacturer?.trim().isNotEmpty == true
          ? manufacturer!.trim()
          : null,
      category: category,
      description: description?.trim().isNotEmpty == true
          ? description!.trim()
          : null,
      suggestedTags: tags,
      sourceIds: const ['user_custom'],
      verificationStatus: 'custom',
      isCustom: true,
    );
    _custom.insert(0, entry);
    await _storage.saveCustomCatalogue(_custom);
    notifyListeners();
    return entry;
  }

  List<CatalogueEntry> get customEntries => List.unmodifiable(_custom);

  Future<void> replaceCustomFromImport(List<CatalogueEntry> entries) async {
    _custom = List<CatalogueEntry>.from(entries);
    await _storage.saveCustomCatalogue(_custom);
    notifyListeners();
  }

  static String _norm(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');

  static int _levenshtein(String a, String b) {
    final m = a.length;
    final n = b.length;
    if (m == 0) return n;
    if (n == 0) return m;
    var prev = List<int>.generate(n + 1, (j) => j);
    var curr = List<int>.filled(n + 1, 0);
    for (var i = 1; i <= m; i++) {
      curr[0] = i;
      for (var j = 1; j <= n; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        curr[j] = math.min(
          math.min(curr[j - 1] + 1, prev[j] + 1),
          prev[j - 1] + cost,
        );
      }
      final tmp = prev;
      prev = curr;
      curr = tmp;
    }
    return prev[n];
  }
}
