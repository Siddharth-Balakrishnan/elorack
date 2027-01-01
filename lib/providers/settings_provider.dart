import 'package:flutter/foundation.dart';
import '../services/local_storage_service.dart';
import 'inventory_provider.dart';
import 'project_provider.dart';
import 'workbench_provider.dart';

class SettingsProvider with ChangeNotifier {
  final LocalStorageService _storage;

  bool _lowStockAlerts = true;
  bool _projectUpdates = true;
  bool _autoSync = true;
  bool _barcodeVibrate = true;
  bool _showConnections = true;
  bool _showProjects = true;
  bool _showIllustrationCredits = true;
  bool _showMinimap = true;
  int _avatarVariant = 0;
  String _userName = 'Alex Vardhan';
  String _userRole = 'Lab · Maker · Developer';
  String _labName = 'EloRack Workbench';
  String _userEmail = 'alex@elorack.app';
  String _currencySymbol = '₹';
  String _currencyCode = 'INR';

  SettingsProvider(this._storage) {
    _loadSettings();
  }

  void _loadSettings() {
    final data = _storage.loadSettings();
    _lowStockAlerts = data['lowStockAlerts'] as bool? ?? true;
    _projectUpdates = data['projectUpdates'] as bool? ?? true;
    _autoSync = data['autoSync'] as bool? ?? true;
    _barcodeVibrate = data['barcodeVibrate'] as bool? ?? true;
    _showConnections = data['showConnections'] as bool? ?? true;
    _showProjects = data['showProjects'] as bool? ?? true;
    _showIllustrationCredits = data['showIllustrationCredits'] as bool? ?? true;
    _showMinimap = data['showMinimap'] as bool? ?? true;
    _avatarVariant = (data['avatarVariant'] as num?)?.toInt() ?? 0;
    _userName = data['userName'] as String? ?? 'Alex Vardhan';
    _userRole = data['userRole'] as String? ?? 'Lab · Maker · Developer';
    _labName = data['labName'] as String? ?? 'EloRack Workbench';
    _userEmail = data['userEmail'] as String? ?? 'alex@elorack.app';
    _currencySymbol = data['currencySymbol'] as String? ?? '₹';
    _currencyCode = data['currencyCode'] as String? ?? 'INR';
    notifyListeners();
  }

  bool get lowStockAlerts => _lowStockAlerts;
  bool get projectUpdates => _projectUpdates;
  bool get autoSync => _autoSync;
  bool get barcodeVibrate => _barcodeVibrate;
  bool get showConnections => _showConnections;
  bool get showProjects => _showProjects;
  bool get showIllustrationCredits => _showIllustrationCredits;
  bool get showMinimap => _showMinimap;
  int get avatarVariant => _avatarVariant;
  String get userName => _userName;
  String get userRole => _userRole;
  String get labName => _labName;
  String get userEmail => _userEmail;
  String get currencySymbol => _currencySymbol;
  String get currencyCode => _currencyCode;

  String? get storageWarning => _storage.lastLoadWarning;

  int get measuredStorageBytes => _storage.measurePersistedBytes();

  String get formattedStorageSize {
    final bytes = measuredStorageBytes;
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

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

  Future<void> setProjectUpdates(bool val) async {
    _projectUpdates = val;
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

  Future<void> setShowConnections(bool val) async {
    _showConnections = val;
    await _persist();
    notifyListeners();
  }

  Future<void> setShowProjects(bool val) async {
    _showProjects = val;
    await _persist();
    notifyListeners();
  }

  Future<void> setShowIllustrationCredits(bool val) async {
    _showIllustrationCredits = val;
    await _persist();
    notifyListeners();
  }

  Future<void> setShowMinimap(bool val) async {
    _showMinimap = val;
    await _persist();
    notifyListeners();
  }

  Future<void> setAvatarVariant(int val) async {
    _avatarVariant = val.clamp(0, 5);
    await _persist();
    notifyListeners();
  }

  Future<void> updateProfile(
    String name,
    String email, {
    String? role,
    String? labName,
    int? avatarVariant,
  }) async {
    _userName = name.trim();
    _userEmail = email.trim();
    if (role != null) _userRole = role.trim();
    if (labName != null) _labName = labName.trim();
    if (avatarVariant != null) _avatarVariant = avatarVariant.clamp(0, 5);
    await _persist();
    notifyListeners();
  }

  Map<String, dynamic> toBackupJson() => {
        'lowStockAlerts': _lowStockAlerts,
        'projectUpdates': _projectUpdates,
        'autoSync': _autoSync,
        'barcodeVibrate': _barcodeVibrate,
        'showConnections': _showConnections,
        'showProjects': _showProjects,
        'showIllustrationCredits': _showIllustrationCredits,
        'showMinimap': _showMinimap,
        'avatarVariant': _avatarVariant,
        'userName': _userName,
        'userRole': _userRole,
        'labName': _labName,
        'userEmail': _userEmail,
        'currencySymbol': _currencySymbol,
        'currencyCode': _currencyCode,
      };

  Future<void> replaceFromImport(Map<String, dynamic> data) async {
    _lowStockAlerts = data['lowStockAlerts'] as bool? ?? _lowStockAlerts;
    _projectUpdates = data['projectUpdates'] as bool? ?? _projectUpdates;
    _autoSync = data['autoSync'] as bool? ?? _autoSync;
    _barcodeVibrate = data['barcodeVibrate'] as bool? ?? _barcodeVibrate;
    _showConnections = data['showConnections'] as bool? ?? _showConnections;
    _showProjects = data['showProjects'] as bool? ?? _showProjects;
    _showIllustrationCredits =
        data['showIllustrationCredits'] as bool? ?? _showIllustrationCredits;
    _showMinimap = data['showMinimap'] as bool? ?? _showMinimap;
    _avatarVariant = (data['avatarVariant'] as num?)?.toInt() ?? _avatarVariant;
    _userName = data['userName'] as String? ?? _userName;
    _userRole = data['userRole'] as String? ?? _userRole;
    _labName = data['labName'] as String? ?? _labName;
    _userEmail = data['userEmail'] as String? ?? _userEmail;
    _currencySymbol = data['currencySymbol'] as String? ?? _currencySymbol;
    _currencyCode = data['currencyCode'] as String? ?? _currencyCode;
    await _persist();
    notifyListeners();
  }

  Future<void> setCurrency({
    required String code,
    required String symbol,
  }) async {
    _currencyCode = code;
    _currencySymbol = symbol;
    await _persist();
    notifyListeners();
  }

  Future<void> _persist() async {
    await _storage.saveSettings(toBackupJson());
  }

  Future<void> resetDemoData(
    InventoryProvider inventory,
    ProjectProvider project, [
    WorkbenchProvider? workbench,
  ]) async {
    await _storage.resetToSeedData();
    inventory.loadData();
    project.loadData();
    workbench?.loadData();
    notifyListeners();
  }
}
