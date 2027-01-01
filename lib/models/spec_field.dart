/// Typed definition for an electronics technical specification key loaded
/// from `assets/catalogue/spec_dictionary.json`.
enum SpecValueType {
  text,
  integer,
  decimal,
  numberUnit,
  rangeUnit,
  singleSelect,
  multiSelect,
  boolean;

  static SpecValueType fromName(String raw) {
    return SpecValueType.values.firstWhere(
      (v) => v.name == raw,
      orElse: () => SpecValueType.text,
    );
  }
}

class SpecDefinition {
  final String id;
  final String label;
  final String group;
  final SpecValueType type;
  final List<String> units;
  final List<String> values;
  final List<String> aliases;
  final List<String> categories;

  const SpecDefinition({
    required this.id,
    required this.label,
    required this.group,
    required this.type,
    this.units = const [],
    this.values = const [],
    this.aliases = const [],
    this.categories = const [],
  });

  factory SpecDefinition.fromJson(Map<String, dynamic> json) {
    return SpecDefinition(
      id: json['id'] as String? ?? '',
      label: json['label'] as String? ?? '',
      group: json['group'] as String? ?? 'General',
      type: SpecValueType.fromName(json['type'] as String? ?? 'text'),
      units: (json['units'] as List? ?? []).map((e) => e.toString()).toList(),
      values: (json['values'] as List? ?? []).map((e) => e.toString()).toList(),
      aliases:
          (json['aliases'] as List? ?? []).map((e) => e.toString()).toList(),
      categories:
          (json['categories'] as List? ?? []).map((e) => e.toString()).toList(),
    );
  }

  bool recommendedFor(String categoryName) =>
      categories.any((c) => c.toLowerCase() == categoryName.toLowerCase());
}
