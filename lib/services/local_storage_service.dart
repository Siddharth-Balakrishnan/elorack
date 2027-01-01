import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/catalogue_entry.dart';
import '../models/hardware_component.dart';
import '../models/hardware_project.dart';
import '../models/purchase_order.dart';
import '../models/stock_transaction.dart';
import '../models/workbench_layout.dart';
import 'seed_data.dart';

class LocalStorageService {
  static const String _keyComponents = 'elorack_components';
  static const String _keyProjects = 'elorack_projects';
  static const String _keyTransactions = 'elorack_transactions';
  static const String _keySettings = 'elorack_settings';
  static const String _keyRacks = 'elorack_racks_v1';
  static const String _keyProjectNodes = 'elorack_project_nodes_v1';
  static const String _keyAnnotations = 'elorack_annotations_v1';
  static const String _keyScanHistory = 'elorack_scan_history_v1';
  static const String _keyOrders = 'elorack_orders_v1';
  static const String _keyCustomCatalogue = 'elorack_custom_catalogue_v1';
  static const String _keySeeded = 'elorack_seeded_v1';

  final SharedPreferences _prefs;

  /// Records any non-fatal JSON recovery warning without overwriting raw data.
  String? lastLoadWarning;

  LocalStorageService(this._prefs);

  static Future<LocalStorageService> init() async {
    final prefs = await SharedPreferences.getInstance();
    final service = LocalStorageService(prefs);
    await service._ensureSeeded();
    return service;
  }

  Future<void> _ensureSeeded() async {
    final isSeeded = _prefs.getBool(_keySeeded) ?? false;
    if (!isSeeded) {
      await resetToSeedData();
    } else {
      // Backwards-compatible migration: populate new workbench keys if absent
      if (!_prefs.containsKey(_keyRacks)) {
        await saveRacks(SeedData.defaultRacks);
      }
      if (!_prefs.containsKey(_keyProjectNodes)) {
        await saveProjectNodes(SeedData.defaultProjectNodes);
      }
      if (!_prefs.containsKey(_keyAnnotations)) {
        await saveAnnotations(SeedData.defaultAnnotations);
      }
      if (!_prefs.containsKey(_keyScanHistory)) {
        await saveScanHistory(SeedData.defaultScanHistory);
      }
      if (!_prefs.containsKey(_keyOrders)) {
        await saveOrders(const []);
      }
      if (!_prefs.containsKey(_keyCustomCatalogue)) {
        await saveCustomCatalogue(const []);
      }
      // Scoped R03 migration: remove ONLY the legacy R01 hardcoded demo
      // sticky note ID ('note-w5500-order'); all user notes stay untouched.
      const migKey = 'elorack_mig_r03_legacy_order_note';
      if (!(_prefs.getBool(migKey) ?? false)) {
        final notes = loadAnnotations();
        final filtered = notes.where((a) => a.id != 'note-w5500-order').toList();
        if (filtered.length != notes.length) {
          await saveAnnotations(filtered);
        }
        await _prefs.setBool(migKey, true);
      }
    }
  }

  Future<void> resetToSeedData() async {
    await saveComponents(SeedData.components);
    await saveProjects(SeedData.projects);
    await saveTransactions(SeedData.transactions);
    await saveRacks(SeedData.defaultRacks);
    await saveProjectNodes(SeedData.defaultProjectNodes);
    await saveAnnotations(SeedData.defaultAnnotations);
    await saveScanHistory(SeedData.defaultScanHistory);
    await _prefs.setBool(_keySeeded, true);
    lastLoadWarning = null;
  }

  /// Actual measured UTF-8 byte footprint of EloRack's persisted JSON records.
  int measurePersistedBytes() {
    var total = 0;
    for (final key in [
      _keyComponents,
      _keyProjects,
      _keyTransactions,
      _keySettings,
      _keyRacks,
      _keyProjectNodes,
      _keyAnnotations,
      _keyScanHistory,
      _keyOrders,
      _keyCustomCatalogue,
    ]) {
      final raw = _prefs.getString(key);
      if (raw != null) {
        total += utf8.encode(raw).length;
      }
    }
    return total;
  }

  List<T> _safeLoadList<T>(
    String key,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        _backupCorruptRaw(key, raw);
        return [];
      }
      final result = <T>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          try {
            result.add(fromJson(item));
          } catch (_) {
            lastLoadWarning = 'Skipped a malformed entry while loading $key.';
          }
        }
      }
      return result;
    } catch (_) {
      _backupCorruptRaw(key, raw);
      return [];
    }
  }

  void _backupCorruptRaw(String key, String raw) {
    lastLoadWarning =
        'Recovered from unreadable JSON in $key. Original data backed up to ${key}_corrupt_backup.';
    // Best-effort backup without clobbering any newer good write
    _prefs.setString('${key}_corrupt_backup', raw);
  }

  // Components
  List<HardwareComponent> loadComponents() =>
      _safeLoadList(_keyComponents, HardwareComponent.fromJson);

  Future<bool> saveComponents(List<HardwareComponent> components) async {
    final jsonList = components.map((c) => c.toJson()).toList();
    return _prefs.setString(_keyComponents, jsonEncode(jsonList));
  }

  // Projects
  List<HardwareProject> loadProjects() =>
      _safeLoadList(_keyProjects, HardwareProject.fromJson);

  Future<bool> saveProjects(List<HardwareProject> projects) async {
    final jsonList = projects.map((p) => p.toJson()).toList();
    return _prefs.setString(_keyProjects, jsonEncode(jsonList));
  }

  // Transactions
  List<StockTransaction> loadTransactions() =>
      _safeLoadList(_keyTransactions, StockTransaction.fromJson);

  Future<bool> saveTransactions(List<StockTransaction> transactions) async {
    final jsonList = transactions.map((t) => t.toJson()).toList();
    return _prefs.setString(_keyTransactions, jsonEncode(jsonList));
  }

  // Workbench Layouts & Annotations
  List<RackLayout> loadRacks() => _safeLoadList(_keyRacks, RackLayout.fromJson);

  Future<bool> saveRacks(List<RackLayout> racks) async {
    return _prefs.setString(
      _keyRacks,
      jsonEncode(racks.map((r) => r.toJson()).toList()),
    );
  }

  List<ProjectNodeLayout> loadProjectNodes() =>
      _safeLoadList(_keyProjectNodes, ProjectNodeLayout.fromJson);

  Future<bool> saveProjectNodes(List<ProjectNodeLayout> nodes) async {
    return _prefs.setString(
      _keyProjectNodes,
      jsonEncode(nodes.map((n) => n.toJson()).toList()),
    );
  }

  List<WorkbenchAnnotation> loadAnnotations() =>
      _safeLoadList(_keyAnnotations, WorkbenchAnnotation.fromJson);

  Future<bool> saveAnnotations(List<WorkbenchAnnotation> annotations) async {
    return _prefs.setString(
      _keyAnnotations,
      jsonEncode(annotations.map((a) => a.toJson()).toList()),
    );
  }

  List<ScanHistoryEntry> loadScanHistory() =>
      _safeLoadList(_keyScanHistory, ScanHistoryEntry.fromJson);

  Future<bool> saveScanHistory(List<ScanHistoryEntry> history) async {
    return _prefs.setString(
      _keyScanHistory,
      jsonEncode(history.map((h) => h.toJson()).toList()),
    );
  }

  // Procurement Orders
  List<PurchaseOrder> loadOrders() =>
      _safeLoadList(_keyOrders, PurchaseOrder.fromJson);

  Future<bool> saveOrders(List<PurchaseOrder> orders) async {
    return _prefs.setString(
      _keyOrders,
      jsonEncode(orders.map((o) => o.toJson()).toList()),
    );
  }

  // Custom Catalogue Extensions (user-created identities separate from bundled read-only catalogue)
  List<CatalogueEntry> loadCustomCatalogue() =>
      _safeLoadList(_keyCustomCatalogue, CatalogueEntry.fromJson);

  Future<bool> saveCustomCatalogue(List<CatalogueEntry> entries) async {
    return _prefs.setString(
      _keyCustomCatalogue,
      jsonEncode(entries.map((e) => e.toJson()).toList()),
    );
  }

  // Settings
  Map<String, dynamic> loadSettings() {
    final raw = _prefs.getString(_keySettings);
    const defaults = {
      'lowStockAlerts': true,
      'projectUpdates': true,
      'autoSync': true,
      'barcodeVibrate': true,
      'userName': 'Alex Vardhan',
      'userRole': 'Lab · Maker · Developer',
      'labName': 'EloRack Workbench',
      'userEmail': 'alex@elorack.app',
      'currencySymbol': '₹',
      'currencyCode': 'INR',
      'showConnections': true,
      'showIllustrationCredits': true,
      'showMinimap': true,
      'avatarVariant': 0,
    };
    if (raw == null || raw.isEmpty) {
      return Map<String, dynamic>.from(defaults);
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return {...defaults, ...decoded};
      }
      _backupCorruptRaw(_keySettings, raw);
      return Map<String, dynamic>.from(defaults);
    } catch (_) {
      _backupCorruptRaw(_keySettings, raw);
      return Map<String, dynamic>.from(defaults);
    }
  }

  Future<bool> saveSettings(Map<String, dynamic> settings) {
    return _prefs.setString(_keySettings, jsonEncode(settings));
  }
}
