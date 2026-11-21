import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/hardware_component.dart';
import '../models/hardware_project.dart';
import '../models/stock_transaction.dart';
import 'seed_data.dart';

class LocalStorageService {
  static const String _keyComponents = 'elorack_components';
  static const String _keyProjects = 'elorack_projects';
  static const String _keyTransactions = 'elorack_transactions';
  static const String _keySettings = 'elorack_settings';
  static const String _keySeeded = 'elorack_seeded_v1';

  final SharedPreferences _prefs;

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
      await saveComponents(SeedData.components);
      await saveProjects(SeedData.projects);
      await saveTransactions(SeedData.transactions);
      await _prefs.setBool(_keySeeded, true);
    }
  }

  Future<void> resetToSeedData() async {
    await saveComponents(SeedData.components);
    await saveProjects(SeedData.projects);
    await saveTransactions(SeedData.transactions);
    await _prefs.setBool(_keySeeded, true);
  }

  // Components
  List<HardwareComponent> loadComponents() {
    final raw = _prefs.getString(_keyComponents);
    if (raw == null || raw.isEmpty) return [];
    try {
      final List decoded = jsonDecode(raw);
      return decoded
          .whereType<Map<String, dynamic>>()
          .map((m) => HardwareComponent.fromJson(m))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> saveComponents(List<HardwareComponent> components) async {
    final jsonList = components.map((c) => c.toJson()).toList();
    return _prefs.setString(_keyComponents, jsonEncode(jsonList));
  }

  // Projects
  List<HardwareProject> loadProjects() {
    final raw = _prefs.getString(_keyProjects);
    if (raw == null || raw.isEmpty) return [];
    try {
      final List decoded = jsonDecode(raw);
      return decoded
          .whereType<Map<String, dynamic>>()
          .map((m) => HardwareProject.fromJson(m))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> saveProjects(List<HardwareProject> projects) async {
    final jsonList = projects.map((p) => p.toJson()).toList();
    return _prefs.setString(_keyProjects, jsonEncode(jsonList));
  }

  // Transactions
  List<StockTransaction> loadTransactions() {
    final raw = _prefs.getString(_keyTransactions);
    if (raw == null || raw.isEmpty) return [];
    try {
      final List decoded = jsonDecode(raw);
      return decoded
          .whereType<Map<String, dynamic>>()
          .map((m) => StockTransaction.fromJson(m))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> saveTransactions(List<StockTransaction> transactions) async {
    final jsonList = transactions.map((t) => t.toJson()).toList();
    return _prefs.setString(_keyTransactions, jsonEncode(jsonList));
  }

  // Settings
  Map<String, dynamic> loadSettings() {
    final raw = _prefs.getString(_keySettings);
    if (raw == null || raw.isEmpty) {
      return {
        'lowStockAlerts': true,
        'autoSync': true,
        'barcodeVibrate': true,
        'userName': 'Alex Vardhan',
        'userEmail': 'alex@elorack.app',
        'currencySymbol': '₹',
      };
    }
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return {
        'lowStockAlerts': true,
        'autoSync': true,
        'barcodeVibrate': true,
        'userName': 'Alex Vardhan',
        'userEmail': 'alex@elorack.app',
        'currencySymbol': '₹',
      };
    }
  }

  Future<bool> saveSettings(Map<String, dynamic> settings) {
    return _prefs.setString(_keySettings, jsonEncode(settings));
  }
}

