import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elorack/app/theme.dart';
import 'package:elorack/core/assets/hardware_asset_registry.dart';
import 'package:elorack/features/vault/canvas/workbench_layout_engine.dart';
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
import 'package:elorack/screens/vault/inventory_list_screen.dart';
import 'package:elorack/services/export_service.dart';
import 'package:elorack/services/local_storage_service.dart';
import 'package:elorack/services/seed_data.dart';
import 'package:elorack/services/spec_dictionary_service.dart';
import 'package:elorack/widgets/checkout_mode_sheet.dart';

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
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadFonts();
    await HardwareAssetRegistry.instance.ensureLoaded();
    final specJson =
        await File('assets/catalogue/spec_dictionary.json').readAsString();
    SpecDictionaryService.instance.loadFromJsonString(specJson);
  });

  group('R03.1 Stale Vault Quantity Regression', () {
    testWidgets(
        'Exact sequence: 10/10 -> edit 7/7 -> checkout 5/7 -> return 6/7 -> receive 9/10',
        (tester) async {
      tester.view.physicalSize = const Size(852, 1846);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final storage = await LocalStorageService.init();
      final inv = InventoryProvider(storage);
      final proj = ProjectProvider(storage);
      final settings = SettingsProvider(storage);
      final wb = WorkbenchProvider(storage);
      final proc = ProcurementProvider(storage);
      final cat = CatalogueProvider(storage);

      final uno = HardwareComponent(
        id: 'reg-arduino-r3',
        name: 'Arduino R3 Regression',
        sku: 'MCU-R3-REG',
        subtitle: 'Regression board',
        category: ComponentCategory.microcontrollers,
        totalQuantity: 10,
        physicalLocation: 'Bin A3 · S1',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await inv.addComponent(uno);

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
            theme: AppTheme.obsidianTheme,
            home: const Scaffold(body: VaultScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Confirm 10 / 10 in Vault semantics label
      expect(
        find.bySemanticsLabel(RegExp(r'Arduino R3 Regression, 10 of 10 available')),
        findsOneWidget,
      );

      // Step 4-7: Edit totalQuantity 10 -> 7 (does NOT change rackId/id!)
      await inv.updateComponent(
        inv.getComponentById(uno.id)!.copyWith(totalQuantity: 7),
      );
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp(r'Arduino R3 Regression, 7 of 7 available')),
        findsOneWidget,
      );

      // Step 8-9: Checkout 2 units -> Vault must show 5 of 7 immediately
      await proj.checkoutPart(
        projectId: SeedData.gardenProjectId,
        componentId: uno.id,
        quantity: 2,
        inventory: inv,
      );
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp(r'Arduino R3 Regression, 5 of 7 available')),
        findsOneWidget,
      );

      // Step 10-11: Return 1 unit -> Vault must show 6 of 7
      await proj.returnPart(
        projectId: SeedData.gardenProjectId,
        componentId: uno.id,
        quantity: 1,
        inventory: inv,
      );
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp(r'Arduino R3 Regression, 6 of 7 available')),
        findsOneWidget,
      );

      // Step 12-13: Receive 3 units via order -> Vault must show 9 of 10
      final order = await proc.placeOrder(
        drafts: [
          PurchaseOrderItemDraft(
            componentId: uno.id,
            name: uno.name,
            quantity: 3,
          ),
        ],
      );
      await proc.receiveOrderItems(
        orderId: order.id,
        receiptId: 'rcpt-reg-3',
        receivedByItemId: {order.items.first.id: 3},
        inventory: inv,
      );
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp(r'Arduino R3 Regression, 9 of 10 available')),
        findsOneWidget,
      );
    });
  });

  group('R03.2 Relationship-Aware Layout, Negative Origin & Pinning', () {
    test('Retro Handheld auto-arranges close to Rack A and supports left placement',
        () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await LocalStorageService.init();
      final inv = InventoryProvider(storage);
      final proj = ProjectProvider(storage);
      final wb = WorkbenchProvider(storage);

      // Auto arrange cleanly with zero pins
      final (racks, nodes) = WorkbenchLayoutEngine.autoArrange(
        components: inv.components,
        projects: proj.projects,
        existingRacks: wb.racks,
        resetPins: true,
      );
      final solved = WorkbenchLayoutEngine.compute(
        components: inv.components,
        projects: proj.projects,
        preferredRacks: racks,
        preferredProjectNodes: nodes,
        userAnnotations: const [],
        pendingOrders: const [],
      );
      final rackA = solved.rackRects['rack-a']!;
      final retro = solved.projectRects[SeedData.retroProjectId]!;
      expect((retro.center - rackA.center).distance, lessThan(420));

      // Pin Retro Handheld to negative X left of Rack A
      await wb.moveProjectNode(SeedData.retroProjectId, -224, 196, pin: true);
      final pinned = WorkbenchLayoutEngine.compute(
        components: inv.components,
        projects: proj.projects,
        preferredRacks: racks,
        preferredProjectNodes: wb.projectNodes,
        userAnnotations: const [],
        pendingOrders: const [],
      );
      final pinnedRetro = pinned.projectRects[SeedData.retroProjectId]!;
      expect(pinnedRetro.left, closeTo(-224, 0.1));
      expect(pinned.worldOrigin.dx, lessThan(0));
      expect(pinned.pinnedProjectIds, contains(SeedData.retroProjectId));
      // Mapped local rect must always be strictly non-negative for hit testing!
      expect(pinned.toLocalRect(pinnedRetro).left, greaterThanOrEqualTo(0));
    });

    test('Scoped migration removes legacy note-w5500-order but preserves user notes',
        () async {
      SharedPreferences.setMockInitialValues({
        'elorack_seeded_v1': true,
        'elorack_components': '[]',
        'elorack_projects': '[]',
        'elorack_transactions': '[]',
        'elorack_annotations_v1':
            '[{"id":"note-w5500-order","type":"stickyNote","text":"Ordered\\n5 more!","x":200,"y":800},{"id":"user-note-1","type":"stickyNote","text":"Ordered 10 capacitors","x":100,"y":100}]',
      });
      final storage = await LocalStorageService.init();
      final notes = storage.loadAnnotations();
      expect(notes.any((a) => a.id == 'note-w5500-order'), isFalse);
      expect(notes.any((a) => a.id == 'user-note-1'), isTrue);
    });
  });

  group('R03.4 Specification Dictionary', () {
    test('Loads >= 100 canonical keys, resolves aliases, recommends by category',
        () {
      final dict = SpecDictionaryService.instance;
      expect(dict.all.length, greaterThanOrEqualTo(100));
      expect(dict.canonicalLabel('GPIO'), equals('GPIO Pins'));
      expect(dict.canonicalLabel('General Purpose I/O'), equals('GPIO Pins'));
      expect(dict.canonicalLabel('My Custom Key'), equals('My Custom Key'));

      final mcuRecs = dict
          .search('', categoryName: 'microcontrollers')
          .where((s) => s.recommendedFor('microcontrollers'))
          .map((s) => s.label)
          .toList();
      expect(mcuRecs, containsAll(['Operating Voltage', 'Clock Speed', 'GPIO Pins']));
      expect(dict.lookup('Wireless')!.values, contains('Wi-Fi'));
    });
  });

  group('R03.5 Batch Checkout Atomicity', () {
    test('Rejects entire batch if one line exceeds stock; merges duplicates',
        () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await LocalStorageService.init();
      final inv = InventoryProvider(storage);
      final proj = ProjectProvider(storage);

      final espBefore = inv.getComponentById(SeedData.esp32Id)!.availableQuantity;
      final nanoBefore = inv.getComponentById(SeedData.nanoId)!.availableQuantity;

      // Second line exceeds available stock -> FIRST line MUST NOT be modified!
      expect(
        () => proj.checkoutBatchParts(
          projectId: SeedData.gardenProjectId,
          items: const [
            BatchCheckoutItem(componentId: SeedData.esp32Id, quantity: 1),
            BatchCheckoutItem(componentId: SeedData.nanoId, quantity: 999),
          ],
          inventory: inv,
        ),
        throwsException,
      );
      expect(
        inv.getComponentById(SeedData.esp32Id)!.availableQuantity,
        equals(espBefore),
      );
      expect(
        inv.getComponentById(SeedData.nanoId)!.availableQuantity,
        equals(nanoBefore),
      );

      // Valid batch with duplicate entries for ESP32 merges cleanly
      await proj.checkoutBatchParts(
        projectId: SeedData.gardenProjectId,
        items: const [
          BatchCheckoutItem(componentId: SeedData.esp32Id, quantity: 1),
          BatchCheckoutItem(componentId: SeedData.esp32Id, quantity: 1),
          BatchCheckoutItem(componentId: SeedData.hcsr04Id, quantity: 2),
        ],
        inventory: inv,
        batchId: 'testb1',
      );
      expect(
        inv.getComponentById(SeedData.esp32Id)!.availableQuantity,
        equals(espBefore - 2),
      );
    });
  });

  group('R03.6 Export Format, Formula Safety & v4 Round-Trip', () {
    test('Timestamped filenames contain no colons; CSV neutralizes formulas; v4 round-trips',
        () async {
      final at = DateTime(2027, 1, 1, 13, 25, 8);
      expect(
        ExportService.timestampedFilename(isJson: true, at: at),
        equals('elorack_backup_2027-01-01_13-25-08.json'),
      );
      expect(
        ExportService.timestampedFilename(isJson: false, at: at),
        equals('elorack_backup_2027-01-01_13-25-08.csv'),
      );

      final dangerComp = HardwareComponent(
        id: 'csv-safe-1',
        name: '=SUM(A1:A2)',
        sku: 'TST-1',
        subtitle: '',
        category: ComponentCategory.misc,
        totalQuantity: 1,
        physicalLocation: 'Bin A1',
        createdAt: at,
        updatedAt: at,
      );
      final csv = ExportService.exportAsCsv([dangerComp]);
      expect(csv, contains("'=SUM(A1:A2)"));

      SharedPreferences.setMockInitialValues({});
      final storage = await LocalStorageService.init();
      final inv = InventoryProvider(storage);
      final proj = ProjectProvider(storage);
      final proc = ProcurementProvider(storage);
      final wb = WorkbenchProvider(storage);
      final settings = SettingsProvider(storage);
      final cat = CatalogueProvider(storage);
      await cat.addCustomEntry(name: 'Custom R03 Part', category: 'misc');
      await wb.moveProjectNode(SeedData.retroProjectId, -220, 180, pin: true);

      final jsonStr = ExportService.exportAsJson(
        inv.components,
        projects: proj.projects,
        transactions: inv.transactions,
        orders: proc.orders,
        racks: wb.racks,
        projectNodes: wb.projectNodes,
        annotations: wb.annotations,
        customCatalogue: cat.customEntries,
        settings: settings.toBackupJson(),
        exportedAt: at,
      );
      final parsed = ExportService.parseAndValidateJson(
        jsonStr,
        currentProjects: proj.projects,
        currentTransactions: inv.transactions,
        currentOrders: proc.orders,
      );
      expect(parsed.racks, isNotNull);
      expect(parsed.projectNodes!.any((n) => n.isPinned), isTrue);
      expect(parsed.customCatalogue!.length, equals(1));
      expect(parsed.settings!['showMinimap'], isTrue);
    });
  });

  group('R03.3 Compact UI, Headers, Minimap & Toolbar', () {
    testWidgets('Vault hides repeated brand strip, toggles minimap, expands toolbar',
        (tester) async {
      tester.view.physicalSize = const Size(720, 1600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final storage = await LocalStorageService.init();
      final settings = SettingsProvider(storage);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => InventoryProvider(storage)),
            ChangeNotifierProvider(create: (_) => ProjectProvider(storage)),
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider(create: (_) => WorkbenchProvider(storage)),
            ChangeNotifierProvider(create: (_) => ProcurementProvider(storage)),
            ChangeNotifierProvider(create: (_) => CatalogueProvider(storage)),
          ],
          child: MaterialApp(
            theme: AppTheme.obsidianTheme,
            home: const Scaffold(body: VaultScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Repeated brand strip MUST be absent on Vault
      expect(find.text('Obsidian Studio'), findsNothing);
      expect(find.text('Your hardware workbench'), findsNothing);

      // Minimap visible initially, then hidden cleanly via toggle
      expect(find.byKey(const ValueKey('vault-minimap')), findsOneWidget);
      await tester.tap(find.byIcon(Icons.map_rounded));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('vault-minimap')), findsNothing);
      expect(settings.showMinimap, isFalse);

      // Toolbar collapsed initially; tapping tune button expands Zoom In/Out
      expect(find.byTooltip('Open canvas tools'), findsOneWidget);
      await tester.tap(find.byTooltip('Open canvas tools'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Zoom in'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Settings retains EloRack | Obsidian Studio header; InventoryList & ComponentDetails Order More render',
        (tester) async {
      tester.view.physicalSize = const Size(640, 1360); // 320dp ultra-compact width!
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final storage = await LocalStorageService.init();
      final proc = ProcurementProvider(storage);
      await proc.placeOrder(
        drafts: const [
          PurchaseOrderItemDraft(
            componentId: SeedData.esp32Id,
            name: 'ESP32-WROOM-32D',
            quantity: 4,
          ),
        ],
      );

      Widget wrap(Widget child) => MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => InventoryProvider(storage)),
              ChangeNotifierProvider(create: (_) => ProjectProvider(storage)),
              ChangeNotifierProvider(create: (_) => SettingsProvider(storage)),
              ChangeNotifierProvider(create: (_) => WorkbenchProvider(storage)),
              ChangeNotifierProvider.value(value: proc),
              ChangeNotifierProvider(create: (_) => CatalogueProvider(storage)),
            ],
            child: MaterialApp(theme: AppTheme.obsidianTheme, home: child),
          );

      // Settings keeps brand header
      await tester.pumpWidget(wrap(const Scaffold(body: SettingsScreen())));
      await tester.pumpAndSettle();
      expect(find.text('Obsidian Studio'), findsOneWidget);

      // Inventory List screen renders cleanly
      await tester.pumpWidget(wrap(const InventoryListScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Inventory'), findsOneWidget);
      expect(find.text('ESP32-WROOM-32D'), findsOneWidget);

      // Component Details shows Order More + Incoming banner
      await tester.pumpWidget(
        wrap(const ComponentDetailsScreen(componentId: SeedData.esp32Id)),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.text('Order More'), findsOneWidget);
      expect(find.textContaining('Incoming · 4 units'), findsOneWidget);

      // CheckoutModeSheet renders Single & Multiple options
      await tester.pumpWidget(
        wrap(const Scaffold(body: CheckoutModeSheet(projectName: 'Smart Dustbin'))),
      );
      await tester.pumpAndSettle();
      expect(find.text('Single Component'), findsOneWidget);
      expect(find.text('Multiple Components'), findsOneWidget);
    });
  });
}
