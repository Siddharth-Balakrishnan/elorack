import 'dart:convert';
import 'package:intl/intl.dart';
import '../models/catalogue_entry.dart';
import '../models/hardware_component.dart';
import '../models/hardware_project.dart';
import '../models/purchase_order.dart';
import '../models/stock_transaction.dart';
import '../models/workbench_layout.dart';

class ValidatedImportPayload {
  final List<HardwareComponent> components;
  final List<HardwareProject> projects;
  final List<StockTransaction> transactions;
  final List<PurchaseOrder> orders;
  final List<RackLayout>? racks;
  final List<ProjectNodeLayout>? projectNodes;
  final List<WorkbenchAnnotation>? annotations;
  final List<CatalogueEntry>? customCatalogue;
  final Map<String, dynamic>? settings;

  const ValidatedImportPayload({
    required this.components,
    required this.projects,
    required this.transactions,
    this.orders = const [],
    this.racks,
    this.projectNodes,
    this.annotations,
    this.customCatalogue,
    this.settings,
  });
}

class ExportService {
  ExportService._();

  /// Filesystem-safe timestamped filename matching R03 §12.2:
  /// `elorack_backup_YYYY-MM-DD_HH-mm-ss.{json,csv}` (no colons!).
  static String timestampedFilename({
    required bool isJson,
    DateTime? at,
  }) {
    final stamp = DateFormat('yyyy-MM-dd_HH-mm-ss').format(at ?? DateTime.now());
    final ext = isJson ? 'json' : 'csv';
    return 'elorack_backup_$stamp.$ext';
  }

  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  /// Structured CSV inventory export with quote/comma/newline escaping and
  /// spreadsheet formula-injection neutralization (prefixes leading = + - @ \t \r).
  static String exportAsCsv(
    List<HardwareComponent> components, {
    String currencyCode = 'INR',
    List<RackLayout> racks = const [],
  }) {
    final rackMap = {for (final r in racks) r.rackId.toLowerCase(): r};
    final buffer = StringBuffer();
    buffer.writeln(
      'ID,Name,SKU,Category,Total Quantity,In Use,Available,Low Stock Threshold,Location,Rack ID,Rack Name,Procurement Tracked,Vendor,Unit Price ($currencyCode),Datasheet URL,Pinout URL,Tags,Specs',
    );

    for (final c in components) {
      final effRackId = c.rackId?.trim().isNotEmpty == true
          ? c.rackId!.trim().toLowerCase()
          : c.effectiveRackId;
      final rackObj = rackMap[effRackId];
      final rackIdOut = c.rackId == 'unassigned'
          ? 'unassigned'
          : effRackId;
      final rackName = rackObj != null
          ? (c.rackId == null
              ? '${rackObj.code} - ${rackObj.name} (inferred)'
              : '${rackObj.code} - ${rackObj.name}')
          : (c.rackId == 'unassigned' ? 'Unassigned' : 'Inferred ($effRackId)');
      final row = [
        _escapeCsv(c.id),
        _escapeCsv(c.name),
        _escapeCsv(c.sku),
        _escapeCsv(c.category.label),
        c.totalQuantity.toString(),
        c.inUseQuantity.toString(),
        c.availableQuantity.toString(),
        c.lowStockThreshold.toString(),
        _escapeCsv(c.physicalLocation),
        _escapeCsv(rackIdOut),
        _escapeCsv(rackName),
        c.isProcurementTracked.toString(),
        _escapeCsv(c.vendor ?? ''),
        c.unitPrice?.toStringAsFixed(2) ?? '',
        _escapeCsv(c.datasheetUrl ?? ''),
        _escapeCsv(c.pinoutUrl ?? ''),
        _escapeCsv(c.tags.join('; ')),
        _escapeCsv(
          c.specs.entries.map((e) => '${e.key}: ${e.value}').join('; '),
        ),
      ];
      buffer.writeln(row.join(','));
    }

    return buffer.toString();
  }

  /// Complete restorable JSON backup (schemaVersion 4).
  static String exportAsJson(
    List<HardwareComponent> components, {
    List<HardwareProject>? projects,
    List<StockTransaction>? transactions,
    List<PurchaseOrder>? orders,
    List<RackLayout>? racks,
    List<ProjectNodeLayout>? projectNodes,
    List<WorkbenchAnnotation>? annotations,
    List<CatalogueEntry>? customCatalogue,
    Map<String, dynamic>? settings,
    DateTime? exportedAt,
  }) {
    const encoder = JsonEncoder.withIndent('  ');
    final stamp = exportedAt ?? DateTime.now();
    return encoder.convert({
      'app': 'EloRack',
      'schemaVersion': 5,
      'exportedAt': stamp.toIso8601String(),
      'totalComponents': components.length,
      'components': components.map((c) => c.toJson()).toList(),
      if (projects != null) 'projects': projects.map((p) => p.toJson()).toList(),
      if (transactions != null)
        'transactions': transactions.map((t) => t.toJson()).toList(),
      if (orders != null) 'orders': orders.map((o) => o.toJson()).toList(),
      if (racks != null) 'racks': racks.map((r) => r.toJson()).toList(),
      if (projectNodes != null)
        'projectNodes': projectNodes.map((n) => n.toJson()).toList(),
      if (annotations != null)
        'annotations': annotations.map((a) => a.toJson()).toList(),
      if (customCatalogue != null)
        'customCatalogue': customCatalogue.map((e) => e.toJson()).toList(),
      'settings': ?settings,
    });
  }

  /// Strictly validates an imported JSON backup (backwards-compatible with v1–v4).
  static ValidatedImportPayload parseAndValidateJson(
    String raw, {
    required List<HardwareProject> currentProjects,
    required List<StockTransaction> currentTransactions,
    List<PurchaseOrder> currentOrders = const [],
  }) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (e) {
      throw FormatException('Invalid JSON syntax: $e');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Root JSON value must be an object.');
    }

    final compsRaw = decoded['components'];
    if (compsRaw is! List) {
      throw const FormatException('Missing or invalid "components" array.');
    }

    final components = <HardwareComponent>[];
    final seenCompIds = <String>{};
    for (var i = 0; i < compsRaw.length; i++) {
      final item = compsRaw[i];
      if (item is! Map<String, dynamic>) {
        throw FormatException('Component at index $i is not a JSON object.');
      }
      if (item['id'] is! String || (item['id'] as String).trim().isEmpty) {
        throw FormatException('Component at index $i is missing a valid id.');
      }
      if (item['name'] is! String || (item['name'] as String).trim().isEmpty) {
        throw FormatException('Component at index $i is missing a valid name.');
      }
      if (item['sku'] is! String || (item['sku'] as String).trim().isEmpty) {
        throw FormatException('Component at index $i is missing a valid sku.');
      }
      if (item['totalQuantity'] is! num) {
        throw FormatException(
          'Component at index $i is missing numeric totalQuantity.',
        );
      }
      final comp = HardwareComponent.fromJson(item);
      if (!seenCompIds.add(comp.id)) {
        throw FormatException('Duplicate component id "${comp.id}".');
      }
      if (comp.totalQuantity < 0 || comp.inUseQuantity < 0) {
        throw FormatException(
          'Component "${comp.name}" has negative quantities.',
        );
      }
      if (comp.inUseQuantity > comp.totalQuantity) {
        throw FormatException(
          'Component "${comp.name}" has inUseQuantity (${comp.inUseQuantity}) > totalQuantity (${comp.totalQuantity}).',
        );
      }
      components.add(comp);
    }

    final List<HardwareProject> projects;
    if (decoded.containsKey('projects')) {
      final projsRaw = decoded['projects'];
      if (projsRaw is! List) {
        throw const FormatException('Invalid "projects" array.');
      }
      projects = [];
      final seenProjIds = <String>{};
      for (var i = 0; i < projsRaw.length; i++) {
        final item = projsRaw[i];
        if (item is! Map<String, dynamic>) {
          throw FormatException('Project at index $i is not a JSON object.');
        }
        final proj = HardwareProject.fromJson(item);
        if (!seenProjIds.add(proj.id)) {
          throw FormatException('Duplicate project id "${proj.id}".');
        }
        for (final alloc in proj.allocations) {
          if (alloc.quantity < 0) {
            throw FormatException(
              'Project "${proj.name}" has a negative allocation quantity.',
            );
          }
          if (!seenCompIds.contains(alloc.componentId)) {
            throw FormatException(
              'Project "${proj.name}" references unknown component "${alloc.componentId}".',
            );
          }
        }
        projects.add(proj);
      }

      final allocSums = <String, int>{};
      for (final p in projects) {
        for (final a in p.allocations) {
          allocSums[a.componentId] =
              (allocSums[a.componentId] ?? 0) + a.quantity;
        }
      }
      for (var i = 0; i < components.length; i++) {
        final c = components[i];
        final sum = allocSums[c.id] ?? 0;
        if (sum > c.totalQuantity) {
          throw FormatException(
            'Allocated units ($sum) exceed total stock (${c.totalQuantity}) for "${c.name}".',
          );
        }
        // Preserve legitimate unassigned in-use units instead of silently
        // overwriting them; only raise inUseQuantity if recorded allocations
        // exceed it (never above totalQuantity, validated above).
        if (c.inUseQuantity < sum) {
          components[i] = c.copyWith(inUseQuantity: sum);
        }
      }
    } else {
      projects = currentProjects;
    }

    final List<StockTransaction> transactions;
    if (decoded.containsKey('transactions')) {
      final txRaw = decoded['transactions'];
      if (txRaw is! List) {
        throw const FormatException('Invalid "transactions" array.');
      }
      transactions = txRaw
          .whereType<Map<String, dynamic>>()
          .map(StockTransaction.fromJson)
          .toList();
    } else {
      transactions = currentTransactions;
    }

    final List<PurchaseOrder> orders;
    if (decoded.containsKey('orders')) {
      final ordRaw = decoded['orders'];
      if (ordRaw is! List) {
        throw const FormatException('Invalid "orders" array.');
      }
      orders = ordRaw
          .whereType<Map<String, dynamic>>()
          .map(PurchaseOrder.fromJson)
          .toList();
    } else {
      orders = currentOrders;
    }

    final racks = decoded['racks'] is List
        ? (decoded['racks'] as List)
            .whereType<Map<String, dynamic>>()
            .map(RackLayout.fromJson)
            .toList()
        : null;
    final projectNodes = decoded['projectNodes'] is List
        ? (decoded['projectNodes'] as List)
            .whereType<Map<String, dynamic>>()
            .map(ProjectNodeLayout.fromJson)
            .toList()
        : null;
    final annotations = decoded['annotations'] is List
        ? (decoded['annotations'] as List)
            .whereType<Map<String, dynamic>>()
            .map(WorkbenchAnnotation.fromJson)
            .toList()
        : null;
    final customCatalogue = decoded['customCatalogue'] is List
        ? (decoded['customCatalogue'] as List)
            .whereType<Map<String, dynamic>>()
            .map(CatalogueEntry.fromJson)
            .toList()
        : null;
    final settings = decoded['settings'] is Map<String, dynamic>
        ? decoded['settings'] as Map<String, dynamic>
        : null;

    return ValidatedImportPayload(
      components: components,
      projects: projects,
      transactions: transactions,
      orders: orders,
      racks: racks,
      projectNodes: projectNodes,
      annotations: annotations,
      customCatalogue: customCatalogue,
      settings: settings,
    );
  }

  static String _escapeCsv(String raw) {
    // Mitigate spreadsheet formula injection for untrusted leading chars
    var value = raw;
    if (value.isNotEmpty) {
      final first = value[0];
      if (first == '=' ||
          first == '+' ||
          first == '-' ||
          first == '@' ||
          first == '\t' ||
          first == '\r') {
        value = "'$value";
      }
    }
    if (value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
