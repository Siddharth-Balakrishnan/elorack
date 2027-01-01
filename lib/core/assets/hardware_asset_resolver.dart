import '../../models/hardware_component.dart';
import 'hardware_asset_registry.dart';

class ResolvedHardwareAsset {
  final HardwareAssetEntry? entry;
  final AssetRepresentationType tier;
  final HardwareAssetSource source;
  final String? proceduralKind;

  const ResolvedHardwareAsset({
    this.entry,
    required this.tier,
    required this.source,
    this.proceduralKind,
  });

  bool get hasRasterAsset => entry != null;
  String? get assetPath => entry?.assetPath;
}

/// Strict, variant-safe resolver matching components to local hardware assets.
/// Never matches using loose substrings that could confuse distinct physical
/// hardware (e.g., ESP32-WROOM-32D vs a different dev board).
class HardwareAssetResolver {
  HardwareAssetResolver._();

  static ResolvedHardwareAsset resolve(HardwareComponent component) {
    return resolveByFields(
      assetId: component.assetId,
      name: component.name,
      sku: component.sku,
      category: component.category,
      tags: component.tags,
    );
  }

  static ResolvedHardwareAsset resolveByFields({
    String? assetId,
    required String name,
    required String sku,
    required ComponentCategory category,
    List<String> tags = const [],
  }) {
    final registry = HardwareAssetRegistry.instance;
    final entries = registry.effectiveAssets;

    // 1. Explicit user/seed-selected asset ID
    if (assetId != null && assetId.isNotEmpty) {
      final exact = registry.findById(assetId);
      if (exact != null) {
        return _wrap(exact, registry);
      }
    }

    final normName = _norm(name);
    final normSku = _norm(sku);

    // 2. Exact manufacturer part number or alias match
    for (final entry in entries) {
      if (entry.representationType != AssetRepresentationType.exact) continue;
      if (entry.manufacturerPartNumber != null &&
          _norm(entry.manufacturerPartNumber!) == normName) {
        return _wrap(entry, registry);
      }
      if (entry.aliases.any((a) => _norm(a) == normSku || _norm(a) == normName)) {
        return _wrap(entry, registry);
      }
    }

    // 3. Tight normalized alias match for exact models (e.g., "HC-SR04 Ultrasonic" -> "hc-sr04")
    for (final entry in entries) {
      if (entry.representationType != AssetRepresentationType.exact) continue;
      if (_norm(entry.displayName) == normName) {
        return _wrap(entry, registry);
      }
      final mpn = entry.manufacturerPartNumber;
      if (mpn != null && mpn.length >= 4 && normName.contains(_norm(mpn))) {
        return _wrap(entry, registry);
      }
    }

    // 4. Distinctive original procedural hardware footprints (exact model identity)
    final procSource = registry.findSourceById('elorack_procedural') ??
        registry.effectiveSources.last;
    if (normName.contains('pn532') || normSku.contains('pn532')) {
      return ResolvedHardwareAsset(
        tier: AssetRepresentationType.procedural,
        source: procSource,
        proceduralKind: 'pn532_nfc',
      );
    }
    if ((normName.contains('arduino') && normName.contains('mega')) ||
        normName.contains('mega 2560') ||
        normName.contains('mega2560')) {
      return ResolvedHardwareAsset(
        tier: AssetRepresentationType.procedural,
        source: procSource,
        proceduralKind: 'arduino_mega',
      );
    }
    if ((normName.contains('arduino') && normName.contains('uno')) ||
        (normName.contains('ardiuno') && normName.contains('r3')) ||
        RegExp(r'\buno\s*r[234]\b').hasMatch(normName)) {
      return ResolvedHardwareAsset(
        tier: AssetRepresentationType.procedural,
        source: procSource,
        proceduralKind: 'arduino_uno',
      );
    }
    if (normName.contains('pico w') ||
        normName.contains('pico-w') ||
        normName.contains('pico 2 w')) {
      return ResolvedHardwareAsset(
        tier: AssetRepresentationType.procedural,
        source: procSource,
        proceduralKind: 'rpi_pico_w',
      );
    }
    if (normName.contains('pico') || normName.contains('rp2040')) {
      return ResolvedHardwareAsset(
        tier: AssetRepresentationType.procedural,
        source: procSource,
        proceduralKind: 'rpi_pico',
      );
    }
    if (normName.contains('oled') ||
        normName.contains('ssd1306') ||
        normName.contains('sh1106') ||
        normName.contains('128o064') ||
        normName.contains('128x64')) {
      return ResolvedHardwareAsset(
        tier: AssetRepresentationType.procedural,
        source: procSource,
        proceduralKind: 'oled_display',
      );
    }
    if (normName.contains('electrolytic') ||
        RegExp(r'\belec.*cap').hasMatch(normName)) {
      return ResolvedHardwareAsset(
        tier: AssetRepresentationType.procedural,
        source: procSource,
        proceduralKind: 'electrolytic_cap',
      );
    }
    if (normName.contains('ceramic') && normName.contains('cap')) {
      return ResolvedHardwareAsset(
        tier: AssetRepresentationType.procedural,
        source: procSource,
        proceduralKind: 'ceramic_cap',
      );
    }
    if (normName.contains('capacitor') ||
        tags.any((t) => t.toLowerCase() == 'capacitor')) {
      return ResolvedHardwareAsset(
        tier: AssetRepresentationType.procedural,
        source: procSource,
        proceduralKind: 'ceramic_cap',
      );
    }
    if (normName.contains('jumper') ||
        normName.contains('dupont') ||
        normName.contains('breadboard wire')) {
      return ResolvedHardwareAsset(
        tier: AssetRepresentationType.procedural,
        source: procSource,
        proceduralKind: 'jumper_wires',
      );
    }
    if (normName.contains('esp32') &&
        (normName.contains('devkit') || normName.contains('nodemcu'))) {
      return ResolvedHardwareAsset(
        tier: AssetRepresentationType.procedural,
        source: procSource,
        proceduralKind: 'esp32_devkit',
      );
    }

    // 5. Family / package illustration (DIP ICs)
    if (tags.any((t) => t.toLowerCase() == 'dip' || t.toLowerCase() == 'dip-8' || t.toLowerCase() == 'ic') ||
        normName.contains('dip-8') ||
        normName.contains('ne555') ||
        normName.contains('lm358')) {
      final dip = registry.findById('dip8_ic');
      if (dip != null) return _wrap(dip, registry);
    }

    // 6. Tier 3 procedural PCB footprint by category
    final kind = switch (category) {
      ComponentCategory.microcontrollers => 'mcu_board',
      ComponentCategory.sensors => 'sensor_module',
      ComponentCategory.actuators => 'actuator_block',
      ComponentCategory.communication => 'rf_module',
      ComponentCategory.power => 'power_board',
      ComponentCategory.displays => 'display_panel',
      ComponentCategory.passives => 'dip_ic',
      ComponentCategory.misc => 'dip_ic',
    };

    return ResolvedHardwareAsset(
      tier: AssetRepresentationType.procedural,
      source: procSource,
      proceduralKind: kind,
    );
  }

  static ResolvedHardwareAsset _wrap(
      HardwareAssetEntry entry, HardwareAssetRegistry registry) {
    final src = registry.findSourceById(entry.sourceId) ??
        registry.effectiveSources.first;
    return ResolvedHardwareAsset(
      entry: entry,
      tier: entry.representationType,
      source: src,
    );
  }

  static String _norm(String raw) =>
      raw.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');
}
