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
import 'package:elorack/screens/checkout/checkout_component_screen.dart';
import 'package:elorack/screens/orders/order_details_screen.dart';
import 'package:elorack/screens/scan/scan_screen.dart';
import 'package:elorack/screens/settings/package_licenses_screen.dart';
import 'package:elorack/screens/vault/component_details_screen.dart';
import 'package:elorack/services/local_storage_service.dart';
import 'package:elorack/services/seed_data.dart';
import 'package:elorack/services/spec_dictionary_service.dart';
import 'package:elorack/widgets/rack_management_sheet.dart';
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
    Directory('artifacts/obsidian-studio/r03_1').createSync(recursive: true);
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
      matchesGoldenFile('../artifacts/obsidian-studio/r03_1/$path'),
    );
  }

  testWidgets('R03.1: Rack Management Sheet', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    await wb.createRack(code: 'Rack E', name: 'Displays');
    await snap(
      tester: t,
      screen: const Align(
        alignment: Alignment.bottomCenter,
        child: RackManagementSheet(),
      ),
      path: 'rack-management.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03.1: Vault with OLED Display in Rack E', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    final rackE = await wb.createRack(code: 'Rack E', name: 'Displays', x: 20, y: 780);
    await inv.addComponent(HardwareComponent(
      id: 'comp-oled-demo',
      name: 'SSD1306 OLED Display',
      sku: 'DSP-OLED-096',
      subtitle: '0.96 inch I2C 128x64',
      category: ComponentCategory.displays,
      totalQuantity: 5,
      physicalLocation: 'Bin E1 · S5',
      rackId: rackE.rackId,
      createdAt: DateTime(2027, 1, 1),
      updatedAt: DateTime(2027, 1, 1),
    ));
    await snap(
      tester: t,
      screen: const VaultScreen(),
      path: 'vault-oled-rack-e.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
      after: (tester) async {
        await tester.tap(find.byIcon(Icons.center_focus_strong_rounded));
        await tester.pump(const Duration(milliseconds: 450));
      },
    );
  });

  testWidgets('R03.1: Vault with Show Projects Disabled', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    await settings.setShowProjects(false);
    await snap(
      tester: t,
      screen: const VaultScreen(),
      path: 'vault-projects-hidden.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
      after: (tester) async {
        await tester.tap(find.byIcon(Icons.center_focus_strong_rounded));
        await tester.pump(const Duration(milliseconds: 450));
      },
    );
  });

  testWidgets('R03.1: Distinguishable Hardware Illustrations Gallery', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    final samples = [
      ('Arduino Uno R3', ComponentCategory.microcontrollers),
      ('Arduino Mega 2560 R3', ComponentCategory.microcontrollers),
      ('Raspberry Pi Pico', ComponentCategory.microcontrollers),
      ('Raspberry Pi Pico W', ComponentCategory.microcontrollers),
      ('ESP32 DevKit V1', ComponentCategory.microcontrollers),
      ('SSD1306 OLED Display', ComponentCategory.displays),
      ('Ceramic Capacitor 100nF', ComponentCategory.passives),
      ('Electrolytic Capacitor 470uF', ComponentCategory.passives),
      ('DuPont Jumper Wires', ComponentCategory.misc),
      ('PN532 NFC Reader', ComponentCategory.communication),
    ];
    await snap(
      tester: t,
      screen: StudioBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hardware Illustrations',
                  style: ObsidianTypography.sans(fontSize: 26, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Original Tier-3 procedural footprints (offline)',
                  style: ObsidianTypography.mono(fontSize: 11, color: ObsidianColors.textMuted),
                ),
                const SizedBox(height: 18),
                Expanded(
                  child: GridView.count(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.25,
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
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: ObsidianColors.surfacePrimary,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: ObsidianColors.outlineSubtle),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            HardwareIllustration(component: comp, size: 64),
                            const SizedBox(height: 8),
                            Text(
                              s.$1,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: ObsidianTypography.sans(
                                fontSize: 11.5,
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
      path: 'hardware-illustrations.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03.1: SRAM Inline Unit Selector', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    await snap(
      tester: t,
      screen: const Align(
        alignment: Alignment.bottomCenter,
        child: SpecValueEditorSheet(specKey: 'SRAM', initialValue: '256 KB'),
      ),
      path: 'spec-unit-selector.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03.1: Live Updated Component Quantity (15 of 17)', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    final esp = inv.getComponentById(SeedData.esp32Id)!;
    await inv.restockComponent(esp.id, 5, note: 'Restock test');
    await snap(
      tester: t,
      screen: ComponentDetailsScreen(componentId: esp.id),
      path: 'component-details-live-qty.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03.1: Unified Checkout Selectors', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    await snap(
      tester: t,
      screen: const CheckoutComponentScreen(
        initialComponentId: SeedData.esp32Id,
      ),
      path: 'checkout-selectors.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03.1: Manual Entry Without Debug SKU Section', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    await snap(
      tester: t,
      screen: const ScanScreen(isTabActive: false),
      path: 'scan-manual-no-debug.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
      after: (tester) async {
        await tester.tap(find.text('Manual Entry'));
        await tester.pump(const Duration(milliseconds: 250));
      },
    );
  });

  testWidgets('R03.1: Obsidian Studio Feedback Notifications', (t) async {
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
                  message: 'Restocked 5 units of ESP32-WROOM-32D.',
                  actionLabel: 'View',
                ),
                SizedBox(height: 12),
                StudioFeedbackBanner(
                  kind: StudioFeedbackKind.info,
                  message: 'All racks and project nodes reset cleanly.',
                ),
                SizedBox(height: 12),
                StudioFeedbackBanner(
                  kind: StudioFeedbackKind.warning,
                  message: 'No barcode detected in the selected image.',
                ),
                SizedBox(height: 12),
                StudioFeedbackBanner(
                  kind: StudioFeedbackKind.error,
                  message: 'Cannot delete order with received stock history.',
                ),
              ],
            ),
          ),
        ),
      ),
      path: 'feedback-notifications.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03.1: Redesigned Package Licenses', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    await snap(
      tester: t,
      screen: const PackageLicensesScreen(),
      path: 'package-licenses.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03.1: Order Details with Delete Pending Order', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    final order = await proc.placeOrder(
      drafts: const [
        PurchaseOrderItemDraft(
          componentId: SeedData.w5500Id,
          name: 'W5500 Ethernet Module',
          quantity: 5,
          unitCost: 240,
        ),
      ],
      vendor: 'Robu.in',
      externalOrderReference: '#RB-3109',
    );
    await snap(
      tester: t,
      screen: OrderDetailsScreen(orderId: order.id),
      path: 'order-details-delete.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });

  testWidgets('R03.1: Studio Confirm Dialog (Order Delete)', (t) async {
    final (inv, proj, settings, wb, proc, cat) = await _makeState();
    await snap(
      tester: t,
      screen: StudioBackground(
        child: Center(
          child: StudioConfirmDialog(
            title: 'Delete Unreceived Order?',
            message:
                'Removes this order and its 5 incoming unit(s). Physical inventory will NOT be changed.',
            confirmLabel: 'Delete Order',
            cancelLabel: 'Keep',
            destructive: true,
            icon: Icons.delete_outline_rounded,
          ),
        ),
      ),
      path: 'confirm-dialog.png',
      inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
    );
  });
}
