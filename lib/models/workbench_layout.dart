import 'package:flutter/material.dart';

enum AnnotationType {
  stickyNote,
  warningSticker,
  testedBadge,
  generalNote;

  String get label {
    switch (this) {
      case AnnotationType.stickyNote:
        return 'Sticky Note';
      case AnnotationType.warningSticker:
        return 'Warning Sticker';
      case AnnotationType.testedBadge:
        return 'Test Badge';
      case AnnotationType.generalNote:
        return 'Workbench Note';
    }
  }
}

enum AnnotationAttachmentType {
  none,
  component,
  rack,
  project,
}

/// Persistent world-coordinate placement for a physical storage rack region.
class RackLayout {
  final String rackId;
  final String code;
  final String name;
  final double x;
  final double y;
  final int variant;
  final bool isPinned;

  const RackLayout({
    required this.rackId,
    required this.code,
    required this.name,
    required this.x,
    required this.y,
    this.variant = 0,
    this.isPinned = false,
  });

  Offset get position => Offset(x, y);

  RackLayout copyWith({
    String? rackId,
    String? code,
    String? name,
    double? x,
    double? y,
    int? variant,
    bool? isPinned,
  }) {
    return RackLayout(
      rackId: rackId ?? this.rackId,
      code: code ?? this.code,
      name: name ?? this.name,
      x: x ?? this.x,
      y: y ?? this.y,
      variant: variant ?? this.variant,
      isPinned: isPinned ?? this.isPinned,
    );
  }

  Map<String, dynamic> toJson() => {
        'rackId': rackId,
        'code': code,
        'name': name,
        'x': x,
        'y': y,
        'variant': variant,
        if (isPinned) 'isPinned': isPinned,
      };

  factory RackLayout.fromJson(Map<String, dynamic> json) => RackLayout(
        rackId: json['rackId'] as String,
        code: json['code'] as String? ?? 'Rack',
        name: json['name'] as String? ?? 'Storage',
        x: (json['x'] as num?)?.toDouble() ?? 40,
        y: (json['y'] as num?)?.toDouble() ?? 40,
        variant: (json['variant'] as num?)?.toInt() ?? 0,
        isPinned: json['isPinned'] as bool? ?? false,
      );
}

/// Persistent world-coordinate position of a project node on the Vault canvas.
class ProjectNodeLayout {
  final String projectId;
  final double x;
  final double y;
  final bool isPinned;

  const ProjectNodeLayout({
    required this.projectId,
    required this.x,
    required this.y,
    this.isPinned = false,
  });

  Offset get position => Offset(x, y);

  ProjectNodeLayout copyWith({double? x, double? y, bool? isPinned}) =>
      ProjectNodeLayout(
        projectId: projectId,
        x: x ?? this.x,
        y: y ?? this.y,
        isPinned: isPinned ?? this.isPinned,
      );

  Map<String, dynamic> toJson() => {
        'projectId': projectId,
        'x': x,
        'y': y,
        if (isPinned) 'isPinned': isPinned,
      };

  factory ProjectNodeLayout.fromJson(Map<String, dynamic> json) =>
      ProjectNodeLayout(
        projectId: json['projectId'] as String,
        x: (json['x'] as num?)?.toDouble() ?? 200,
        y: (json['y'] as num?)?.toDouble() ?? 420,
        isPinned: json['isPinned'] as bool? ?? false,
      );
}

/// Data-backed editable annotation placed on the Vault workbench canvas.
class WorkbenchAnnotation {
  final String id;
  final AnnotationType type;
  final String text;
  final double x;
  final double y;
  final double rotation;
  final AnnotationAttachmentType attachedType;
  final String? attachedId;

  const WorkbenchAnnotation({
    required this.id,
    required this.type,
    required this.text,
    required this.x,
    required this.y,
    this.rotation = 0,
    this.attachedType = AnnotationAttachmentType.none,
    this.attachedId,
  });

  Offset get position => Offset(x, y);

  WorkbenchAnnotation copyWith({
    AnnotationType? type,
    String? text,
    double? x,
    double? y,
    double? rotation,
    AnnotationAttachmentType? attachedType,
    String? attachedId,
  }) {
    return WorkbenchAnnotation(
      id: id,
      type: type ?? this.type,
      text: text ?? this.text,
      x: x ?? this.x,
      y: y ?? this.y,
      rotation: rotation ?? this.rotation,
      attachedType: attachedType ?? this.attachedType,
      attachedId: attachedId ?? this.attachedId,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'text': text,
        'x': x,
        'y': y,
        'rotation': rotation,
        'attachedType': attachedType.name,
        'attachedId': attachedId,
      };

  factory WorkbenchAnnotation.fromJson(Map<String, dynamic> json) {
    final typeName = json['type'] as String? ?? 'stickyNote';
    final type = AnnotationType.values.firstWhere(
      (e) => e.name == typeName,
      orElse: () => AnnotationType.stickyNote,
    );
    final attachName = json['attachedType'] as String? ?? 'none';
    final attach = AnnotationAttachmentType.values.firstWhere(
      (e) => e.name == attachName,
      orElse: () => AnnotationAttachmentType.none,
    );
    return WorkbenchAnnotation(
      id: json['id'] as String,
      type: type,
      text: json['text'] as String? ?? '',
      x: (json['x'] as num?)?.toDouble() ?? 100,
      y: (json['y'] as num?)?.toDouble() ?? 100,
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0,
      attachedType: attach,
      attachedId: json['attachedId'] as String?,
    );
  }
}

/// Recent barcode/QR/manual lookup record persisted locally.
class ScanHistoryEntry {
  final String code;
  final String? componentId;
  final bool isManual;
  final DateTime timestamp;

  const ScanHistoryEntry({
    required this.code,
    this.componentId,
    this.isManual = false,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'code': code,
        'componentId': componentId,
        'isManual': isManual,
        'timestamp': timestamp.toIso8601String(),
      };

  factory ScanHistoryEntry.fromJson(Map<String, dynamic> json) =>
      ScanHistoryEntry(
        code: json['code'] as String,
        componentId: json['componentId'] as String?,
        isManual: json['isManual'] as bool? ?? false,
        timestamp: json['timestamp'] != null
            ? DateTime.tryParse(json['timestamp'] as String) ?? DateTime.now()
            : DateTime.now(),
      );
}
