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
import 'package:elorack/models/hardware_component.dart';
import 'package:elorack/providers/catalogue_provider.dart';
import 'package:elorack/providers/inventory_provider.dart';
import 'package:elorack/providers/procurement_provider.dart';
import 'package:elorack/providers/project_provider.dart';
import 'package:elorack/providers/settings_provider.dart';
import 'package:elorack/providers/workbench_provider.dart';
import 'package:elorack/screens/orders/create_order_screen.dart';
import 'package:elorack/screens/orders/order_details_screen.dart';
import 'package:elorack/screens/orders/orders_screen.dart';
import 'package:elorack/screens/projects/projects_hub_screen.dart';
import 'package:elorack/screens/vault/component_details_screen.dart';
import 'package:elorack/screens/vault/intake_component_screen.dart';
import 'package:elorack/services/local_storage_service.dart';
import 'package:elorack/services/seed_data.dart';
import 'package:elorack/widgets/catalogue_picker_sheet.dart';
import 'package:elorack/widgets/receive_order_sheet.dart';

Future<void> _loadLocalFonts() async {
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

Future<void> _captureR02({
  required WidgetTester tester,
  required Widget screen,
  required int? dockIndex,
  required String goldenPath,
  required InventoryProvider inventory,
  required ProjectProvider projects,
  required SettingsProvider settings,
  required WorkbenchProvider workbench,
  required ProcurementProvider procurement,
  required CatalogueProvider catalogue,
  double logicalWidth = 360,
  double logicalHeight = 800,
  Future<void> Function(WidgetTester tester)? afterPump,
}) async {
  tester.view.physicalSize = Size(logicalWidth * 2, logicalHeight * 2);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final key = GlobalKey();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: inventory),
        ChangeNotifierProvider.value(value: projects),
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: workbench),
        ChangeNotifierProvider.value(value: procurement),
        ChangeNotifierProvider.value(value: catalogue),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.obsidianTheme,
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(logicalWidth, logicalHeight),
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
      await Future.delayed(const Duration(milliseconds: 80));
    }
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
  if (afterPump != null) {
    await afterPump(tester);
    await tester.pump(const Duration(milliseconds: 200));
  }

  await expectLater(
    find.byKey(key),
    matchesGoldenFile(goldenPath),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late String catalogueJson;

  setUpAll(() async {
    await _loadLocalFonts();
    await HardwareAssetRegistry.instance.ensureLoaded();
    catalogueJson = await File('assets/catalogue/component_catalogue.json')
        .readAsString();
    Directory('artifacts/obsidian-studio/r02').createSync(recursive: true);
  });

  Future<(
    LocalStorageService,
    InventoryProvider,
    ProjectProvider,
    SettingsProvider,
    WorkbenchProvider,
    ProcurementProvider,
    CatalogueProvider,
  )> makeState() async {
    SharedPreferences.setMockInitialValues({});
    final storage = await LocalStorageService.init();
    final inv = InventoryProvider(storage);
    final proj = ProjectProvider(storage);
    final settings = SettingsProvider(storage);
    final wb = WorkbenchProvider(storage);
    final proc = ProcurementProvider(storage);
    final cat = CatalogueProvider(storage)..loadBundledFromJson(catalogueJson);
    return (storage, inv, proj, settings, wb, proc, cat);
  }

  testWidgets('R02 Capture: Vault before adding Arduino Uno R3', (tester) async {
    final (_, inv, proj, settings, wb, proc, cat) = await makeState();
    await _captureR02(
      tester: tester,
      screen: const VaultScreen(),
      dockIndex: 0,
      goldenPath: '../artifacts/obsidian-studio/r02/vault-before.png',
      inventory: inv,
      projects: proj,
      settings: settings,
      workbench: wb,
      procurement: proc,
      catalogue: cat,
      logicalWidth: 426,
      logicalHeight: 923,
    );
  });

  testWidgets('R02 Capture: Vault after adding Arduino Uno R3', (tester) async {
    final (_, inv, proj, settings, wb, proc, cat) = await makeState();
    await inv.addComponent(HardwareComponent(
      id: 'uno-r3-cap',
      name: 'Arduino Uno R3',
      sku: 'MCU-UNO-R3',
      subtitle: 'ATmega328P Dev Board',
      category: ComponentCategory.microcontrollers,
      totalQuantity: 3,
      physicalLocation: 'Bin A3 · S1',
      createdAt: DateTime(2027, 1, 1),
      updatedAt: DateTime(2027, 1, 1),
    ));
    await _captureR02(
      tester: tester,
      screen: const VaultScreen(),
      dockIndex: 0,
      goldenPath: '../artifacts/obsidian-studio/r02/vault-after-uno.png',
      inventory: inv,
      projects: proj,
      settings: settings,
      workbench: wb,
      procurement: proc,
      catalogue: cat,
      logicalWidth: 426,
      logicalHeight: 923,
    );
  });

  testWidgets('R02 Capture: Vault with active procurement sticky notes',
      (tester) async {
    final (_, inv, proj, settings, wb, proc, cat) = await makeState();
    await proc.placeOrder(
      drafts: [
        const PurchaseOrderItemDraft(
          componentId: SeedData.w5500Id,
          name: 'W5500 Ethernet Module',
          quantity: 5,
          unitCost: 240,
        ),
      ],
      vendor: 'Robu.in',
      expectedDeliveryDate: DateTime(2027, 1, 5),
    );
    await _captureR02(
      tester: tester,
      screen: const VaultScreen(),
      dockIndex: 0,
      goldenPath: '../artifacts/obsidian-studio/r02/vault-procurement-sticky.png',
      inventory: inv,
      projects: proj,
      settings: settings,
      workbench: wb,
      procurement: proc,
      catalogue: cat,
      logicalWidth: 426,
      logicalHeight: 923,
    );
  });

  testWidgets('R02 Capture: Vault fit-to-view with Uno R3 & procurement sticky',
      (tester) async {
    final (_, inv, proj, settings, wb, proc, cat) = await makeState();
    await inv.addComponent(HardwareComponent(
      id: 'uno-r3-fit',
      name: 'Arduino Uno R3',
      sku: 'MCU-UNO-R3',
      subtitle: 'ATmega328P Dev Board',
      category: ComponentCategory.microcontrollers,
      totalQuantity: 3,
      physicalLocation: 'Bin A3 · S1',
      createdAt: DateTime(2027, 1, 1),
      updatedAt: DateTime(2027, 1, 1),
    ));
    await proc.placeOrder(
      drafts: [
        const PurchaseOrderItemDraft(
          componentId: SeedData.w5500Id,
          name: 'W5500 Ethernet Module',
          quantity: 5,
          unitCost: 240,
        ),
      ],
      vendor: 'Robu.in',
      expectedDeliveryDate: DateTime(2027, 1, 5),
    );
    await _captureR02(
      tester: tester,
      screen: const VaultScreen(),
      dockIndex: 0,
      goldenPath: '../artifacts/obsidian-studio/r02/vault-fit-uno-and-sticky.png',
      inventory: inv,
      projects: proj,
      settings: settings,
      workbench: wb,
      procurement: proc,
      catalogue: cat,
      logicalWidth: 426,
      logicalHeight: 923,
      afterPump: (t) async {
        await t.tap(find.byIcon(Icons.fit_screen_outlined));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('R02 Capture: Orders page', (tester) async {
    final (_, inv, proj, settings, wb, proc, cat) = await makeState();
    await proc.placeOrder(
      drafts: [
        const PurchaseOrderItemDraft(
          componentId: SeedData.w5500Id,
          name: 'W5500 Ethernet Module',
          quantity: 5,
          unitCost: 240,
        ),
      ],
      vendor: 'Robu.in',
      externalOrderReference: 'RB-2048',
      expectedDeliveryDate: DateTime(2027, 1, 5),
    );
    await proc.recordOfflinePurchase(
      inventory: inv,
      drafts: [
        const PurchaseOrderItemDraft(
          componentId: SeedData.esp32Id,
          name: 'ESP32-WROOM-32D',
          quantity: 2,
          unitCost: 310,
        ),
      ],
      vendor: 'SP Road Electronics',
    );
    await _captureR02(
      tester: tester,
      screen: const OrdersScreen(),
      dockIndex: null,
      goldenPath: '../artifacts/obsidian-studio/r02/orders.png',
      inventory: inv,
      projects: proj,
      settings: settings,
      workbench: wb,
      procurement: proc,
      catalogue: cat,
    );
  });

  testWidgets('R02 Capture: Order Details', (tester) async {
    final (_, inv, proj, settings, wb, proc, cat) = await makeState();
    final order = await proc.placeOrder(
      drafts: [
        const PurchaseOrderItemDraft(
          componentId: SeedData.w5500Id,
          name: 'W5500 Ethernet Module',
          quantity: 5,
          unitCost: 240,
        ),
      ],
      vendor: 'Robu.in',
      externalOrderReference: 'RB-2048',
      trackingIdentifier: 'DLV-99102',
      trackingUrl: 'https://example.com/track/99102',
      shippingCost: 60,
      expectedDeliveryDate: DateTime(2027, 1, 5),
      notes: 'Leave with lab desk',
    );
    await _captureR02(
      tester: tester,
      screen: OrderDetailsScreen(orderId: order.id),
      dockIndex: null,
      goldenPath: '../artifacts/obsidian-studio/r02/order-details.png',
      inventory: inv,
      projects: proj,
      settings: settings,
      workbench: wb,
      procurement: proc,
      catalogue: cat,
    );
  });

  testWidgets('R02 Capture: Receipt confirmation sheet', (tester) async {
    final (_, inv, proj, settings, wb, proc, cat) = await makeState();
    final order = await proc.placeOrder(
      drafts: [
        const PurchaseOrderItemDraft(
          componentId: SeedData.w5500Id,
          name: 'W5500 Ethernet Module',
          quantity: 5,
          unitCost: 240,
        ),
      ],
      vendor: 'Robu.in',
    );
    await _captureR02(
      tester: tester,
      screen: Align(
        alignment: Alignment.bottomCenter,
        child: ReceiveOrderSheet(order: order),
      ),
      dockIndex: null,
      goldenPath: '../artifacts/obsidian-studio/r02/receipt-confirmation.png',
      inventory: inv,
      projects: proj,
      settings: settings,
      workbench: wb,
      procurement: proc,
      catalogue: cat,
    );
  });

  testWidgets('R02 Capture: Offline Purchase form', (tester) async {
    final (_, inv, proj, settings, wb, proc, cat) = await makeState();
    await _captureR02(
      tester: tester,
      screen: const CreateOrderScreen(
        initialComponentId: SeedData.esp32Id,
        initialOffline: true,
      ),
      dockIndex: null,
      goldenPath: '../artifacts/obsidian-studio/r02/offline-purchase.png',
      inventory: inv,
      projects: proj,
      settings: settings,
      workbench: wb,
      procurement: proc,
      catalogue: cat,
    );
  });

  testWidgets('R02 Capture: Catalogue search (Ardiuno R3 fuzzy)', (tester) async {
    final (_, inv, proj, settings, wb, proc, cat) = await makeState();
    await _captureR02(
      tester: tester,
      screen: const Align(
        alignment: Alignment.bottomCenter,
        child: CataloguePickerSheet(
          initialQuery: 'Ardiuno R3',
          title: 'Search Hardware Catalogue',
        ),
      ),
      dockIndex: null,
      goldenPath: '../artifacts/obsidian-studio/r02/catalogue-search.png',
      inventory: inv,
      projects: proj,
      settings: settings,
      workbench: wb,
      procurement: proc,
      catalogue: cat,
    );
  });

  testWidgets('R02 Capture: Custom component registration', (tester) async {
    final (_, inv, proj, settings, wb, proc, cat) = await makeState();
    await _captureR02(
      tester: tester,
      screen: const IntakeComponentScreen(),
      dockIndex: null,
      goldenPath: '../artifacts/obsidian-studio/r02/custom-component.png',
      inventory: inv,
      projects: proj,
      settings: settings,
      workbench: wb,
      procurement: proc,
      catalogue: cat,
    );
  });

  testWidgets('R02 Capture: Component Details credits ON', (tester) async {
    final (_, inv, proj, settings, wb, proc, cat) = await makeState();
    await _captureR02(
      tester: tester,
      screen: const ComponentDetailsScreen(componentId: SeedData.esp32Id),
      dockIndex: null,
      goldenPath: '../artifacts/obsidian-studio/r02/details-credits-on.png',
      inventory: inv,
      projects: proj,
      settings: settings,
      workbench: wb,
      procurement: proc,
      catalogue: cat,
      afterPump: (t) async {
        await t.drag(find.byType(ListView).first, const Offset(0, -600));
        await t.pump();
      },
    );
  });

  testWidgets('R02 Capture: Component Details credits OFF', (tester) async {
    final (_, inv, proj, settings, wb, proc, cat) = await makeState();
    await settings.setShowIllustrationCredits(false);
    await _captureR02(
      tester: tester,
      screen: const ComponentDetailsScreen(componentId: SeedData.esp32Id),
      dockIndex: null,
      goldenPath: '../artifacts/obsidian-studio/r02/details-credits-off.png',
      inventory: inv,
      projects: proj,
      settings: settings,
      workbench: wb,
      procurement: proc,
      catalogue: cat,
      afterPump: (t) async {
        await t.drag(find.byType(ListView).first, const Offset(0, -600));
        await t.pump();
      },
    );
  });

  testWidgets('R02 Capture: Corrected Projects dashboard (360dp)', (tester) async {
    final (_, inv, proj, settings, wb, proc, cat) = await makeState();
    await _captureR02(
      tester: tester,
      screen: const ProjectsHubScreen(),
      dockIndex: 1,
      goldenPath: '../artifacts/obsidian-studio/r02/projects-360dp.png',
      inventory: inv,
      projects: proj,
      settings: settings,
      workbench: wb,
      procurement: proc,
      catalogue: cat,
    );
  });
}
