import 'package:flutter/material.dart';
import '../core/theme/obsidian_colors.dart';

enum TransactionType {
  checkout,
  checkin,
  restock,
  audit,
  intake;

  String get label {
    switch (this) {
      case TransactionType.checkout:
        return 'Checkout';
      case TransactionType.checkin:
        return 'Check-in (Return)';
      case TransactionType.restock:
        return 'Restock';
      case TransactionType.audit:
        return 'Audit Adjustment';
      case TransactionType.intake:
        return 'Initial Intake';
    }
  }

  IconData get icon {
    switch (this) {
      case TransactionType.checkout:
        return Icons.output_rounded;
      case TransactionType.checkin:
        return Icons.input_rounded;
      case TransactionType.restock:
        return Icons.add_shopping_cart_rounded;
      case TransactionType.audit:
        return Icons.fact_check_outlined;
      case TransactionType.intake:
        return Icons.add_box_outlined;
    }
  }

  Color get color {
    switch (this) {
      case TransactionType.checkout:
        return ObsidianColors.amber;
      case TransactionType.checkin:
        return ObsidianColors.sage;
      case TransactionType.restock:
        return ObsidianColors.sand;
      case TransactionType.audit:
        return ObsidianColors.textPrimary;
      case TransactionType.intake:
        return ObsidianColors.sageBright;
    }
  }
}

class StockTransaction {
  final String id;
  final String componentId;
  final String? projectId;
  final String? projectName;
  final TransactionType type;
  final int quantityDelta;
  final String? note;
  final DateTime timestamp;

  const StockTransaction({
    required this.id,
    required this.componentId,
    this.projectId,
    this.projectName,
    required this.type,
    required this.quantityDelta,
    this.note,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'componentId': componentId,
      'projectId': projectId,
      'projectName': projectName,
      'type': type.name,
      'quantityDelta': quantityDelta,
      'note': note,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory StockTransaction.fromJson(Map<String, dynamic> json) {
    TransactionType t = TransactionType.restock;
    final typeStr = json['type'] as String?;
    if (typeStr != null) {
      for (final val in TransactionType.values) {
        if (val.name.toLowerCase() == typeStr.toLowerCase()) {
          t = val;
          break;
        }
      }
    }

    return StockTransaction(
      id: json['id'] as String,
      componentId: json['componentId'] as String,
      projectId: json['projectId'] as String?,
      projectName: json['projectName'] as String?,
      type: t,
      quantityDelta: (json['quantityDelta'] as num).toInt(),
      note: json['note'] as String?,
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
