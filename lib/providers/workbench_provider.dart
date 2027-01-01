import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/hardware_component.dart';
import '../models/hardware_project.dart';
import '../models/workbench_layout.dart';
import '../services/local_storage_service.dart';

/// Persists Vault spatial workbench layout, project node positions,
/// editable annotations, scan history, and pending focus-navigation requests.
class WorkbenchProvider with ChangeNotifier {
  final LocalStorageService _storage;
  final _uuid = const Uuid();

  List<RackLayout> _racks = [];
  List<ProjectNodeLayout> _projectNodes = [];
  List<WorkbenchAnnotation> _annotations = [];
  List<ScanHistoryEntry> _scanHistory = [];

  /// Transient focus request so Search / Project Profile / Details can pan
  /// the Vault canvas to a specific component or project.
  String? _pendingFocusComponentId;
  String? _pendingFocusProjectId;

  WorkbenchProvider(this._storage) {
    loadData();
  }

  void loadData() {
    _racks = _storage.loadRacks();
    _projectNodes = _storage.loadProjectNodes();
    _annotations = _storage.loadAnnotations();
    _scanHistory = _storage.loadScanHistory();
    _deduplicateRackCodesInPlace();
    notifyListeners();
  }

  /// Normalises a display code for uniqueness comparison (e.g. "Rack  E" -> "rack e").
  static String normalizeRackCode(String raw) =>
      raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  /// Excel-style column letter sequence: 0->A, 25->Z, 26->AA, 27->AB...
  static String _indexToLetters(int index) {
    var n = index;
    final sb = StringBuffer();
    while (n >= 0) {
      sb.writeCharCode(65 + (n % 26));
      n = (n ~/ 26) - 1;
    }
    return sb.toString().split('').reversed.join();
  }

  /// Computes the next unused display code (Rack A..Z, Rack AA, Rack AB, ...).
  String nextAvailableRackCode() {
    final used = {for (final r in _racks) normalizeRackCode(r.code)};
    var idx = 0;
    while (true) {
      final candidate = 'Rack ${_indexToLetters(idx)}';
      if (!used.contains(normalizeRackCode(candidate))) {
        return candidate;
      }
      idx++;
    }
  }

  bool isRackCodeTaken(String code, {String? excludeRackId}) {
    final norm = normalizeRackCode(code);
    if (norm.isEmpty) return false;
    final excl = excludeRackId?.trim().toLowerCase();
    return _racks.any((r) =>
        (excl == null || r.rackId.toLowerCase() != excl) &&
        normalizeRackCode(r.code) == norm);
  }

  /// Safe migration: resolves duplicate display codes (e.g. two "Rack E"s)
  /// without changing stable internal `rackId` values or component links.
  void _deduplicateRackCodesInPlace() {
    final seen = <String>{};
    var changed = false;
    final updated = <RackLayout>[];
    for (final r in _racks) {
      final norm = normalizeRackCode(r.code);
      if (seen.add(norm)) {
        updated.add(r);
      } else {
        // Assign next available unique display code while keeping rackId intact
        var idx = 0;
        String nextCode;
        while (true) {
          nextCode = 'Rack ${_indexToLetters(idx)}';
          final nextNorm = normalizeRackCode(nextCode);
          if (!seen.contains(nextNorm) &&
              !_racks.any((other) =>
                  other.rackId != r.rackId &&
                  normalizeRackCode(other.code) == nextNorm)) {
            break;
          }
          idx++;
        }
        seen.add(normalizeRackCode(nextCode));
        updated.add(r.copyWith(code: nextCode));
        changed = true;
      }
    }
    if (changed) {
      _racks = updated;
      _storage.saveRacks(_racks);
    }
  }

  List<RackLayout> get racks => List.unmodifiable(_racks);
  List<ProjectNodeLayout> get projectNodes => List.unmodifiable(_projectNodes);
  List<WorkbenchAnnotation> get annotations => List.unmodifiable(_annotations);
  List<ScanHistoryEntry> get scanHistory => List.unmodifiable(_scanHistory);

  String? get pendingFocusComponentId => _pendingFocusComponentId;
  String? get pendingFocusProjectId => _pendingFocusProjectId;

  void requestFocusComponent(String componentId) {
    _pendingFocusComponentId = componentId;
    _pendingFocusProjectId = null;
    notifyListeners();
  }

  void requestFocusProject(String projectId) {
    _pendingFocusProjectId = projectId;
    _pendingFocusComponentId = null;
    notifyListeners();
  }

  void clearFocusRequest() {
    _pendingFocusComponentId = null;
    _pendingFocusProjectId = null;
  }

  /// Ensures every rack referenced by real inventory components has a layout entry.
  List<RackLayout> resolveRacksForComponents(
      List<HardwareComponent> components) {
    final map = {for (final r in _racks) r.rackId: r};
    var autoIdx = 0;

    for (final c in components) {
      final rid = c.effectiveRackId;
      if (!map.containsKey(rid)) {
        final letter = rid.replaceFirst('rack-', '').toUpperCase();
        final code = letter.length == 1 ? 'Rack $letter' : 'Rack ${letter.isEmpty ? 'G' : letter}';
        final col = autoIdx % 2;
        final row = 2 + (autoIdx ~/ 2);
        map[rid] = RackLayout(
          rackId: rid,
          code: code,
          name: c.category.label,
          x: col == 0 ? 24 : 348,
          y: 120 + row * 310.0,
          variant: autoIdx % 7,
        );
        autoIdx++;
      }
    }

    return map.values.toList();
  }

  /// Ensures every project with active allocations has a canvas node position.
  Map<String, ProjectNodeLayout> resolveProjectNodes(
      List<HardwareProject> projects) {
    final map = {for (final n in _projectNodes) n.projectId: n};
    var autoIdx = 0;
    for (final p in projects) {
      if (!map.containsKey(p.id)) {
        map[p.id] = ProjectNodeLayout(
          projectId: p.id,
          x: 680,
          y: 120 + autoIdx * 116.0,
        );
        autoIdx++;
      }
    }
    return map;
  }

  bool get hasPinnedNodes =>
      _racks.any((r) => r.isPinned) || _projectNodes.any((n) => n.isPinned);

  RackLayout? getRackById(String rackId) {
    final norm = rackId.trim().toLowerCase();
    try {
      return _racks.firstWhere((r) => r.rackId.toLowerCase() == norm);
    } catch (_) {
      return null;
    }
  }

  /// Creates a new explicit physical storage rack with a stable persisted ID
  /// and strictly unique normalized display code.
  Future<RackLayout> createRack({
    required String code,
    required String name,
    String? rackId,
    double? x,
    double? y,
  }) async {
    final cleanCode = code.trim().isEmpty ? nextAvailableRackCode() : code.trim();
    if (isRackCodeTaken(cleanCode)) {
      throw Exception('Rack identifier "$cleanCode" is already in use.');
    }
    final cleanName = name.trim().isEmpty ? 'Storage' : name.trim();
    final slugBase = cleanCode
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    var resolvedId = (rackId != null && rackId.trim().isNotEmpty)
        ? rackId.trim().toLowerCase()
        : (slugBase.isNotEmpty ? slugBase : 'rack-${_uuid.v4().substring(0, 6)}');
    var suffix = 2;
    while (_racks.any((r) => r.rackId.toLowerCase() == resolvedId)) {
      resolvedId = '$slugBase-$suffix';
      suffix++;
    }

    final col = _racks.length % 2;
    final row = _racks.length ~/ 2;
    final rack = RackLayout(
      rackId: resolvedId,
      code: cleanCode,
      name: cleanName,
      x: x ?? (col == 0 ? 20 : 348),
      y: y ?? (44 + row * 340.0),
      variant: _racks.length % 7,
      isPinned: false,
    );
    _racks.add(rack);
    await _storage.saveRacks(_racks);
    notifyListeners();
    return rack;
  }

  Future<void> updateRackMeta(
    String rackId, {
    required String code,
    required String name,
  }) async {
    final norm = rackId.trim().toLowerCase();
    final cleanCode = code.trim();
    if (cleanCode.isNotEmpty && isRackCodeTaken(cleanCode, excludeRackId: norm)) {
      throw Exception('Rack identifier "$cleanCode" is already in use.');
    }
    final idx = _racks.indexWhere((r) => r.rackId.toLowerCase() == norm);
    if (idx != -1) {
      _racks[idx] = _racks[idx].copyWith(
        code: cleanCode.isEmpty ? _racks[idx].code : cleanCode,
        name: name.trim().isEmpty ? _racks[idx].name : name.trim(),
      );
      await _storage.saveRacks(_racks);
      notifyListeners();
    } else {
      await createRack(code: code, name: name, rackId: norm);
    }
  }

  /// Removes a rack layout record (caller ensures components are reassigned first).
  Future<void> deleteRack(String rackId) async {
    final norm = rackId.trim().toLowerCase();
    _racks.removeWhere((r) => r.rackId.toLowerCase() == norm);
    await _storage.saveRacks(_racks);
    notifyListeners();
  }

  Future<void> moveRack(
    String rackId,
    double x,
    double y, {
    bool pin = true,
  }) async {
    final idx = _racks.indexWhere((r) => r.rackId == rackId);
    if (idx != -1) {
      _racks[idx] = _racks[idx].copyWith(x: x, y: y, isPinned: pin);
    } else {
      final letter = rackId.replaceFirst('rack-', '').toUpperCase();
      _racks.add(RackLayout(
        rackId: rackId,
        code: letter.length == 1 ? 'Rack $letter' : nextAvailableRackCode(),
        name: 'Storage',
        x: x,
        y: y,
        variant: _racks.length % 7,
        isPinned: pin,
      ));
    }
    notifyListeners();
    await _storage.saveRacks(_racks);
  }

  Future<void> moveProjectNode(
    String projectId,
    double x,
    double y, {
    bool pin = true,
  }) async {
    final idx = _projectNodes.indexWhere((n) => n.projectId == projectId);
    if (idx != -1) {
      _projectNodes[idx] =
          _projectNodes[idx].copyWith(x: x, y: y, isPinned: pin);
    } else {
      _projectNodes.add(ProjectNodeLayout(
        projectId: projectId,
        x: x,
        y: y,
        isPinned: pin,
      ));
    }
    notifyListeners();
    await _storage.saveProjectNodes(_projectNodes);
  }

  Future<void> unpinProjectNode(String projectId) async {
    final idx = _projectNodes.indexWhere((n) => n.projectId == projectId);
    if (idx != -1) {
      _projectNodes[idx] = _projectNodes[idx].copyWith(isPinned: false);
      await _storage.saveProjectNodes(_projectNodes);
      notifyListeners();
    }
  }

  Future<void> unpinRack(String rackId) async {
    final idx = _racks.indexWhere((r) => r.rackId == rackId);
    if (idx != -1) {
      _racks[idx] = _racks[idx].copyWith(isPinned: false);
      await _storage.saveRacks(_racks);
      notifyListeners();
    }
  }

  Future<void> applyAutoArrange(
    List<RackLayout> racks,
    List<ProjectNodeLayout> projectNodes, {
    bool resetPins = false,
  }) async {
    if (resetPins) {
      _racks = racks.map((r) => r.copyWith(isPinned: false)).toList();
      _projectNodes =
          projectNodes.map((n) => n.copyWith(isPinned: false)).toList();
    } else {
      final pinnedRacks = {
        for (final r in _racks)
          if (r.isPinned) r.rackId: r,
      };
      final pinnedProjs = {
        for (final n in _projectNodes)
          if (n.isPinned) n.projectId: n,
      };
      _racks = racks.map((r) => pinnedRacks[r.rackId] ?? r).toList();
      _projectNodes =
          projectNodes.map((n) => pinnedProjs[n.projectId] ?? n).toList();
    }
    await _storage.saveRacks(_racks);
    await _storage.saveProjectNodes(_projectNodes);
    notifyListeners();
  }

  Future<void> addAnnotation({
    required AnnotationType type,
    required String text,
    required double x,
    required double y,
    double rotation = -0.05,
    AnnotationAttachmentType attachedType = AnnotationAttachmentType.none,
    String? attachedId,
  }) async {
    final note = WorkbenchAnnotation(
      id: _uuid.v4(),
      type: type,
      text: text.trim(),
      x: x,
      y: y,
      rotation: rotation,
      attachedType: attachedType,
      attachedId: attachedId,
    );
    _annotations.add(note);
    await _storage.saveAnnotations(_annotations);
    notifyListeners();
  }

  Future<void> updateAnnotation(WorkbenchAnnotation updated) async {
    final idx = _annotations.indexWhere((a) => a.id == updated.id);
    if (idx != -1) {
      _annotations[idx] = updated;
      await _storage.saveAnnotations(_annotations);
      notifyListeners();
    }
  }

  Future<void> moveAnnotation(String id, double x, double y) async {
    final idx = _annotations.indexWhere((a) => a.id == id);
    if (idx != -1) {
      _annotations[idx] = _annotations[idx].copyWith(x: x, y: y);
      await _storage.saveAnnotations(_annotations);
      notifyListeners();
    }
  }

  Future<void> deleteAnnotation(String id) async {
    _annotations.removeWhere((a) => a.id == id);
    await _storage.saveAnnotations(_annotations);
    notifyListeners();
  }

  Future<void> recordScan({
    required String code,
    String? componentId,
    bool isManual = false,
  }) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty) return;

    _scanHistory.removeWhere(
      (e) => e.code.toLowerCase() == trimmed.toLowerCase(),
    );
    _scanHistory.insert(
      0,
      ScanHistoryEntry(
        code: trimmed,
        componentId: componentId,
        isManual: isManual,
        timestamp: DateTime.now(),
      ),
    );
    if (_scanHistory.length > 30) {
      _scanHistory = _scanHistory.sublist(0, 30);
    }
    await _storage.saveScanHistory(_scanHistory);
    notifyListeners();
  }

  Future<void> clearScanHistory() async {
    _scanHistory.clear();
    await _storage.saveScanHistory(_scanHistory);
    notifyListeners();
  }

  List<WorkbenchAnnotation> annotationsForComponent(String componentId) {
    return _annotations
        .where((a) =>
            a.attachedType == AnnotationAttachmentType.component &&
            a.attachedId == componentId)
        .toList();
  }

  Future<void> replaceFromImport({
    List<RackLayout>? racks,
    List<ProjectNodeLayout>? projectNodes,
    List<WorkbenchAnnotation>? annotations,
  }) async {
    if (racks != null) {
      _racks = List<RackLayout>.from(racks);
      await _storage.saveRacks(_racks);
    }
    if (projectNodes != null) {
      _projectNodes = List<ProjectNodeLayout>.from(projectNodes);
      await _storage.saveProjectNodes(_projectNodes);
    }
    if (annotations != null) {
      _annotations = List<WorkbenchAnnotation>.from(annotations);
      await _storage.saveAnnotations(_annotations);
    }
    notifyListeners();
  }
}
