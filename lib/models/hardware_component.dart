import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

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

  IconData get icon {
    switch (this) {
      case ComponentCategory.microcontrollers:
        return Icons.memory_rounded;
      case ComponentCategory.sensors:
        return Icons.sensors_rounded;
      case ComponentCategory.actuators:
        return Icons.smart_toy_outlined;
      case ComponentCategory.communication:
        return Icons.wifi_tethering_rounded;
      case ComponentCategory.power:
        return Icons.bolt_rounded;
      case ComponentCategory.displays:
        return Icons.tv_rounded;
      case ComponentCategory.passives:
        return Icons.grain_rounded;
      case ComponentCategory.misc:
        return Icons.category_rounded;
    }
  }

  Color get color {
    switch (this) {
      case ComponentCategory.microcontrollers:
        return AppColors.catMicrocontroller;
      case ComponentCategory.sensors:
        return AppColors.catSensor;
      case ComponentCategory.actuators:
        return AppColors.catActuator;
      case ComponentCategory.communication:
        return AppColors.catCommunication;
      case ComponentCategory.power:
        return AppColors.catPower;
      case ComponentCategory.displays:
        return AppColors.catDisplay;
      case ComponentCategory.passives:
        return AppColors.catPassives;
      case ComponentCategory.misc:
        return AppColors.catMisc;
    }
  }

  Color get badgeBg {
    return color.withValues(alpha: 0.12);
  }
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
  bool get isLowStock => availableQuantity <= lowStockThreshold && availableQuantity > 0;

  String get stockStatusLabel {
    if (isOutOfStock) return 'Out of Stock';
    if (isLowStock) return 'Low Stock';
    return 'In Stock';
  }

  Color get stockStatusColor {
    if (isOutOfStock) return AppColors.danger;
    if (isLowStock) return AppColors.warning;
    return AppColors.success;
  }

  Color get stockStatusBadgeColor {
    if (isOutOfStock) return AppColors.dangerBadge;
    if (isLowStock) return AppColors.warningBadge;
    return AppColors.successBadge;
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
    bool? isProcurementTracked,
    String? vendor,
    double? unitPrice,
    Map<String, String>? specs,
    String? datasheetUrl,
    String? pinoutUrl,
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
      isProcurementTracked: isProcurementTracked ?? this.isProcurementTracked,
      vendor: vendor ?? this.vendor,
      unitPrice: unitPrice ?? this.unitPrice,
      specs: specs ?? this.specs,
      datasheetUrl: datasheetUrl ?? this.datasheetUrl,
      pinoutUrl: pinoutUrl ?? this.pinoutUrl,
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

