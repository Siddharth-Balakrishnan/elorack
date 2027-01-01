import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/hardware_component.dart';
import '../models/stock_transaction.dart';
import '../services/local_storage_service.dart';

class InventoryProvider with ChangeNotifier {
  final LocalStorageService _storage;
  final _uuid = const Uuid();

  List<HardwareComponent> _components = [];
  List<StockTransaction> _transactions = [];

  String _searchQuery = '';
  ComponentCategory? _selectedCategory;
  bool _inStockOnly = false;

  InventoryProvider(this._storage) {
    loadData();
  }

  void loadData() {
    _components = _storage.loadComponents();
    _transactions = _storage.loadTransactions();
    notifyListeners();
  }

  List<HardwareComponent> get components => List.unmodifiable(_components);
  List<StockTransaction> get transactions => List.unmodifiable(_transactions);

  String get searchQuery => _searchQuery;
  ComponentCategory? get selectedCategory => _selectedCategory;
  bool get inStockOnly => _inStockOnly;

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setSelectedCategory(ComponentCategory? category) {
    _selectedCategory = category;
    notifyListeners();
  }

  void toggleInStockOnly() {
    _inStockOnly = !_inStockOnly;
    notifyListeners();
  }

  void clearFilters() {
    _searchQuery = '';
    _selectedCategory = null;
    _inStockOnly = false;
    notifyListeners();
  }

  List<HardwareComponent> get filteredComponents {
    return _components.where((c) {
      if (_selectedCategory != null && c.category != _selectedCategory) {
        return false;
      }

      if (_inStockOnly && c.isOutOfStock) {
        return false;
      }

      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.toLowerCase().trim();
        final matchName = c.name.toLowerCase().contains(q);
        final matchSku = c.sku.toLowerCase().contains(q);
        final matchSubtitle = c.subtitle.toLowerCase().contains(q);
        final matchLocation = c.physicalLocation.toLowerCase().contains(q);
        final matchRack = c.effectiveRackId.toLowerCase().contains(q);
        final matchCategory = c.category.label.toLowerCase().contains(q);
        final matchTags = c.tags.any((t) => t.toLowerCase().contains(q));
        if (!matchName &&
            !matchSku &&
            !matchSubtitle &&
            !matchLocation &&
            !matchRack &&
            !matchCategory &&
            !matchTags) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  int get totalAssetsCount =>
      _components.fold(0, (sum, c) => sum + c.totalQuantity);

  int get totalActiveInProjectsCount =>
      _components.fold(0, (sum, c) => sum + c.inUseQuantity);

  int get distinctRackCount =>
      _components.map((c) => c.effectiveRackId).toSet().length;

  List<HardwareComponent> get lowStockComponents =>
      _components.where((c) => c.isLowStock || c.isOutOfStock).toList();

  List<HardwareComponent> get outOfStockComponents =>
      _components.where((c) => c.isOutOfStock).toList();

  HardwareComponent? getComponentById(String id) {
    try {
      return _components.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  HardwareComponent? getComponentBySku(String sku) {
    final norm = sku.toLowerCase().trim();
    if (norm.isEmpty) return null;
    try {
      return _components.firstWhere(
        (c) => c.sku.toLowerCase().trim() == norm,
      );
    } catch (_) {
      return null;
    }
  }

  List<StockTransaction> getTransactionsForComponent(String componentId) {
    final list = _transactions.where((t) => t.componentId == componentId).toList();
    list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return list;
  }

  Future<void> addComponent(HardwareComponent component) async {
    if (component.totalQuantity < 0) {
      throw Exception('Total quantity cannot be negative.');
    }
    _components.add(component);
    final tx = StockTransaction(
      id: _uuid.v4(),
      componentId: component.id,
      type: TransactionType.intake,
      quantityDelta: component.totalQuantity,
      note: 'Initial catalog intake into ${component.physicalLocation}',
      timestamp: DateTime.now(),
    );
    _transactions.insert(0, tx);

    await _storage.saveComponents(_components);
    await _storage.saveTransactions(_transactions);
    notifyListeners();
  }

  Future<void> updateComponent(HardwareComponent updated) async {
    final index = _components.indexWhere((c) => c.id == updated.id);
    if (index != -1) {
      if (updated.totalQuantity < 0) {
        throw Exception('Total quantity cannot be negative.');
      }
      if (updated.totalQuantity < _components[index].inUseQuantity) {
        throw Exception(
          'Total quantity cannot be less than units currently in use (${_components[index].inUseQuantity}).',
        );
      }
      final prev = _components[index];
      _components[index] = updated.copyWith(updatedAt: DateTime.now());
      final delta = updated.totalQuantity - prev.totalQuantity;
      if (delta != 0) {
        _transactions.insert(
          0,
          StockTransaction(
            id: _uuid.v4(),
            componentId: updated.id,
            type: TransactionType.audit,
            quantityDelta: delta,
            note: 'Updated total stock from ${prev.totalQuantity} to ${updated.totalQuantity}',
            timestamp: DateTime.now(),
          ),
        );
        await _storage.saveTransactions(_transactions);
      }
      await _storage.saveComponents(_components);
      notifyListeners();
    }
  }

  Future<bool> deleteComponent(String id) async {
    final index = _components.indexWhere((c) => c.id == id);
    if (index == -1) return false;

    final comp = _components[index];
    if (comp.inUseQuantity > 0) {
      throw Exception(
        'Cannot delete "${comp.name}". There are ${comp.inUseQuantity} unit(s) currently checked out in active projects.',
      );
    }

    _components.removeAt(index);
    _transactions.removeWhere((t) => t.componentId == id);

    await _storage.saveComponents(_components);
    await _storage.saveTransactions(_transactions);
    notifyListeners();
    return true;
  }

  Future<void> restockComponent(
    String componentId,
    int additionalQty, {
    String? note,
  }) async {
    if (additionalQty <= 0) {
      throw Exception('Restock quantity must be positive.');
    }
    final index = _components.indexWhere((c) => c.id == componentId);
    if (index == -1) return;

    final comp = _components[index];
    _components[index] = comp.copyWith(
      totalQuantity: comp.totalQuantity + additionalQty,
      updatedAt: DateTime.now(),
    );

    final tx = StockTransaction(
      id: _uuid.v4(),
      componentId: componentId,
      type: TransactionType.restock,
      quantityDelta: additionalQty,
      note: note?.trim().isNotEmpty == true ? note!.trim() : 'Workbench restock',
      timestamp: DateTime.now(),
    );
    _transactions.insert(0, tx);

    await _storage.saveComponents(_components);
    await _storage.saveTransactions(_transactions);
    notifyListeners();
  }

  Future<void> auditComponent(
    String componentId,
    int newTotal, {
    String? note,
  }) async {
    final index = _components.indexWhere((c) => c.id == componentId);
    if (index == -1) return;

    final comp = _components[index];
    if (newTotal < 0) {
      throw Exception('Audited total cannot be negative.');
    }
    if (newTotal < comp.inUseQuantity) {
      throw Exception(
        'Audited total cannot be lower than in-use units (${comp.inUseQuantity}).',
      );
    }

    final delta = newTotal - comp.totalQuantity;
    _components[index] = comp.copyWith(
      totalQuantity: newTotal,
      updatedAt: DateTime.now(),
    );

    final tx = StockTransaction(
      id: _uuid.v4(),
      componentId: componentId,
      type: TransactionType.audit,
      quantityDelta: delta,
      note: note?.trim().isNotEmpty == true
          ? note!.trim()
          : 'Physical audit adjustment',
      timestamp: DateTime.now(),
    );
    _transactions.insert(0, tx);

    await _storage.saveComponents(_components);
    await _storage.saveTransactions(_transactions);
    notifyListeners();
  }

  Future<void> applyCheckout(
    String componentId,
    int quantity,
    String projectId,
    String projectName, {
    String? note,
  }) async {
    if (quantity <= 0) {
      throw Exception('Checkout quantity must be greater than zero.');
    }
    final index = _components.indexWhere((c) => c.id == componentId);
    if (index == -1) throw Exception('Component not found.');

    final comp = _components[index];
    if (quantity > comp.availableQuantity) {
      throw Exception(
        'Insufficient available stock (Requested: $quantity, Available: ${comp.availableQuantity}).',
      );
    }

    _components[index] = comp.copyWith(
      inUseQuantity: comp.inUseQuantity + quantity,
      updatedAt: DateTime.now(),
    );

    final tx = StockTransaction(
      id: _uuid.v4(),
      componentId: componentId,
      projectId: projectId,
      projectName: projectName,
      type: TransactionType.checkout,
      quantityDelta: -quantity,
      note: note?.trim().isNotEmpty == true
          ? note!.trim()
          : 'Checked out to $projectName',
      timestamp: DateTime.now(),
    );
    _transactions.insert(0, tx);

    await _storage.saveComponents(_components);
    await _storage.saveTransactions(_transactions);
    notifyListeners();
  }

  Future<void> applyReturn(
    String componentId,
    int quantity,
    String projectId,
    String projectName, {
    String? note,
  }) async {
    if (quantity <= 0) {
      throw Exception('Return quantity must be greater than zero.');
    }
    final index = _components.indexWhere((c) => c.id == componentId);
    if (index == -1) throw Exception('Component not found.');

    final comp = _components[index];
    if (quantity > comp.inUseQuantity) {
      throw Exception(
        'Return quantity ($quantity) exceeds units currently in use (${comp.inUseQuantity}).',
      );
    }

    _components[index] = comp.copyWith(
      inUseQuantity: comp.inUseQuantity - quantity,
      updatedAt: DateTime.now(),
    );

    final tx = StockTransaction(
      id: _uuid.v4(),
      componentId: componentId,
      projectId: projectId,
      projectName: projectName,
      type: TransactionType.checkin,
      quantityDelta: quantity,
      note: note?.trim().isNotEmpty == true
          ? note!.trim()
          : 'Returned from $projectName',
      timestamp: DateTime.now(),
    );
    _transactions.insert(0, tx);

    await _storage.saveComponents(_components);
    await _storage.saveTransactions(_transactions);
    notifyListeners();
  }

  Future<void> replaceFromImport(
    List<HardwareComponent> components,
    List<StockTransaction> transactions,
  ) async {
    _components = List<HardwareComponent>.from(components);
    _transactions = List<StockTransaction>.from(transactions);
    await _storage.saveComponents(_components);
    await _storage.saveTransactions(_transactions);
    notifyListeners();
  }
}
