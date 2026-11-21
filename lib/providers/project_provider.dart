import 'package:flutter/foundation.dart';
import '../models/hardware_project.dart';
import '../services/local_storage_service.dart';
import 'inventory_provider.dart';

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

  int get activeProjectsCount =>
      _projects.where((p) => p.status == ProjectStatus.inProgress).length;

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

  Future<void> deleteProject(String id, InventoryProvider inventory) async {
    final index = _projects.indexWhere((p) => p.id == id);
    if (index == -1) return;

    final proj = _projects[index];
    // Return all remaining allocations back to inventory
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

  Future<void> updateProgress(String projectId, int percent, int health, ProjectStatus? status) async {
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
    if (quantity <= 0) return;
    final projIndex = _projects.indexWhere((p) => p.id == projectId);
    if (projIndex == -1) throw Exception('Project not found.');

    final project = _projects[projIndex];

    // Atomic stock checkout in inventory
    await inventory.applyCheckout(
      componentId,
      quantity,
      project.id,
      project.name,
      note: note,
    );

    // Update project allocations
    final existingAllocs = List<ProjectAllocation>.from(project.allocations);
    final allocIndex = existingAllocs.indexWhere((a) => a.componentId == componentId);

    if (allocIndex != -1) {
      existingAllocs[allocIndex] = existingAllocs[allocIndex].copyWith(
        quantity: existingAllocs[allocIndex].quantity + quantity,
      );
    } else {
      existingAllocs.add(
        ProjectAllocation(componentId: componentId, quantity: quantity),
      );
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
    if (quantity <= 0) return;
    final projIndex = _projects.indexWhere((p) => p.id == projectId);
    if (projIndex == -1) throw Exception('Project not found.');

    final project = _projects[projIndex];
    final existingAllocs = List<ProjectAllocation>.from(project.allocations);
    final allocIndex = existingAllocs.indexWhere((a) => a.componentId == componentId);

    if (allocIndex == -1) {
      throw Exception('This part is not currently allocated to this project.');
    }

    final currentQty = existingAllocs[allocIndex].quantity;
    if (quantity > currentQty) {
      throw Exception('Cannot return more than the allocated quantity ($currentQty).');
    }

    // Return to inventory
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
}

