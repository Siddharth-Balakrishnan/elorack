import 'package:flutter/material.dart';
import '../core/theme/obsidian_colors.dart';

const Object _unset = Object();

enum ProjectStatus {
  planning,
  inProgress,
  completed,
  archived;

  String get label {
    switch (this) {
      case ProjectStatus.planning:
        return 'Planning';
      case ProjectStatus.inProgress:
        return 'In Progress';
      case ProjectStatus.completed:
        return 'Completed';
      case ProjectStatus.archived:
        return 'Archived';
    }
  }

  IconData get icon {
    switch (this) {
      case ProjectStatus.planning:
        return Icons.layers_outlined;
      case ProjectStatus.inProgress:
        return Icons.play_arrow_rounded;
      case ProjectStatus.completed:
        return Icons.check_rounded;
      case ProjectStatus.archived:
        return Icons.archive_outlined;
    }
  }

  Color get color {
    switch (this) {
      case ProjectStatus.planning:
        return ObsidianColors.textPrimary;
      case ProjectStatus.inProgress:
        return ObsidianColors.sage;
      case ProjectStatus.completed:
        return ObsidianColors.sageBright;
      case ProjectStatus.archived:
        return ObsidianColors.textMuted;
    }
  }

  Color get badgeBg {
    switch (this) {
      case ProjectStatus.planning:
        return ObsidianColors.surfaceElevated;
      case ProjectStatus.inProgress:
        return ObsidianColors.sageTint;
      case ProjectStatus.completed:
        return ObsidianColors.sageTint;
      case ProjectStatus.archived:
        return ObsidianColors.surfaceSecondary;
    }
  }
}

enum ProjectPriority {
  low,
  medium,
  high;

  String get label {
    switch (this) {
      case ProjectPriority.low:
        return 'Low';
      case ProjectPriority.medium:
        return 'Medium';
      case ProjectPriority.high:
        return 'High';
    }
  }

  Color get color {
    switch (this) {
      case ProjectPriority.low:
        return ObsidianColors.sage;
      case ProjectPriority.medium:
        return ObsidianColors.amber;
      case ProjectPriority.high:
        return ObsidianColors.coral;
    }
  }
}

class ProjectAllocation {
  final String componentId;
  final int quantity;
  final String? note;

  const ProjectAllocation({
    required this.componentId,
    required this.quantity,
    this.note,
  });

  Map<String, dynamic> toJson() => {
        'componentId': componentId,
        'quantity': quantity,
        if (note != null) 'note': note,
      };

  factory ProjectAllocation.fromJson(Map<String, dynamic> json) =>
      ProjectAllocation(
        componentId: json['componentId'] as String,
        quantity: (json['quantity'] as num).toInt(),
        note: json['note'] as String?,
      );

  ProjectAllocation copyWith({
    String? componentId,
    int? quantity,
    Object? note = _unset,
  }) {
    return ProjectAllocation(
      componentId: componentId ?? this.componentId,
      quantity: quantity ?? this.quantity,
      note: identical(note, _unset) ? this.note : note as String?,
    );
  }
}

class HardwareProject {
  final String id;
  final String name;
  final String description;
  final String categoryIconKey;
  final String? heroAssetId;
  final ProjectStatus status;
  final ProjectPriority priority;
  final int completionPercent;
  final int healthScore;
  final DateTime? targetDate;
  final List<String> teamMembers;
  final List<ProjectAllocation> allocations;
  final DateTime createdAt;
  final DateTime updatedAt;

  const HardwareProject({
    required this.id,
    required this.name,
    required this.description,
    required this.categoryIconKey,
    this.heroAssetId,
    this.status = ProjectStatus.planning,
    this.priority = ProjectPriority.medium,
    this.completionPercent = 0,
    this.healthScore = 100,
    this.targetDate,
    this.teamMembers = const [],
    this.allocations = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  int get totalAllocatedQuantity =>
      allocations.fold(0, (sum, alloc) => sum + alloc.quantity);

  int get distinctPartTypesCount =>
      allocations.where((a) => a.quantity > 0).length;

  IconData get icon {
    switch (categoryIconKey.toLowerCase()) {
      case 'iot':
        return Icons.eco_outlined;
      case 'drone':
        return Icons.flight_takeoff_rounded;
      case 'gaming':
        return Icons.sports_esports_outlined;
      case 'robotics':
        return Icons.precision_manufacturing_outlined;
      case 'automation':
        return Icons.sensors_rounded;
      case 'wearable':
        return Icons.watch_outlined;
      case 'audio':
        return Icons.graphic_eq_rounded;
      default:
        return Icons.architecture_rounded;
    }
  }

  HardwareProject copyWith({
    String? id,
    String? name,
    String? description,
    String? categoryIconKey,
    Object? heroAssetId = _unset,
    ProjectStatus? status,
    ProjectPriority? priority,
    int? completionPercent,
    int? healthScore,
    Object? targetDate = _unset,
    List<String>? teamMembers,
    List<ProjectAllocation>? allocations,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return HardwareProject(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      categoryIconKey: categoryIconKey ?? this.categoryIconKey,
      heroAssetId: identical(heroAssetId, _unset)
          ? this.heroAssetId
          : heroAssetId as String?,
      status: status ?? this.status,
      priority: priority ?? this.priority,
      completionPercent: completionPercent ?? this.completionPercent,
      healthScore: healthScore ?? this.healthScore,
      targetDate: identical(targetDate, _unset)
          ? this.targetDate
          : targetDate as DateTime?,
      teamMembers: teamMembers ?? this.teamMembers,
      allocations: allocations ?? this.allocations,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'categoryIconKey': categoryIconKey,
      'heroAssetId': heroAssetId,
      'status': status.name,
      'priority': priority.name,
      'completionPercent': completionPercent,
      'healthScore': healthScore,
      'targetDate': targetDate?.toIso8601String(),
      'teamMembers': teamMembers,
      'allocations': allocations.map((e) => e.toJson()).toList(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory HardwareProject.fromJson(Map<String, dynamic> json) {
    ProjectStatus stat = ProjectStatus.planning;
    final statName = json['status'] as String?;
    if (statName != null) {
      for (final s in ProjectStatus.values) {
        if (s.name.toLowerCase() == statName.toLowerCase()) {
          stat = s;
          break;
        }
      }
    }

    ProjectPriority pri = ProjectPriority.medium;
    final priName = json['priority'] as String?;
    if (priName != null) {
      for (final p in ProjectPriority.values) {
        if (p.name.toLowerCase() == priName.toLowerCase()) {
          pri = p;
          break;
        }
      }
    }

    final membersRaw = json['teamMembers'];
    List<String> parsedMembers = [];
    if (membersRaw is List) {
      parsedMembers = membersRaw.map((e) => e.toString()).toList();
    }

    final allocsRaw = json['allocations'];
    List<ProjectAllocation> parsedAllocs = [];
    if (allocsRaw is List) {
      parsedAllocs = allocsRaw
          .whereType<Map<String, dynamic>>()
          .map((e) => ProjectAllocation.fromJson(e))
          .toList();
    }

    return HardwareProject(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      categoryIconKey: json['categoryIconKey'] as String? ?? 'iot',
      heroAssetId: json['heroAssetId'] as String?,
      status: stat,
      priority: pri,
      completionPercent: (json['completionPercent'] as num?)?.toInt() ?? 0,
      healthScore: (json['healthScore'] as num?)?.toInt() ?? 100,
      targetDate: json['targetDate'] != null
          ? DateTime.tryParse(json['targetDate'] as String)
          : null,
      teamMembers: parsedMembers,
      allocations: parsedAllocs,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
