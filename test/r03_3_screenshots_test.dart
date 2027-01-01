import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elorack/app/theme.dart';
import 'package:elorack/core/assets/hardware_asset_registry.dart';
import 'package:elorack/core/theme/obsidian_colors.dart';
import 'package:elorack/core/widgets/studio_feedback.dart';
import 'package:elorack/core/widgets/studio_navigation.dart';
import 'package:elorack/features/vault/vault_screen.dart';
import 'package:elorack/models/catalogue_entry.dart';
import 'package:elorack/models/hardware_component.dart';
import 'package:elorack/providers/catalogue_provider.dart';
import 'package:elorack/providers/inventory_provider.dart';
import 'package:elorack/providers/procurement_provider.dart';
import 'package:elorack/providers/project_provider.dart';
import 'package:elorack/providers/settings_provider.dart';
import 'package:elorack/providers/workbench_provider.dart';
import 'package:elorack/screens/settings/asset_library_screen.dart';
import 'package:elorack/screens/settings/settings_screen.dart';
import 'package:elorack/screens/vault/component_details_screen.dart';
import 'package:elorack/screens/vault/inventory_list_screen.dart';
import 'package:elorack/services/local_storage_service.dart';
import 'package:elorack/services/spec_dictionary_service.dart';
import 'package:elorack/widgets/catalogue_metadata_sheet.dart';
import 'package:elorack/widgets/location_editor_sheet.dart';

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
    Directory('artifacts/obsidian-studio/r03_3').createSync(recursive: true);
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
    Widget? bottomNav,
    Future<void> Function(WidgetTester)? after,
  }) async {
    tester.view.devicePixelRatio = 2.0;
    tester.view.physicalSize = const Size(780, 1688);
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
            extendBody: bottomNav != null,
            body: screen,
            bottomNavigationBar: bottomNav,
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
      matchesGoldenFile('../artifacts/obsidian-studio/r03_3/$path'),
    );
  }

  testWidgets('R03.3: Dedicated Location Editor Sheet', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    await snap(
      tester: t,
      screen: const Align(
        alignment: Alignment.bottomCenter,
        child: LocationEditorSheet(
          currentLocation: 'Bin A1 · S1',
          rackLabel: 'Rack E · Displays',
          recentLocations: ['Bin E1 · S5', 'Bin C1 · S2', 'Drawer 3'],
        ),
      ),
      path: 'location-editor.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03.3: Asset Library Active Flat Collection (24)', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    await snap(
      tester: t,
      screen: const AssetLibraryScreen(),
      path: 'asset-library-flat.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03.3: Asset Library Legacy 3D Section', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    await snap(
      tester: t,
      screen: const AssetLibraryScreen(),
      path: 'asset-library-legacy.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
      after: (tester) async {
        await tester.tap(find.textContaining('Legacy 3D'));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.runAsync(() async {
          final ctx = tester.element(find.byType(AssetLibraryScreen));
          for (final a in HardwareAssetRegistry.instance.effectiveAssets) {
            await precacheImage(AssetImage(a.assetPath), ctx);
          }
        });
        await tester.pump(const Duration(milliseconds: 200));
      },
    );
  });

  testWidgets('R03.3: Redesigned Inventory Flat View', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    await snap(
      tester: t,
      screen: const InventoryListScreen(),
      path: 'inventory-flat.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03.3: Redesigned Inventory Grouped by Rack', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    await snap(
      tester: t,
      screen: const InventoryListScreen(),
      path: 'inventory-grouped-by-rack.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
      after: (tester) async {
        await tester.tap(find.text('By Rack'));
        await tester.pump(const Duration(milliseconds: 200));
      },
    );
  });

  testWidgets('R03.3: Vault Notification Anchored Above Navigation Dock', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    await snap(
      tester: t,
      bottomNav: StudioNavigationDock(currentIndex: 0, onTabSelected: (_) {}),
      screen: Builder(
        builder: (ctx) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            StudioFeedback.success(
              ctx,
              'Workbench auto-arranged cleanly.',
              aboveDock: true,
            );
          });
          return const VaultScreen();
        },
      ),
      path: 'vault-notification-dock.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03.3: Settings Notification Anchored Above Navigation Dock', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    await snap(
      tester: t,
      bottomNav: StudioNavigationDock(currentIndex: 3, onTabSelected: (_) {}),
      screen: Builder(
        builder: (ctx) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            StudioFeedback.warning(
              ctx,
              'Backup contains 1 legacy inferred rack assignment.',
              aboveDock: true,
            );
          });
          return const SettingsScreen();
        },
      ),
      path: 'settings-notification-dock.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03.3: Component Details Notification Without Dock', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    final compId = inv.components.first.id;
    await snap(
      tester: t,
      screen: Builder(
        builder: (ctx) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            StudioFeedback.success(
              ctx,
              'Location updated to Bin E1 · S5.',
              aboveDock: false,
            );
          });
          return ComponentDetailsScreen(componentId: compId);
        },
      ),
      path: 'component-details-notification.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03.3: Catalogue Metadata Repair Preview (L298P)', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    final corrupted = HardwareComponent(
      id: 'c-l298p',
      name: 'L298P',
      sku: 'ACT-644',
      subtitle: '',
      category: ComponentCategory.actuators,
      totalQuantity: 4,
      physicalLocation: 'Bin C1 · S1',
      rackId: 'rack-c',
      tags: const ['nfc', 'rfid', 'i2c', 'spi', 'contactless'],
      datasheetUrl: 'https://www.nxp.com/docs/en/data-sheet/PN532_C1.pdf',
      createdAt: DateTime(2027),
      updatedAt: DateTime(2027),
    );
    const cleanEntry = CatalogueEntry(
      id: 'kicad_l298p',
      name: 'L298P',
      category: 'actuators',
      description: 'Dual full bridge motor driver, up to 46V, 4A',
      datasheetUrl: 'https://www.st.com/resource/en/datasheet/l298.pdf',
      suggestedTags: ['h-bridge', 'motor', 'driver'],
    );
    await snap(
      tester: t,
      screen: Align(
        alignment: Alignment.bottomCenter,
        child: CatalogueMetadataSheet(component: corrupted, entry: cleanEntry),
      ),
      path: 'catalogue-metadata-repair.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });
}
