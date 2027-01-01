import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elorack/app/theme.dart';
import 'package:elorack/core/assets/hardware_asset_registry.dart';
import 'package:elorack/core/widgets/studio_navigation.dart';
import 'package:elorack/features/vault/vault_screen.dart';
import 'package:elorack/features/vault/widgets/vault_filter_sheet.dart';
import 'package:elorack/models/hardware_project.dart';
import 'package:elorack/providers/catalogue_provider.dart';
import 'package:elorack/providers/inventory_provider.dart';
import 'package:elorack/providers/procurement_provider.dart';
import 'package:elorack/providers/project_provider.dart';
import 'package:elorack/providers/settings_provider.dart';
import 'package:elorack/providers/workbench_provider.dart';
import 'package:elorack/screens/checkout/batch_checkout_screen.dart';
import 'package:elorack/screens/projects/project_profile_screen.dart';
import 'package:elorack/screens/settings/settings_screen.dart';
import 'package:elorack/screens/vault/component_details_screen.dart';
import 'package:elorack/screens/vault/intake_component_screen.dart';
import 'package:elorack/screens/vault/inventory_list_screen.dart';
import 'package:elorack/services/local_storage_service.dart';
import 'package:elorack/services/seed_data.dart';
import 'package:elorack/services/spec_dictionary_service.dart';
import 'package:elorack/widgets/checkout_mode_sheet.dart';
import 'package:elorack/widgets/edit_profile_sheet.dart';
import 'package:elorack/widgets/spec_picker_sheet.dart';
import 'package:elorack/widgets/spec_value_editor.dart';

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late String catalogueJson;

  setUpAll(() async {
    await _loadFonts();
    await HardwareAssetRegistry.instance.ensureLoaded();
    catalogueJson = await File('assets/catalogue/component_catalogue.json')
        .readAsString();
    final specJson =
        await File('assets/catalogue/spec_dictionary.json').readAsString();
    SpecDictionaryService.instance.loadFromJsonString(specJson);
    Directory('artifacts/obsidian-studio/r03').createSync(recursive: true);
  });

  Future<(
    InventoryProvider,
    ProjectProvider,
    SettingsProvider,
    WorkbenchProvider,
    ProcurementProvider,
    CatalogueProvider,
  )> makeState() async {
    SharedPreferences.setMockInitialValues({});
    final storage = await LocalStorageService.init();
    return (
      InventoryProvider(storage),
      ProjectProvider(storage),
      SettingsProvider(storage),
      WorkbenchProvider(storage),
      ProcurementProvider(storage),
      CatalogueProvider(storage)..loadBundledFromJson(catalogueJson),
    );
  }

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
    int? dockIndex,
    double w = 360,
    double h = 800,
    Future<void> Function(WidgetTester)? after,
  }) async {
    tester.view.physicalSize = Size(w * 2, h * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final key = GlobalKey();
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
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(w, h),
              devicePixelRatio: 2.0,
              disableAnimations: true,
            ),
            child: RepaintBoundary(
              key: key,
              child: Scaffold(
                extendBody: dockIndex != null,
                body: screen,
                bottomNavigationBar: dockIndex != null
                    ? StudioNavigationDock(
                        currentIndex: dockIndex,
                        onTabSelected: (_) {},
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      final ctx = key.currentContext;
      if (ctx != null) {
        for (final asset in HardwareAssetRegistry.instance.effectiveAssets) {
          await precacheImage(AssetImage(asset.assetPath), ctx);
        }
        await Future.delayed(const Duration(milliseconds: 60));
      }
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    if (after != null) {
      await after(tester);
      await tester.pump(const Duration(milliseconds: 180));
    }
    await expectLater(find.byKey(key), matchesGoldenFile('../artifacts/obsidian-studio/r03/$path'));
  }

  testWidgets('R03: Compact Vault header, minimap ON, collapsed toolbar', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await makeState();
    await snap(
      tester: t,
      screen: const VaultScreen(),
      dockIndex: 0,
      path: 'vault-compact-minimap-on.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
      w: 412, h: 892,
    );
  });

  testWidgets('R03: Vault minimap hidden & toolbar expanded', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await makeState();
    await settings.setShowMinimap(false);
    await snap(
      tester: t,
      screen: const VaultScreen(),
      dockIndex: 0,
      path: 'vault-minimap-off-toolbar-expanded.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
      w: 412, h: 892,
      after: (tester) async {
        await tester.tap(find.byTooltip('Open canvas tools'));
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('R03: Vault relationship-aware fit view (Retro Handheld left of Rack A)', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await makeState();
    await snap(
      tester: t,
      screen: const VaultScreen(),
      dockIndex: 0,
      path: 'vault-relationship-fit.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
      w: 412, h: 892,
      after: (tester) async {
        await tester.tap(find.byTooltip('Focus workbench'));
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('R03: Inventory List screen', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await makeState();
    await snap(
      tester: t,
      screen: const InventoryListScreen(),
      path: 'inventory-list.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03: Vault Filter sheet', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await makeState();
    await snap(
      tester: t,
      screen: const Align(
        alignment: Alignment.bottomCenter,
        child: VaultFilterSheet(
          initial: VaultFilterState(lowStockOnly: true),
          availableRackIds: ['rack-a', 'rack-b', 'rack-c', 'rack-d'],
          availableTags: ['wifi', 'bluetooth', 'sensor', 'servo'],
        ),
      ),
      path: 'filter-sheet.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03: Component Details with Incoming & Order More', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await makeState();
    await proc.placeOrder(
      drafts: const [
        PurchaseOrderItemDraft(
          componentId: SeedData.esp32Id,
          name: 'ESP32-WROOM-32D',
          quantity: 5,
        ),
      ],
      expectedDeliveryDate: DateTime(2027, 1, 5),
    );
    await snap(
      tester: t,
      screen: const ComponentDetailsScreen(componentId: SeedData.esp32Id),
      path: 'details-incoming-order-more.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
      after: (tester) async {
        await tester.drag(find.byType(ListView).first, const Offset(0, -520));
        await tester.pump();
      },
    );
  });

  testWidgets('R03: Inline autocomplete in New Component', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await makeState();
    await snap(
      tester: t,
      screen: const IntakeComponentScreen(),
      path: 'inline-autocomplete.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
      after: (tester) async {
        await tester.enterText(find.byType(TextFormField).first, 'ard');
        await tester.pump();
      },
    );
  });

  testWidgets('R03: Spec Picker sheet (multi-select)', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await makeState();
    await snap(
      tester: t,
      screen: const Align(
        alignment: Alignment.bottomCenter,
        child: SpecPickerSheet(categoryName: 'microcontrollers'),
      ),
      path: 'spec-picker.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03: Multi-select Spec Value Editor (Wireless)', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await makeState();
    await snap(
      tester: t,
      screen: const Align(
        alignment: Alignment.bottomCenter,
        child: SpecValueEditorSheet(
          specKey: 'Wireless',
          initialValue: 'Wi-Fi, BLE',
        ),
      ),
      path: 'spec-value-multiselect.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03: Redesigned Edit Profile sheet', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await makeState();
    await snap(
      tester: t,
      screen: const Align(
        alignment: Alignment.bottomCenter,
        child: EditProfileSheet(),
      ),
      path: 'edit-profile.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03: Checkout Mode sheet', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await makeState();
    await snap(
      tester: t,
      screen: const Align(
        alignment: Alignment.bottomCenter,
        child: CheckoutModeSheet(projectName: 'Smart Dustbin'),
      ),
      path: 'checkout-mode-sheet.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03: Batch Checkout screen', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await makeState();
    await snap(
      tester: t,
      screen: const BatchCheckoutScreen(projectId: SeedData.gardenProjectId),
      path: 'batch-checkout.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03: Compact 1-component Allocation Graph', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await makeState();
    await proj.createProject(HardwareProject(
      id: 'proj-smart-dustbin-cap',
      name: 'Smart Dustbin',
      description: 'Ultrasonic lid controller',
      categoryIconKey: 'sensors',
      status: ProjectStatus.inProgress,
      priority: ProjectPriority.high,
      allocations: const [
        ProjectAllocation(componentId: SeedData.hcsr04Id, quantity: 1),
      ],
      createdAt: DateTime(2027, 1, 1),
      updatedAt: DateTime(2027, 1, 1),
    ));
    await snap(
      tester: t,
      screen: const ProjectProfileScreen(projectId: 'proj-smart-dustbin-cap'),
      path: 'compact-allocation-graph.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03: Settings page (retains Obsidian Studio header)', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await makeState();
    await snap(
      tester: t,
      screen: const SettingsScreen(),
      dockIndex: 3,
      path: 'settings.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03: JSON Export dialog', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await makeState();
    await snap(
      tester: t,
      screen: const SettingsScreen(),
      dockIndex: 3,
      path: 'export-json-dialog.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
      after: (tester) async {
        await tester.drag(find.byType(ListView).first, const Offset(0, -700));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Export'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Full JSON Backup'));
        await tester.pumpAndSettle();
      },
    );
  });
}
