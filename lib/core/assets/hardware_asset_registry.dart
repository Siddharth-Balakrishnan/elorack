import 'dart:convert';
import 'package:flutter/services.dart';

enum AssetRepresentationType {
  exact,
  family,
  procedural,
  categoryFallback,
}

class HardwareAssetSource {
  final String id;
  final String name;
  final String author;
  final String description;
  final String repositoryUrl;
  final String licenseId;
  final String? licenseExtra;
  final String? licenseNotes;
  final String? representativeAssetId;
  final bool isPlanned;

  const HardwareAssetSource({
    required this.id,
    required this.name,
    required this.author,
    required this.description,
    required this.repositoryUrl,
    required this.licenseId,
    this.licenseExtra,
    this.licenseNotes,
    this.representativeAssetId,
    this.isPlanned = false,
  });

  factory HardwareAssetSource.fromJson(Map<String, dynamic> json,
      {bool isPlanned = false}) {
    return HardwareAssetSource(
      id: json['id'] as String,
      name: json['name'] as String,
      author: json['author'] as String? ?? 'Unknown',
      description: json['description'] as String? ?? '',
      repositoryUrl: json['repositoryUrl'] as String? ?? '',
      licenseId: json['licenseId'] as String? ?? 'Unspecified',
      licenseExtra: json['licenseExtra'] as String?,
      licenseNotes: json['licenseNotes'] as String?,
      representativeAssetId: json['representativeAssetId'] as String?,
      isPlanned: isPlanned,
    );
  }
}

class HardwareAssetEntry {
  final String id;
  final String displayName;
  final List<String> aliases;
  final String? manufacturerPartNumber;
  final String category;
  final AssetRepresentationType representationType;
  final String assetPath;
  final String sourceId;
  final String licenseId;
  final String verificationStatus;
  final String? modifications;

  const HardwareAssetEntry({
    required this.id,
    required this.displayName,
    this.aliases = const [],
    this.manufacturerPartNumber,
    required this.category,
    required this.representationType,
    required this.assetPath,
    required this.sourceId,
    required this.licenseId,
    this.verificationStatus = 'bundled_local',
    this.modifications,
  });

  factory HardwareAssetEntry.fromJson(Map<String, dynamic> json) {
    final repStr = (json['representationType'] as String? ?? 'exact').toLowerCase();
    final rep = switch (repStr) {
      'family' => AssetRepresentationType.family,
      'procedural' => AssetRepresentationType.procedural,
      _ => AssetRepresentationType.exact,
    };

    return HardwareAssetEntry(
      id: json['id'] as String,
      displayName: json['displayName'] as String,
      aliases: (json['aliases'] as List?)
              ?.map((e) => e.toString().toLowerCase())
              .toList() ??
          const [],
      manufacturerPartNumber: json['manufacturerPartNumber'] as String?,
      category: (json['category'] as String? ?? 'misc').toLowerCase(),
      representationType: rep,
      assetPath: json['assetPath'] as String,
      sourceId: json['sourceId'] as String? ?? 'elorack_studio_original',
      licenseId: json['licenseId'] as String? ?? 'EloRack-Original',
      verificationStatus:
          json['verificationStatus'] as String? ?? 'bundled_local',
      modifications: json['modifications'] as String?,
    );
  }
}

/// Offline registry of validated local hardware illustrations and provenance.
class HardwareAssetRegistry {
  HardwareAssetRegistry._();

  static final HardwareAssetRegistry instance = HardwareAssetRegistry._();

  bool _loaded = false;
  List<HardwareAssetEntry> _assets = const [];
  List<HardwareAssetSource> _sources = const [];
  List<HardwareAssetSource> _plannedSources = const [];

  bool get isLoaded => _loaded;
  List<HardwareAssetEntry> get assets => _assets;
  List<HardwareAssetSource> get sources => _sources;
  List<HardwareAssetSource> get plannedSources => _plannedSources;

  int get bundledAssetCount => _assets.length;

  /// Loads the bundled catalogue synchronously-friendly at app startup.
  Future<void> ensureLoaded() async {
    if (_loaded) return;
    try {
      final raw =
          await rootBundle.loadString('assets/catalogue/hardware_catalogue.json');
      loadFromJsonString(raw);
    } catch (_) {
      // Fallback to built-in minimal list if rootBundle isn't initialized in unit tests
      _assets = _defaultEntries;
      _sources = _defaultSources;
      _loaded = true;
    }
  }

  void loadFromJsonString(String raw) {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    _sources = (decoded['sources'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map((m) => HardwareAssetSource.fromJson(m))
        .toList();
    _plannedSources = (decoded['plannedSources'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map((m) => HardwareAssetSource.fromJson(m, isPlanned: true))
        .toList();
    _assets = (decoded['assets'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map((m) => HardwareAssetEntry.fromJson(m))
        .toList();
    _loaded = true;
  }

  /// Synchronously ensures default built-in entries exist for fast widget tests.
  List<HardwareAssetEntry> get effectiveAssets =>
      _assets.isNotEmpty ? _assets : _defaultEntries;

  List<HardwareAssetSource> get effectiveSources =>
      _sources.isNotEmpty ? _sources : _defaultSources;

  HardwareAssetEntry? findById(String id) {
    for (final a in effectiveAssets) {
      if (a.id == id) return a;
    }
    return null;
  }

  HardwareAssetSource? findSourceById(String id) {
    for (final s in effectiveSources) {
      if (s.id == id) return s;
    }
    for (final s in _plannedSources) {
      if (s.id == id) return s;
    }
    return null;
  }

  static const List<HardwareAssetSource> _defaultSources = [
    HardwareAssetSource(
      id: 'elorack_studio_original',
      name: 'EloRack Studio Renders',
      author: 'EloRack (generated original studio artwork)',
      description:
          'Original 3D-style hardware illustrations bundled locally for EloRack Obsidian Studio.',
      repositoryUrl: 'https://github.com/Siddharth-Balakrishnan/elorack',
      licenseId: 'EloRack-Original',
      licenseNotes: 'Bundled locally offline with EloRack.',
    ),
    HardwareAssetSource(
      id: 'elorack_procedural',
      name: 'EloRack Procedural Footprints',
      author: 'EloRack contributors',
      description: 'Vector PCB/IC package footprints rendered via CustomPainter.',
      repositoryUrl: 'https://github.com/Siddharth-Balakrishnan/elorack',
      licenseId: 'MIT',
    ),
  ];

  static const List<HardwareAssetEntry> _defaultEntries = [
    HardwareAssetEntry(
      id: 'esp32_wroom_32d',
      displayName: 'ESP32-WROOM-32D',
      aliases: ['esp32-wroom-32d', 'mcu-esp32-32d', 'esp32 wroom 32d'],
      manufacturerPartNumber: 'ESP32-WROOM-32D',
      category: 'microcontrollers',
      representationType: AssetRepresentationType.exact,
      assetPath: 'assets/hardware/esp32_wroom_32d.webp',
      sourceId: 'elorack_studio_original',
      licenseId: 'EloRack-Original',
    ),
    HardwareAssetEntry(
      id: 'arduino_nano_r3',
      displayName: 'Arduino Nano R3',
      aliases: ['arduino nano r3', 'arduino nano', 'mcu-nano-r3', 'a000005'],
      manufacturerPartNumber: 'A000005',
      category: 'microcontrollers',
      representationType: AssetRepresentationType.exact,
      assetPath: 'assets/hardware/arduino_nano_r3.webp',
      sourceId: 'elorack_studio_original',
      licenseId: 'EloRack-Original',
    ),
    HardwareAssetEntry(
      id: 'dht22_sensor',
      displayName: 'DHT22 / AM2302',
      aliases: ['dht22', 'am2302', 'dht22 / am2302', 'sen-dht22-am', 'sen-dht22'],
      manufacturerPartNumber: 'AM2302',
      category: 'sensors',
      representationType: AssetRepresentationType.exact,
      assetPath: 'assets/hardware/dht22_sensor.webp',
      sourceId: 'elorack_studio_original',
      licenseId: 'EloRack-Original',
    ),
    HardwareAssetEntry(
      id: 'hc_sr04',
      displayName: 'HC-SR04 Ultrasonic',
      aliases: ['hc-sr04', 'hc-sr04 ultrasonic', 'sen-hc-sr04', 'sen-hcsr04'],
      manufacturerPartNumber: 'HC-SR04',
      category: 'sensors',
      representationType: AssetRepresentationType.exact,
      assetPath: 'assets/hardware/hc_sr04.webp',
      sourceId: 'elorack_studio_original',
      licenseId: 'EloRack-Original',
    ),
    HardwareAssetEntry(
      id: 'sg90_servo',
      displayName: 'SG90 Micro Servo',
      aliases: ['sg90', 'sg90 micro servo', 'act-sg90-9g', 'act-sg90'],
      manufacturerPartNumber: 'SG90',
      category: 'actuators',
      representationType: AssetRepresentationType.exact,
      assetPath: 'assets/hardware/sg90_servo.webp',
      sourceId: 'elorack_studio_original',
      licenseId: 'EloRack-Original',
    ),
    HardwareAssetEntry(
      id: 'w5500_ethernet',
      displayName: 'W5500 Ethernet Module',
      aliases: ['w5500', 'w5500 ethernet module', 'com-w5500-spi', 'net-w5500'],
      manufacturerPartNumber: 'W5500',
      category: 'communication',
      representationType: AssetRepresentationType.exact,
      assetPath: 'assets/hardware/w5500_ethernet.webp',
      sourceId: 'elorack_studio_original',
      licenseId: 'EloRack-Original',
    ),
    HardwareAssetEntry(
      id: 'relay_4ch',
      displayName: '4-Channel Relay Board',
      aliases: ['4-channel relay board', '4ch relay', 'pwr-rly-4ch'],
      manufacturerPartNumber: 'SRD-05VDC-4CH',
      category: 'power',
      representationType: AssetRepresentationType.exact,
      assetPath: 'assets/hardware/relay_4ch.webp',
      sourceId: 'elorack_studio_original',
      licenseId: 'EloRack-Original',
    ),
    HardwareAssetEntry(
      id: 'dip8_ic',
      displayName: 'DIP-8 IC Package',
      aliases: ['dip-8', 'dip8', 'ne555', 'lm358'],
      category: 'misc',
      representationType: AssetRepresentationType.family,
      assetPath: 'assets/hardware/dip8_ic.webp',
      sourceId: 'elorack_studio_original',
      licenseId: 'EloRack-Original',
    ),
  ];
}
