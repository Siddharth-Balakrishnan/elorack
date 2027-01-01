import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elorack/app/theme.dart';
import 'package:elorack/core/assets/hardware_asset_registry.dart';
import 'package:elorack/core/assets/hardware_illustration.dart';
import 'package:elorack/core/theme/obsidian_colors.dart';
import 'package:elorack/core/theme/obsidian_typography.dart';
import 'package:elorack/core/widgets/studio_background.dart';
import 'package:elorack/core/widgets/studio_feedback.dart';
import 'package:elorack/core/widgets/studio_selectors.dart';
import 'package:elorack/features/vault/vault_screen.dart';
import 'package:elorack/models/hardware_component.dart';
import 'package:elorack/providers/catalogue_provider.dart';
import 'package:elorack/providers/inventory_provider.dart';
import 'package:elorack/providers/procurement_provider.dart';
import 'package:elorack/providers/project_provider.dart';
import 'package:elorack/providers/settings_provider.dart';
import 'package:elorack/providers/workbench_provider.dart';
import 'package:elorack/screens/settings/settings_screen.dart';
import 'package:elorack/screens/vault/component_details_screen.dart';
import 'package:elorack/services/local_storage_service.dart';
import 'package:elorack/services/seed_data.dart';
import 'package:elorack/services/spec_dictionary_service.dart';
import 'package:elorack/widgets/rack_management_sheet.dart';

Future<void> _loadFonts() async {
  Future<void> loadFamily(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final p in paths) {
      final bytes = await File(p).readAsBytes();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  await loadFamily('Inter', [
    'assets/fonts/Inter-Regular.ttf',
    'assets/fonts/Inter-Medium.ttf',
    'assets/fonts/Inter-SemiBold.ttf',
    'assets/fonts/Inter-Bold.ttf',
  ]);
  await loadFamily('JetBrainsMono', [
    'assets/fonts/JetBrainsMono-Regular.ttf',
    'assets/fonts/JetBrainsMono-Medium.ttf',
    'assets/fonts/JetBrainsMono-Bold.ttf',
  ]);
  await loadFamily('Caveat', [
    'assets/fonts/Caveat-Regular.ttf',
    'assets/fonts/Caveat-Bold.ttf',
  ]);

  final sdkRoot = await Process.run('which', ['flutter']);
  final flutterBin = (sdkRoot.stdout as String).trim();
  if (flutterBin.isNotEmpty) {
    final realBin = await File(flutterBin).resolveSymbolicLinks();
    final sdkDir = File(realBin).parent.parent.path;
    final iconsFile = File(
      '$sdkDir/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (iconsFile.existsSync()) {
      final bytes = await iconsFile.readAsBytes();
      final iconLoader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await iconLoader.load();
    }
  }
}

Future<(
  InventoryProvider,
  ProjectProvider,
  SettingsProvider,
  WorkbenchProvider,
  ProcurementProvider,
  CatalogueProvider,
)> _makeState() async {
  SharedPreferences.setMockInitialValues({});
  final storage = await LocalStorageService.init();
  final inv = InventoryProvider(storage);
  final proj = ProjectProvider(storage);
  final settings = SettingsProvider(storage);
  final wb = WorkbenchProvider(storage);
  final proc = ProcurementProvider(storage);
  final cat = CatalogueProvider(storage);
  return (inv, proj, settings, wb, proc, cat);
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
    await HardwareAssetRegistry.instance.ensureLoaded();
    await SpecDictionaryService.instance.ensureLoaded();
    Directory('artifacts/obsidian-studio/r03_2').createSync(recursive: true);
  });

  Future<void> snap({
    required WidgetTester tester,
    required Widget screen,
    required String path,
    required InventoryProvider inv,
    required ProjectProvider proj,
    required SettingsProvider settings,
    required WorkbenchProvider wb,
    required ProcurementProvider proc,
    required CatalogueProvider cat,
    Future<void> Function(WidgetTester)? after,
    Size physicalSize = const Size(780, 1688),
  }) async {
    tester.view.devicePixelRatio = 2.0;
    tester.view.physicalSize = physicalSize;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: inv),
          ChangeNotifierProvider.value(value: proj),
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: wb),
          ChangeNotifierProvider.value(value: proc),
          ChangeNotifierProvider.value(value: cat),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.obsidianTheme,
          home: Scaffold(
            backgroundColor: ObsidianColors.canvas,
            body: screen,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump(const Duration(milliseconds: 220));
    if (after != null) {
      await after(tester);
      await tester.pump(const Duration(milliseconds: 250));
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../artifacts/obsidian-studio/r03_2/$path'),
    );
  }

  testWidgets('R03.2: Vault with Unified Flat Hardware Illustrations', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    await snap(
      tester: t,
      screen: const VaultScreen(),
      path: 'vault-flat-illustrations.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
      after: (tester) async {
        await tester.tap(find.byIcon(Icons.center_focus_strong_rounded));
        await tester.pump(const Duration(milliseconds: 450));
      },
    );
  });

  testWidgets('R03.2: Complete 24-Family Flat Hardware Contact Sheet', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    final samples = [
      ('ESP32-WROOM', ComponentCategory.microcontrollers),
      ('ESP32 DevKit', ComponentCategory.microcontrollers),
      ('Arduino Uno R3', ComponentCategory.microcontrollers),
      ('Arduino Mega 2560', ComponentCategory.microcontrollers),
      ('Arduino Nano R3', ComponentCategory.microcontrollers),
      ('Raspberry Pi Pico', ComponentCategory.microcontrollers),
      ('Raspberry Pi Pico W', ComponentCategory.microcontrollers),
      ('DHT22 Sensor', ComponentCategory.sensors),
      ('HC-SR04 Ultrasonic', ComponentCategory.sensors),
      ('SG90 Micro Servo', ComponentCategory.actuators),
      ('4-Channel Relay', ComponentCategory.power),
      ('W5500 Ethernet', ComponentCategory.communication),
      ('PN532 NFC Reader', ComponentCategory.communication),
      ('L298P Driver', ComponentCategory.actuators),
      ('SSD1306 OLED', ComponentCategory.displays),
      ('LCD 16x2', ComponentCategory.displays),
      ('Ceramic Cap', ComponentCategory.passives),
      ('Electrolytic Cap', ComponentCategory.passives),
      ('10k Resistor', ComponentCategory.passives),
      ('1N4007 Diode', ComponentCategory.passives),
      ('5mm LED', ComponentCategory.displays),
      ('BC547 Transistor', ComponentCategory.passives),
      ('Jumper Wires', ComponentCategory.misc),
      ('LM2596 Buck', ComponentCategory.power),
    ];
    await snap(
      tester: t,
      physicalSize: const Size(860, 2100),
      screen: StudioBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Flat Hardware Illustrations',
                  style: ObsidianTypography.sans(fontSize: 22, fontWeight: FontWeight.w700),
                ),
                Text(
                  '24 unified orthographic procedural templates (offline)',
                  style: ObsidianTypography.mono(fontSize: 10.5, color: ObsidianColors.textMuted),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: GridView.count(
                    crossAxisCount: 3,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 0.96,
                    children: samples.map((s) {
                      final comp = HardwareComponent(
                        id: s.$1,
                        name: s.$1,
                        sku: 'DEMO',
                        subtitle: '',
                        category: s.$2,
                        totalQuantity: 1,
                        physicalLocation: 'Bin A1',
                        createdAt: DateTime(2027),
                        updatedAt: DateTime(2027),
                      );
                      return Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: ObsidianColors.surfacePrimary,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: ObsidianColors.outlineSubtle),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            HardwareIllustration(component: comp, size: 54),
                            const SizedBox(height: 5),
                            Text(
                              s.$1,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: ObsidianTypography.sans(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      path: 'hardware-contact-sheet.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03.2: Component Details Dedicated Storage Rack Selector', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    await snap(
      tester: t,
      screen: const ComponentDetailsScreen(componentId: SeedData.esp32Id),
      path: 'component-details-rack-selector.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03.2: Six Unique Racks Management Sheet', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    await wb.createRack(code: 'Rack E', name: 'Displays');
    await wb.createRack(code: 'Rack F', name: 'Misc & Passives');
    await snap(
      tester: t,
      screen: const Align(
        alignment: Alignment.bottomCenter,
        child: RackManagementSheet(),
      ),
      path: 'six-unique-racks.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03.2: Synced Profile Avatar in Settings', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    await settings.setAvatarVariant(1);
    await snap(
      tester: t,
      screen: const SettingsScreen(),
      path: 'settings-avatar-synced.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03.2: Scan Image Source Sheet (Photo Gallery vs Files)', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    await snap(
      tester: t,
      screen: const Align(
        alignment: Alignment.bottomCenter,
        child: StudioSelectSheet<String>(
          title: 'Scan from Image',
          subtitle: 'Decoded 100% offline on your device',
          searchable: false,
          options: [
            StudioOption(
              value: 'gallery',
              label: 'Photo Gallery',
              subtitle: 'Choose an image from device photos',
              icon: Icons.photo_library_outlined,
              color: ObsidianColors.sage,
            ),
            StudioOption(
              value: 'files',
              label: 'Files',
              subtitle: 'Browse local image files & downloads',
              icon: Icons.folder_open_rounded,
              color: ObsidianColors.sand,
            ),
          ],
        ),
      ),
      path: 'scan-source-sheet.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03.2: Organic Workbench Sticker Notifications', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    await snap(
      tester: t,
      screen: StudioBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                StudioFeedbackBanner(
                  kind: StudioFeedbackKind.success,
                  message: 'Moved ESP32-WROOM-32D to Rack E.',
                  actionLabel: 'Undo',
                ),
                SizedBox(height: 14),
                StudioFeedbackBanner(
                  kind: StudioFeedbackKind.info,
                  message: 'Workbench auto-arranged cleanly.',
                ),
                SizedBox(height: 14),
                StudioFeedbackBanner(
                  kind: StudioFeedbackKind.warning,
                  message: 'No barcode detected in the selected image.',
                ),
                SizedBox(height: 14),
                StudioFeedbackBanner(
                  kind: StudioFeedbackKind.error,
                  message: 'Rack identifier "Rack E" is already in use.',
                ),
              ],
            ),
          ),
        ),
      ),
      path: 'organic-notifications.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });
}
