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

/// Strict, variant-safe resolver matching components to EloRack's unified
/// flat orthographic procedural illustration system (R03.2.7).
///
/// Legacy 3D WebP renders remain safely preserved on disk and attributed in
/// `assets/catalogue/hardware_catalogue.json`, but default presentation uses
/// crisp flat vector hardware silhouettes across every screen.
class FlatIllustrationMeta {
  final String kind;
  final String displayName;
  final ComponentCategory category;
  final String attribution;

  const FlatIllustrationMeta({
    required this.kind,
    required this.displayName,
    required this.category,
    this.attribution = 'Original EloRack flat vector artwork',
  });
}

class HardwareAssetResolver {
  HardwareAssetResolver._();

  /// Canonical catalog of all 24 active flat orthographic procedural hardware
  /// families rendered across EloRack (R03.2.7 / R03.3.4).
  static const List<FlatIllustrationMeta> flatFamilies = [
    FlatIllustrationMeta(kind: 'esp32_wroom', displayName: 'ESP32-WROOM-32D', category: ComponentCategory.microcontrollers),
    FlatIllustrationMeta(kind: 'esp32_devkit', displayName: 'ESP32 DevKit V1', category: ComponentCategory.microcontrollers),
    FlatIllustrationMeta(kind: 'arduino_uno', displayName: 'Arduino Uno R3', category: ComponentCategory.microcontrollers),
    FlatIllustrationMeta(kind: 'arduino_mega', displayName: 'Arduino Mega 2560', category: ComponentCategory.microcontrollers),
    FlatIllustrationMeta(kind: 'arduino_nano', displayName: 'Arduino Nano R3', category: ComponentCategory.microcontrollers),
    FlatIllustrationMeta(kind: 'rpi_pico', displayName: 'Raspberry Pi Pico', category: ComponentCategory.microcontrollers),
    FlatIllustrationMeta(kind: 'rpi_pico_w', displayName: 'Raspberry Pi Pico W', category: ComponentCategory.microcontrollers),
    FlatIllustrationMeta(kind: 'dht22', displayName: 'DHT22 / AM2302', category: ComponentCategory.sensors),
    FlatIllustrationMeta(kind: 'hc_sr04', displayName: 'HC-SR04 Ultrasonic', category: ComponentCategory.sensors),
    FlatIllustrationMeta(kind: 'sg90_servo', displayName: 'SG90 Micro Servo', category: ComponentCategory.actuators),
    FlatIllustrationMeta(kind: 'l298_driver', displayName: 'L298 Motor Driver', category: ComponentCategory.actuators),
    FlatIllustrationMeta(kind: 'relay_4ch', displayName: '4-Channel Relay', category: ComponentCategory.power),
    FlatIllustrationMeta(kind: 'power_module', displayName: 'Buck / Power Module', category: ComponentCategory.power),
    FlatIllustrationMeta(kind: 'w5500_ethernet', displayName: 'W5500 Ethernet', category: ComponentCategory.communication),
    FlatIllustrationMeta(kind: 'pn532_nfc', displayName: 'PN532 NFC Reader', category: ComponentCategory.communication),
    FlatIllustrationMeta(kind: 'oled_display', displayName: 'SSD1306 OLED Display', category: ComponentCategory.displays),
    FlatIllustrationMeta(kind: 'lcd_16x2', displayName: 'LCD 16×2 Display', category: ComponentCategory.displays),
    FlatIllustrationMeta(kind: 'ceramic_cap', displayName: 'Ceramic Capacitor', category: ComponentCategory.passives),
    FlatIllustrationMeta(kind: 'electrolytic_cap', displayName: 'Electrolytic Capacitor', category: ComponentCategory.passives),
    FlatIllustrationMeta(kind: 'resistor', displayName: 'Axial Resistor', category: ComponentCategory.passives),
    FlatIllustrationMeta(kind: 'diode', displayName: 'Axial Diode', category: ComponentCategory.passives),
    FlatIllustrationMeta(kind: 'led', displayName: '5mm LED', category: ComponentCategory.displays),
    FlatIllustrationMeta(kind: 'transistor_to92', displayName: 'TO-92 Transistor', category: ComponentCategory.passives),
    FlatIllustrationMeta(kind: 'jumper_wires', displayName: 'DuPont Jumper Wires', category: ComponentCategory.misc),
  ];

  /// Controls whether active UI prefers the unified flat procedural artwork.
  static bool useFlatProceduralByDefault = true;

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
    bool? preferFlatProcedural,
  }) {
    final registry = HardwareAssetRegistry.instance;
    final procSource = registry.findSourceById('elorack_procedural') ??
        registry.effectiveSources.last;
    final normName = _norm(name);
    final normSku = _norm(sku);
    final useFlat = preferFlatProcedural ?? useFlatProceduralByDefault;

    if (useFlat) {
      final flatKind = _matchFlatProceduralKind(
        assetId: assetId,
        normName: normName,
        normSku: normSku,
        category: category,
        tags: tags,
      );
      return ResolvedHardwareAsset(
        tier: AssetRepresentationType.procedural,
        source: procSource,
        proceduralKind: flatKind,
      );
    }

    // Legacy raster resolution path (kept intact for backwards compatibility)
    final entries = registry.effectiveAssets;
    if (assetId != null && assetId.isNotEmpty) {
      final exact = registry.findById(assetId);
      if (exact != null) return _wrap(exact, registry);
    }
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

    return ResolvedHardwareAsset(
      tier: AssetRepresentationType.procedural,
      source: procSource,
      proceduralKind: _matchFlatProceduralKind(
        assetId: assetId,
        normName: normName,
        normSku: normSku,
        category: category,
        tags: tags,
      ),
    );
  }

  static String _matchFlatProceduralKind({
    String? assetId,
    required String normName,
    required String normSku,
    required ComponentCategory category,
    required List<String> tags,
  }) {
    final tagSet = tags.map((t) => t.toLowerCase()).toSet();

    // 1. Specific exact hardware silhouettes
    if (normName.contains('pn532') || normSku.contains('pn532')) {
      return 'pn532_nfc';
    }
    if (normName.contains('l298') || normSku.contains('l298')) {
      return 'l298_driver';
    }
    if (normName.contains('w5500') || normSku.contains('w5500') || assetId == 'w5500_ethernet') {
      return 'w5500_ethernet';
    }
    if (normName.contains('relay') || normSku.contains('rly') || assetId == 'relay_4ch') {
      return 'relay_4ch';
    }
    if (normName.contains('sg90') || normName.contains('servo') || assetId == 'sg90_servo') {
      return 'sg90_servo';
    }
    if (normName.contains('hc-sr04') || normName.contains('hcsr04') || normName.contains('ultrasonic') || assetId == 'hc_sr04') {
      return 'hc_sr04';
    }
    if (normName.contains('dht22') || normName.contains('dht11') || normName.contains('am2302') || assetId == 'dht22_sensor') {
      return 'dht22';
    }
    if ((normName.contains('arduino') && normName.contains('mega')) ||
        normName.contains('mega 2560') ||
        normName.contains('mega2560')) {
      return 'arduino_mega';
    }
    if ((normName.contains('arduino') && normName.contains('nano')) ||
        normSku.contains('nano') ||
        assetId == 'arduino_nano_r3') {
      return 'arduino_nano';
    }
    if ((normName.contains('arduino') && normName.contains('uno')) ||
        (normName.contains('ardiuno') && normName.contains('r3')) ||
        RegExp(r'\buno\s*r[234]\b').hasMatch(normName)) {
      return 'arduino_uno';
    }
    if (normName.contains('pico w') ||
        normName.contains('pico-w') ||
        normName.contains('pico 2 w')) {
      return 'rpi_pico_w';
    }
    if (normName.contains('pico') || normName.contains('rp2040')) {
      return 'rpi_pico';
    }
    if (normName.contains('esp32') &&
        (normName.contains('devkit') || normName.contains('nodemcu'))) {
      return 'esp32_devkit';
    }
    if (normName.contains('esp32') ||
        normName.contains('wroom') ||
        assetId == 'esp32_wroom_32d') {
      return 'esp32_wroom';
    }
    if (normName.contains('oled') ||
        normName.contains('ssd1306') ||
        normName.contains('sh1106') ||
        normName.contains('128o064') ||
        normName.contains('128x64')) {
      return 'oled_display';
    }
    if (normName.contains('lcd') || normName.contains('16x2') || normName.contains('hd44780')) {
      return 'lcd_16x2';
    }
    if (normName.contains('electrolytic') || RegExp(r'\belec.*cap').hasMatch(normName)) {
      return 'electrolytic_cap';
    }
    if (normName.contains('ceramic') && normName.contains('cap')) {
      return 'ceramic_cap';
    }
    if (normName.contains('capacitor') || tagSet.contains('capacitor')) {
      return 'ceramic_cap';
    }
    if (normName.contains('resistor') || tagSet.contains('resistor')) {
      return 'resistor';
    }
    if (normName.contains('diode') || normName.contains('1n400') || normName.contains('1n4148')) {
      return 'diode';
    }
    if (RegExp(r'\bled\b').hasMatch(normName) || tagSet.contains('led')) {
      return 'led';
    }
    if (normName.contains('transistor') || normName.contains('2n2222') || normName.contains('bc547') || normName.contains('mosfet')) {
      return 'transistor_to92';
    }
    if (normName.contains('jumper') || normName.contains('dupont') || normName.contains('breadboard wire')) {
      return 'jumper_wires';
    }
    if (normName.contains('buck') || normName.contains('boost') || normName.contains('lm2596') || normName.contains('ams1117') || normName.contains('regulator')) {
      return 'power_module';
    }
    if (tagSet.contains('dip') || tagSet.contains('dip-8') || normName.contains('ne555') || normName.contains('lm358')) {
      return 'dip_ic';
    }

    // 2. Category-specific flat hardware-family fallbacks
    return switch (category) {
      ComponentCategory.microcontrollers => 'mcu_board',
      ComponentCategory.sensors => 'sensor_module',
      ComponentCategory.actuators => 'sg90_servo',
      ComponentCategory.communication => 'rf_module',
      ComponentCategory.power => 'power_module',
      ComponentCategory.displays => 'oled_display',
      ComponentCategory.passives => 'resistor',
      ComponentCategory.misc => 'dip_ic',
    };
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
