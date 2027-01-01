import 'hardware_component.dart';

/// Structured offline Hardware Component Catalogue record.
///
/// Separate from visual asset illustrations (`HardwareAssetRegistry`) so every
/// component identity is searchable offline even without a dedicated image.
class CatalogueEntry {
  final String id;
  final String name;
  final String? manufacturer;
  final String? manufacturerPartNumber;
  final List<String> aliases;
  final String category;
  final String? subcategory;
  final String? description;
  final Map<String, String> specifications;
  final String? package;
  final String? footprint;
  final String? datasheetUrl;
  final String? pinoutUrl;
  final List<String> suggestedTags;
  final String? hardwareAssetId;
  final List<String> sourceIds;
  final String verificationStatus;
  final bool isCustom;

  const CatalogueEntry({
    required this.id,
    required this.name,
    this.manufacturer,
    this.manufacturerPartNumber,
    this.aliases = const [],
    required this.category,
    this.subcategory,
    this.description,
    this.specifications = const {},
    this.package,
    this.footprint,
    this.datasheetUrl,
    this.pinoutUrl,
    this.suggestedTags = const [],
    this.hardwareAssetId,
    this.sourceIds = const [],
    this.verificationStatus = 'verified',
    this.isCustom = false,
  });

  ComponentCategory get resolvedCategory {
    final c = category.toLowerCase();
    if (c.contains('micro') || c.contains('mcu') || c.contains('board')) {
      return ComponentCategory.microcontrollers;
    }
    if (c.contains('sensor')) return ComponentCategory.sensors;
    if (c.contains('actuat') || c.contains('motor') || c.contains('relay')) {
      return ComponentCategory.actuators;
    }
    if (c.contains('comm') || c.contains('net') || c.contains('rf') || c.contains('wireless')) {
      return ComponentCategory.communication;
    }
    if (c.contains('power') || c.contains('regulat') || c.contains('batt')) {
      return ComponentCategory.power;
    }
    if (c.contains('display') || c.contains('oled') || c.contains('lcd') || c.contains('led')) {
      return ComponentCategory.displays;
    }
    if (c.contains('passive') || c.contains('resist') || c.contains('capacit') || c.contains('induct')) {
      return ComponentCategory.passives;
    }
    return ComponentCategory.misc;
  }

  String get displaySubtitle {
    final parts = <String>[];
    if (manufacturer != null && manufacturer!.isNotEmpty) {
      parts.add(manufacturer!);
    }
    if (subcategory != null && subcategory!.isNotEmpty) {
      parts.add(subcategory!);
    } else {
      parts.add(resolvedCategory.label);
    }
    if (package != null && package!.isNotEmpty) {
      parts.add(package!);
    }
    return parts.join(' · ');
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'manufacturer': manufacturer,
        'manufacturerPartNumber': manufacturerPartNumber,
        'aliases': aliases,
        'category': category,
        'subcategory': subcategory,
        'description': description,
        'specifications': specifications,
        'package': package,
        'footprint': footprint,
        'datasheetUrl': datasheetUrl,
        'pinoutUrl': pinoutUrl,
        'suggestedTags': suggestedTags,
        'hardwareAssetId': hardwareAssetId,
        'sourceIds': sourceIds,
        'verificationStatus': verificationStatus,
        if (isCustom) 'isCustom': true,
      };

  factory CatalogueEntry.fromJson(Map<String, dynamic> json) {
    final specsRaw = json['specifications'];
    final specs = specsRaw is Map
        ? specsRaw.map((k, v) => MapEntry(k.toString(), v.toString()))
        : const <String, String>{};
    return CatalogueEntry(
      id: json['id'] as String,
      name: json['name'] as String,
      manufacturer: json['manufacturer'] as String?,
      manufacturerPartNumber: json['manufacturerPartNumber'] as String?,
      aliases: (json['aliases'] as List? ?? [])
          .map((e) => e.toString())
          .toList(),
      category: json['category'] as String? ?? 'misc',
      subcategory: json['subcategory'] as String?,
      description: json['description'] as String?,
      specifications: specs,
      package: json['package'] as String?,
      footprint: json['footprint'] as String?,
      datasheetUrl: json['datasheetUrl'] as String?,
      pinoutUrl: json['pinoutUrl'] as String?,
      suggestedTags: (json['suggestedTags'] as List? ?? [])
          .map((e) => e.toString())
          .toList(),
      hardwareAssetId: json['hardwareAssetId'] as String?,
      sourceIds: (json['sourceIds'] as List? ?? [])
          .map((e) => e.toString())
          .toList(),
      verificationStatus:
          json['verificationStatus'] as String? ?? 'verified',
      isCustom: json['isCustom'] as bool? ?? false,
    );
  }
}
