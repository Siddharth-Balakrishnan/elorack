import 'package:flutter/foundation.dart';
import '../models/hardware_project.dart';
import '../services/local_storage_service.dart';
import 'inventory_provider.dart';

class ComponentProjectHolding {
  final HardwareProject project;
  final int quantity;
  final String? note;

  const ComponentProjectHolding({
    required this.project,
    required this.quantity,
    this.note,
  });
}

class ProjectProvider with ChangeNotifier {
  final LocalStorageService _storage;
  List<HardwareProject> _projects = [];

  String _searchQuery = '';
  ProjectStatus? _statusFilter;

  ProjectProvider(this._storage) {
    loadData();
  }

  void loadData() {
    _projects = _storage.loadProjects();
    notifyListeners();
  }

  List<HardwareProject> get projects => List.unmodifiable(_projects);
  String get searchQuery => _searchQuery;
  ProjectStatus? get statusFilter => _statusFilter;

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setStatusFilter(ProjectStatus? status) {
    _statusFilter = status;
    notifyListeners();
  }

  void clearFilters() {
    _searchQuery = '';
    _statusFilter = null;
    notifyListeners();
  }

  List<HardwareProject> get filteredProjects {
    return _projects.where((p) {
      if (_statusFilter != null && p.status != _statusFilter) {
        return false;
      }

      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.toLowerCase().trim();
        final matchName = p.name.toLowerCase().contains(q);
        final matchDesc = p.description.toLowerCase().contains(q);
        final matchTeam = p.teamMembers.any((m) => m.toLowerCase().contains(q));
        if (!matchName && !matchDesc && !matchTeam) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  int countForStatus(ProjectStatus? status) {
    if (status == null) return _projects.length;
    return _projects.where((p) => p.status == status).length;
  }

  int get activeProjectsCount =>
      _projects.where((p) => p.status == ProjectStatus.inProgress).length;

  /// Sum of physical units allocated across all projects (source of truth).
  int get totalAllocatedUnits =>
      _projects.fold(0, (sum, p) => sum + p.totalAllocatedQuantity);

  /// Live list of all projects currently holding units of [componentId].
  List<ComponentProjectHolding> holdingsForComponent(String componentId) {
    final result = <ComponentProjectHolding>[];
    for (final p in _projects) {
      for (final a in p.allocations) {
        if (a.componentId == componentId && a.quantity > 0) {
          result.add(ComponentProjectHolding(
            project: p,
            quantity: a.quantity,
            note: a.note,
          ));
        }
      }
    }
    return result;
  }

  HardwareProject? getProjectById(String id) {
    try {
      return _projects.firstWhere((p) => p.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<void> createProject(HardwareProject project) async {
    _projects.insert(0, project);
    await _storage.saveProjects(_projects);
    notifyListeners();
  }

  Future<void> updateProject(HardwareProject updated) async {
    final index = _projects.indexWhere((p) => p.id == updated.id);
    if (index != -1) {
      _projects[index] = updated.copyWith(updatedAt: DateTime.now());
      await _storage.saveProjects(_projects);
      notifyListeners();
    }
  }

  Future<void> archiveProject(String id) async {
    final index = _projects.indexWhere((p) => p.id == id);
    if (index != -1) {
      // Preserves physical allocations accurately on archive.
      _projects[index] = _projects[index].copyWith(
        status: ProjectStatus.archived,
        updatedAt: DateTime.now(),
      );
      await _storage.saveProjects(_projects);
      notifyListeners();
    }
  }

  Future<void> deleteProject(String id, InventoryProvider inventory) async {
    final index = _projects.indexWhere((p) => p.id == id);
    if (index == -1) return;

    final proj = _projects[index];
    for (final alloc in proj.allocations) {
      if (alloc.quantity > 0) {
        await inventory.applyReturn(
          alloc.componentId,
          alloc.quantity,
          proj.id,
          proj.name,
          note: 'Automatic return upon project deletion',
        );
      }
    }

    _projects.removeAt(index);
    await _storage.saveProjects(_projects);
    notifyListeners();
  }

  Future<void> updateProgress(
    String projectId,
    int percent,
    int health,
    ProjectStatus? status,
  ) async {
    final index = _projects.indexWhere((p) => p.id == projectId);
    if (index != -1) {
      final p = _projects[index];
      _projects[index] = p.copyWith(
        completionPercent: percent.clamp(0, 100),
        healthScore: health.clamp(0, 100),
        status: status ?? p.status,
        updatedAt: DateTime.now(),
      );
      await _storage.saveProjects(_projects);
      notifyListeners();
    }
  }

  Future<void> checkoutPart({
    required String projectId,
    required String componentId,
    required int quantity,
    String? note,
    required InventoryProvider inventory,
  }) async {
    if (quantity <= 0) {
      throw Exception('Checkout quantity must be greater than zero.');
    }
    final projIndex = _projects.indexWhere((p) => p.id == projectId);
    if (projIndex == -1) throw Exception('Project not found.');

    final project = _projects[projIndex];

    await inventory.applyCheckout(
      componentId,
      quantity,
      project.id,
      project.name,
      note: note,
    );

    final existingAllocs = List<ProjectAllocation>.from(project.allocations);
    final allocIndex =
        existingAllocs.indexWhere((a) => a.componentId == componentId);

    if (allocIndex != -1) {
      existingAllocs[allocIndex] = existingAllocs[allocIndex].copyWith(
        quantity: existingAllocs[allocIndex].quantity + quantity,
        note: note?.trim().isNotEmpty == true ? note!.trim() : existingAllocs[allocIndex].note,
      );
    } else {
      existingAllocs.add(
        ProjectAllocation(
          componentId: componentId,
          quantity: quantity,
          note: note?.trim().isNotEmpty == true ? note!.trim() : null,
        ),
      );
    }

    _projects[projIndex] = project.copyWith(
      allocations: existingAllocs,
      updatedAt: DateTime.now(),
    );

    await _storage.saveProjects(_projects);
    notifyListeners();
  }

  /// Atomic validated multi-component batch checkout (R03 §11.7).
  ///
  /// Merges duplicate component IDs and validates EVERY line against live
  /// authoritative availability BEFORE mutating any record. Either the entire
  /// batch commits or nothing changes.
  Future<void> checkoutBatchParts({
    required String projectId,
    required List<BatchCheckoutItem> items,
    required InventoryProvider inventory,
    String? batchId,
  }) async {
    if (items.isEmpty) {
      throw Exception('Select at least one component to check out.');
    }
    final projIndex = _projects.indexWhere((p) => p.id == projectId);
    if (projIndex == -1) throw Exception('Project not found.');
    final project = _projects[projIndex];

    // Merge duplicate component IDs so combined quantities are validated accurately
    final mergedQty = <String, int>{};
    final mergedNotes = <String, String?>{};
    for (final it in items) {
      if (it.quantity <= 0) {
        throw Exception('Checkout quantities must be greater than zero.');
      }
      mergedQty[it.componentId] = (mergedQty[it.componentId] ?? 0) + it.quantity;
      if (it.notes?.trim().isNotEmpty == true) {
        mergedNotes[it.componentId] = it.notes!.trim();
      }
    }

    // Phase 1: Validate ALL lines strictly before mutating any stock
    for (final entry in mergedQty.entries) {
      final comp = inventory.getComponentById(entry.key);
      if (comp == null) {
        throw Exception('Component ${entry.key} no longer exists.');
      }
      if (entry.value > comp.availableQuantity) {
        throw Exception(
          '${comp.name}: requested ${entry.value}, only ${comp.availableQuantity} available.',
        );
      }
    }

    // Phase 2: Commit validated batch entries
    final tag = batchId != null ? '[Batch $batchId]' : null;
    final existingAllocs = List<ProjectAllocation>.from(project.allocations);

    for (final entry in mergedQty.entries) {
      final noteParts = [
        ?tag,
        if (mergedNotes[entry.key] != null) mergedNotes[entry.key]!,
      ];
      final fullNote = noteParts.isNotEmpty ? noteParts.join(' ') : null;

      await inventory.applyCheckout(
        entry.key,
        entry.value,
        project.id,
        project.name,
        note: fullNote,
      );

      final allocIndex =
          existingAllocs.indexWhere((a) => a.componentId == entry.key);
      if (allocIndex != -1) {
        existingAllocs[allocIndex] = existingAllocs[allocIndex].copyWith(
          quantity: existingAllocs[allocIndex].quantity + entry.value,
          note: mergedNotes[entry.key] ?? existingAllocs[allocIndex].note,
        );
      } else {
        existingAllocs.add(ProjectAllocation(
          componentId: entry.key,
          quantity: entry.value,
          note: mergedNotes[entry.key],
        ));
      }
    }

    _projects[projIndex] = project.copyWith(
      allocations: existingAllocs,
      updatedAt: DateTime.now(),
    );
    await _storage.saveProjects(_projects);
    notifyListeners();
  }

  Future<void> returnPart({
    required String projectId,
    required String componentId,
    required int quantity,
    String? note,
    required InventoryProvider inventory,
  }) async {
    if (quantity <= 0) {
      throw Exception('Return quantity must be greater than zero.');
    }
    final projIndex = _projects.indexWhere((p) => p.id == projectId);
    if (projIndex == -1) throw Exception('Project not found.');

    final project = _projects[projIndex];
    final existingAllocs = List<ProjectAllocation>.from(project.allocations);
    final allocIndex =
        existingAllocs.indexWhere((a) => a.componentId == componentId);

    if (allocIndex == -1) {
      throw Exception('This part is not currently allocated to this project.');
    }

    final currentQty = existingAllocs[allocIndex].quantity;
    if (quantity > currentQty) {
      throw Exception(
          'Cannot return more than the allocated quantity ($currentQty).');
    }

    await inventory.applyReturn(
      componentId,
      quantity,
      project.id,
      project.name,
      note: note,
    );

    if (quantity == currentQty) {
      existingAllocs.removeAt(allocIndex);
    } else {
      existingAllocs[allocIndex] = existingAllocs[allocIndex].copyWith(
        quantity: currentQty - quantity,
      );
    }

    _projects[projIndex] = project.copyWith(
      allocations: existingAllocs,
      updatedAt: DateTime.now(),
    );

    await _storage.saveProjects(_projects);
    notifyListeners();
  }

  Future<void> replaceFromImport(List<HardwareProject> projects) async {
    _projects = List<HardwareProject>.from(projects);
    await _storage.saveProjects(_projects);
    notifyListeners();
  }
}

class BatchCheckoutItem {
  final String componentId;
  final int quantity;
  final String? notes;

  const BatchCheckoutItem({
    required this.componentId,
    required this.quantity,
    this.notes,
  });
}
