import 'package:flutter/material.dart';
import '../core/theme/obsidian_colors.dart';

const Object _unset = Object();

enum ComponentCategory {
  microcontrollers,
  sensors,
  actuators,
  communication,
  power,
  displays,
  passives,
  misc;

  String get label {
    switch (this) {
      case ComponentCategory.microcontrollers:
        return 'Microcontrollers';
      case ComponentCategory.sensors:
        return 'Sensors';
      case ComponentCategory.actuators:
        return 'Actuators';
      case ComponentCategory.communication:
        return 'Communication';
      case ComponentCategory.power:
        return 'Power';
      case ComponentCategory.displays:
        return 'Displays';
      case ComponentCategory.passives:
        return 'Passives';
      case ComponentCategory.misc:
        return 'Misc';
    }
  }

  String get shortLabel {
    switch (this) {
      case ComponentCategory.microcontrollers:
        return 'MCU';
      case ComponentCategory.sensors:
        return 'SEN';
      case ComponentCategory.actuators:
        return 'ACT';
      case ComponentCategory.communication:
        return 'NET';
      case ComponentCategory.power:
        return 'PWR';
      case ComponentCategory.displays:
        return 'DSP';
      case ComponentCategory.passives:
        return 'PAS';
      case ComponentCategory.misc:
        return 'MISC';
    }
  }

  IconData get icon {
    switch (this) {
      case ComponentCategory.microcontrollers:
        return Icons.memory_rounded;
      case ComponentCategory.sensors:
        return Icons.sensors_rounded;
      case ComponentCategory.actuators:
        return Icons.precision_manufacturing_outlined;
      case ComponentCategory.communication:
        return Icons.wifi_tethering_rounded;
      case ComponentCategory.power:
        return Icons.bolt_rounded;
      case ComponentCategory.displays:
        return Icons.tv_rounded;
      case ComponentCategory.passives:
        return Icons.grain_rounded;
      case ComponentCategory.misc:
        return Icons.category_outlined;
    }
  }

  Color get color {
    switch (this) {
      case ComponentCategory.microcontrollers:
        return ObsidianColors.catMicrocontroller;
      case ComponentCategory.sensors:
        return ObsidianColors.catSensor;
      case ComponentCategory.actuators:
        return ObsidianColors.catActuator;
      case ComponentCategory.communication:
        return ObsidianColors.catCommunication;
      case ComponentCategory.power:
        return ObsidianColors.catPower;
      case ComponentCategory.displays:
        return ObsidianColors.catDisplay;
      case ComponentCategory.passives:
        return ObsidianColors.catPassives;
      case ComponentCategory.misc:
        return ObsidianColors.catMisc;
    }
  }

  Color get badgeBg => color.withValues(alpha: 0.16);
}

class HardwareComponent {
  final String id;
  final String name;
  final String sku;
  final String subtitle;
  final ComponentCategory category;
  final int totalQuantity;
  final int inUseQuantity;
  final int lowStockThreshold;
  final String physicalLocation;
  final String? rackId;
  final String? assetId;
  final String? notes;
  final bool isProcurementTracked;
  final String? vendor;
  final double? unitPrice;
  final Map<String, String> specs;
  final String? datasheetUrl;
  final String? pinoutUrl;
  final List<String> tags;
  final DateTime createdAt;
  final DateTime updatedAt;

  const HardwareComponent({
    required this.id,
    required this.name,
    required this.sku,
    required this.subtitle,
    required this.category,
    required this.totalQuantity,
    this.inUseQuantity = 0,
    this.lowStockThreshold = 5,
    required this.physicalLocation,
    this.rackId,
    this.assetId,
    this.notes,
    this.isProcurementTracked = false,
    this.vendor,
    this.unitPrice,
    this.specs = const {},
    this.datasheetUrl,
    this.pinoutUrl,
    this.tags = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  int get availableQuantity => totalQuantity - inUseQuantity;
  bool get isOutOfStock => availableQuantity <= 0;
  bool get isLowStock =>
      availableQuantity <= lowStockThreshold && availableQuantity > 0;

  String get effectiveRackId {
    if (rackId != null && rackId!.trim().isNotEmpty) {
      final norm = rackId!.trim().toLowerCase();
      if (norm == 'unassigned') return 'rack-unassigned';
      return norm;
    }
    final binMatch =
        RegExp(r'bin\s*([a-z])', caseSensitive: false).firstMatch(physicalLocation);
    if (binMatch != null) {
      return 'rack-${binMatch.group(1)!.toLowerCase()}';
    }
    final rackMatch =
        RegExp(r'rack\s*([a-z0-9]+)', caseSensitive: false).firstMatch(physicalLocation);
    if (rackMatch != null) {
      return 'rack-${rackMatch.group(1)!.toLowerCase()}';
    }
    return 'rack-unassigned';
  }

  String get stockStatusLabel {
    if (isOutOfStock) return 'Out of Stock';
    if (isLowStock) return 'Low Stock';
    return 'In Stock';
  }

  Color get stockStatusColor {
    if (isOutOfStock) return ObsidianColors.coral;
    if (isLowStock) return ObsidianColors.amber;
    return ObsidianColors.sage;
  }

  Color get stockStatusBadgeColor {
    if (isOutOfStock) return ObsidianColors.coralTint;
    if (isLowStock) return ObsidianColors.amberTint;
    return ObsidianColors.sageTint;
  }

  HardwareComponent copyWith({
    String? id,
    String? name,
    String? sku,
    String? subtitle,
    ComponentCategory? category,
    int? totalQuantity,
    int? inUseQuantity,
    int? lowStockThreshold,
    String? physicalLocation,
    Object? rackId = _unset,
    Object? assetId = _unset,
    Object? notes = _unset,
    bool? isProcurementTracked,
    Object? vendor = _unset,
    Object? unitPrice = _unset,
    Map<String, String>? specs,
    Object? datasheetUrl = _unset,
    Object? pinoutUrl = _unset,
    List<String>? tags,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return HardwareComponent(
      id: id ?? this.id,
      name: name ?? this.name,
      sku: sku ?? this.sku,
      subtitle: subtitle ?? this.subtitle,
      category: category ?? this.category,
      totalQuantity: totalQuantity ?? this.totalQuantity,
      inUseQuantity: inUseQuantity ?? this.inUseQuantity,
      lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
      physicalLocation: physicalLocation ?? this.physicalLocation,
      rackId: identical(rackId, _unset) ? this.rackId : rackId as String?,
      assetId: identical(assetId, _unset) ? this.assetId : assetId as String?,
      notes: identical(notes, _unset) ? this.notes : notes as String?,
      isProcurementTracked: isProcurementTracked ?? this.isProcurementTracked,
      vendor: identical(vendor, _unset) ? this.vendor : vendor as String?,
      unitPrice:
          identical(unitPrice, _unset) ? this.unitPrice : unitPrice as double?,
      specs: specs ?? this.specs,
      datasheetUrl: identical(datasheetUrl, _unset)
          ? this.datasheetUrl
          : datasheetUrl as String?,
      pinoutUrl:
          identical(pinoutUrl, _unset) ? this.pinoutUrl : pinoutUrl as String?,
      tags: tags ?? this.tags,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'sku': sku,
      'subtitle': subtitle,
      'category': category.name,
      'totalQuantity': totalQuantity,
      'inUseQuantity': inUseQuantity,
      'lowStockThreshold': lowStockThreshold,
      'physicalLocation': physicalLocation,
      'rackId': rackId,
      'assetId': assetId,
      'notes': notes,
      'isProcurementTracked': isProcurementTracked,
      'vendor': vendor,
      'unitPrice': unitPrice,
      'specs': specs,
      'datasheetUrl': datasheetUrl,
      'pinoutUrl': pinoutUrl,
      'tags': tags,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory HardwareComponent.fromJson(Map<String, dynamic> json) {
    ComponentCategory cat = ComponentCategory.misc;
    final catName = json['category'] as String?;
    if (catName != null) {
      for (final c in ComponentCategory.values) {
        if (c.name.toLowerCase() == catName.toLowerCase()) {
          cat = c;
          break;
        }
      }
    }

    final specsRaw = json['specs'];
    Map<String, String> parsedSpecs = {};
    if (specsRaw is Map) {
      parsedSpecs = specsRaw.map((k, v) => MapEntry(k.toString(), v.toString()));
    }

    final tagsRaw = json['tags'];
    List<String> parsedTags = [];
    if (tagsRaw is List) {
      parsedTags = tagsRaw.map((e) => e.toString()).toList();
    }

    return HardwareComponent(
      id: json['id'] as String,
      name: json['name'] as String,
      sku: json['sku'] as String,
      subtitle: json['subtitle'] as String? ?? '',
      category: cat,
      totalQuantity: (json['totalQuantity'] as num).toInt(),
      inUseQuantity: (json['inUseQuantity'] as num?)?.toInt() ?? 0,
      lowStockThreshold: (json['lowStockThreshold'] as num?)?.toInt() ?? 5,
      physicalLocation: json['physicalLocation'] as String? ?? 'General Storage',
      rackId: json['rackId'] as String?,
      assetId: json['assetId'] as String?,
      notes: json['notes'] as String?,
      isProcurementTracked: json['isProcurementTracked'] as bool? ?? false,
      vendor: json['vendor'] as String?,
      unitPrice: (json['unitPrice'] as num?)?.toDouble(),
      specs: parsedSpecs,
      datasheetUrl: json['datasheetUrl'] as String?,
      pinoutUrl: json['pinoutUrl'] as String?,
      tags: parsedTags,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
