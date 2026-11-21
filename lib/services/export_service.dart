import 'dart:convert';
import '../models/hardware_component.dart';

class ExportService {
  ExportService._();

  static String exportAsCsv(List<HardwareComponent> components) {
    final buffer = StringBuffer();
    // CSV Header
    buffer.writeln(
      'ID,Name,SKU,Category,Total Quantity,In Use,Available,Low Stock Threshold,Location,Procurement Tracked,Vendor,Unit Price (INR),Datasheet URL,Pinout URL,Tags,Specs',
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

  static String exportAsJson(List<HardwareComponent> components) {
    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert({
      'app': 'EloRack',
      'exportedAt': DateTime.now().toIso8601String(),
      'totalComponents': components.length,
      'components': components.map((c) => c.toJson()).toList(),
    });
  }

  static String _escapeCsv(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}

