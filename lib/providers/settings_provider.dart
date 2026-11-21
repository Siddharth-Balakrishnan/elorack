import 'package:flutter/foundation.dart';
import '../services/local_storage_service.dart';
import 'inventory_provider.dart';
import 'project_provider.dart';

class SettingsProvider with ChangeNotifier {
  final LocalStorageService _storage;

  bool _lowStockAlerts = true;
  bool _autoSync = true;
  bool _barcodeVibrate = true;
  String _userName = 'Alex Vardhan';
  String _userEmail = 'alex@elorack.app';
  String _currencySymbol = '₹';

  SettingsProvider(this._storage) {
    _loadSettings();
  }

  void _loadSettings() {
    final data = _storage.loadSettings();
    _lowStockAlerts = data['lowStockAlerts'] as bool? ?? true;
    _autoSync = data['autoSync'] as bool? ?? true;
    _barcodeVibrate = data['barcodeVibrate'] as bool? ?? true;
    _userName = data['userName'] as String? ?? 'Alex Vardhan';
    _userEmail = data['userEmail'] as String? ?? 'alex@elorack.app';
    _currencySymbol = data['currencySymbol'] as String? ?? '₹';
    notifyListeners();
  }

  bool get lowStockAlerts => _lowStockAlerts;
  bool get autoSync => _autoSync;
  bool get barcodeVibrate => _barcodeVibrate;
  String get userName => _userName;
  String get userEmail => _userEmail;
  String get currencySymbol => _currencySymbol;

  String get userInitials {
    final parts = _userName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts[0].isEmpty) return 'AV';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  Future<void> setLowStockAlerts(bool val) async {
    _lowStockAlerts = val;
    await _persist();
    notifyListeners();
  }

  Future<void> setAutoSync(bool val) async {
    _autoSync = val;
    await _persist();
    notifyListeners();
  }

  Future<void> setBarcodeVibrate(bool val) async {
    _barcodeVibrate = val;
    await _persist();
    notifyListeners();
  }

  Future<void> updateProfile(String name, String email) async {
    _userName = name.trim();
    _userEmail = email.trim();
    await _persist();
    notifyListeners();
  }

  Future<void> setCurrencySymbol(String symbol) async {
    _currencySymbol = symbol;
    await _persist();
    notifyListeners();
  }

  Future<void> _persist() async {
    await _storage.saveSettings({
      'lowStockAlerts': _lowStockAlerts,
      'autoSync': _autoSync,
      'barcodeVibrate': _barcodeVibrate,
      'userName': _userName,
      'userEmail': _userEmail,
      'currencySymbol': _currencySymbol,
    });
  }

  Future<void> resetDemoData(
    InventoryProvider inventory,
    ProjectProvider project,
  ) async {
    await _storage.resetToSeedData();
    inventory.loadData();
    project.loadData();
    notifyListeners();
  }
}

