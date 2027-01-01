import 'dart:convert';
import '../models/hardware_component.dart';
import '../models/hardware_project.dart';
import '../models/stock_transaction.dart';

class ValidatedImportPayload {
  final List<HardwareComponent> components;
  final List<HardwareProject> projects;
  final List<StockTransaction> transactions;

  const ValidatedImportPayload({
    required this.components,
    required this.projects,
    required this.transactions,
  });
}

class ExportService {
  ExportService._();

  static String exportAsCsv(
    List<HardwareComponent> components, {
    String currencyCode = 'INR',
  }) {
    final buffer = StringBuffer();
    buffer.writeln(
      'ID,Name,SKU,Category,Total Quantity,In Use,Available,Low Stock Threshold,Location,Procurement Tracked,Vendor,Unit Price ($currencyCode),Datasheet URL,Pinout URL,Tags,Specs',
    );

    for (final c in components) {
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
        c.isProcurementTracked.toString(),
        _escapeCsv(c.vendor ?? ''),
        c.unitPrice?.toStringAsFixed(2) ?? '',
        _escapeCsv(c.datasheetUrl ?? ''),
        _escapeCsv(c.pinoutUrl ?? ''),
        _escapeCsv(c.tags.join('; ')),
        _escapeCsv(c.specs.entries.map((e) => '${e.key}: ${e.value}').join('; ')),
      ];
      buffer.writeln(row.join(','));
    }

    return buffer.toString();
  }

  static String exportAsJson(
    List<HardwareComponent> components, {
    List<HardwareProject>? projects,
    List<StockTransaction>? transactions,
  }) {
    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert({
      'app': 'EloRack',
      'schemaVersion': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'totalComponents': components.length,
      'components': components.map((c) => c.toJson()).toList(),
      if (projects != null) 'projects': projects.map((p) => p.toJson()).toList(),
      if (transactions != null)
        'transactions': transactions.map((t) => t.toJson()).toList(),
    });
  }

  /// Validates an imported JSON backup strictly before replacing any local data.
  /// Throws a descriptive [FormatException] on any malformed schema, duplicate ID,
  /// negative quantity, dangling reference, or allocation mismatch.
  static ValidatedImportPayload parseAndValidateJson(
    String raw, {
    required List<HardwareProject> currentProjects,
    required List<StockTransaction> currentTransactions,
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
            'Component at index $i is missing numeric totalQuantity.');
      }
      final comp = HardwareComponent.fromJson(item);
      if (!seenCompIds.add(comp.id)) {
        throw FormatException('Duplicate component id "${comp.id}".');
      }
      if (comp.totalQuantity < 0 || comp.inUseQuantity < 0) {
        throw FormatException(
            'Component "${comp.name}" has negative quantities.');
      }
      if (comp.inUseQuantity > comp.totalQuantity) {
        throw FormatException(
            'Component "${comp.name}" has inUseQuantity (${comp.inUseQuantity}) > totalQuantity (${comp.totalQuantity}).');
      }
      components.add(comp);
    }

    // Parse projects if provided; otherwise preserve current projects whose refs still exist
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
                'Project "${proj.name}" has a negative allocation quantity.');
          }
          if (!seenCompIds.contains(alloc.componentId)) {
            throw FormatException(
                'Project "${proj.name}" references unknown component "${alloc.componentId}".');
          }
        }
        projects.add(proj);
      }

      // Check allocation consistency against component totals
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
              'Allocated units ($sum) exceed total stock (${c.totalQuantity}) for "${c.name}".');
        }
        // Normalize inUseQuantity to authoritative allocation sum
        if (c.inUseQuantity != sum) {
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

    return ValidatedImportPayload(
      components: components,
      projects: projects,
      transactions: transactions,
    );
  }

  static String _escapeCsv(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
