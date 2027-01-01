import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elorack/app/theme.dart';
import 'package:elorack/core/assets/hardware_asset_registry.dart';
import 'package:elorack/core/widgets/studio_navigation.dart';
import 'package:elorack/features/vault/canvas/workbench_layout_engine.dart';
import 'package:elorack/features/vault/vault_screen.dart';
import 'package:elorack/models/hardware_component.dart';
import 'package:elorack/models/purchase_order.dart';
import 'package:elorack/providers/catalogue_provider.dart';
import 'package:elorack/providers/inventory_provider.dart';
import 'package:elorack/providers/procurement_provider.dart';
import 'package:elorack/providers/project_provider.dart';
import 'package:elorack/providers/settings_provider.dart';
import 'package:elorack/providers/workbench_provider.dart';
import 'package:elorack/screens/projects/project_profile_screen.dart';
import 'package:elorack/screens/projects/projects_hub_screen.dart';
import 'package:elorack/screens/vault/component_details_screen.dart';
import 'package:elorack/services/export_service.dart';
import 'package:elorack/services/local_storage_service.dart';
import 'package:elorack/services/seed_data.dart';
import 'package:elorack/widgets/low_stock_sheet.dart';

void _assertNoOverlaps(ResolvedWorkbenchLayout layout, {String context = ''}) {
  final rackEntries = layout.rackRects.entries.toList();
  for (var i = 0; i < rackEntries.length; i++) {
    for (var j = i + 1; j < rackEntries.length; j++) {
      expect(
        rackEntries[i].value.overlaps(rackEntries[j].value),
        isFalse,
        reason:
            '[$context] Rack ${rackEntries[i].key} overlaps ${rackEntries[j].key}: '
            '${rackEntries[i].value} vs ${rackEntries[j].value}',
      );
    }
  }

  // Project nodes must never overlap racks or other project nodes
  final projEntries = layout.projectRects.entries.toList();
  for (var i = 0; i < projEntries.length; i++) {
    for (final r in rackEntries) {
      expect(
        projEntries[i].value.overlaps(r.value),
        isFalse,
        reason:
            '[$context] Project ${projEntries[i].key} overlaps rack ${r.key}: '
            '${projEntries[i].value} vs ${r.value}',
      );
    }
    for (var j = i + 1; j < projEntries.length; j++) {
      expect(
        projEntries[i].value.overlaps(projEntries[j].value),
        isFalse,
        reason:
            '[$context] Project ${projEntries[i].key} overlaps ${projEntries[j].key}',
      );
    }
  }

  // Procurement sticky notes must never overlap racks, components, projects, or each other
  for (var i = 0; i < layout.procurementStickies.length; i++) {
    final s = layout.procurementStickies[i];
    for (final r in rackEntries) {
      expect(
        s.rect.overlaps(r.value),
        isFalse,
        reason: '[$context] Procurement sticky overlaps rack ${r.key}',
      );
    }
    for (final p in projEntries) {
      expect(
        s.rect.overlaps(p.value),
        isFalse,
        reason: '[$context] Procurement sticky overlaps project ${p.key}',
      );
    }
    for (var j = i + 1; j < layout.procurementStickies.length; j++) {
      expect(
        s.rect.overlaps(layout.procurementStickies[j].rect),
        isFalse,
        reason: '[$context] Two procurement stickies overlap',
      );
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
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
    await HardwareAssetRegistry.instance.ensureLoaded();
  });

  group('R02 Reactive Workbench Layout Engine', () {
    late LocalStorageService storage;
    late InventoryProvider inventory;
    late ProjectProvider projects;
    late WorkbenchProvider workbench;
    late ProcurementProvider procurement;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      storage = await LocalStorageService.init();
      inventory = InventoryProvider(storage);
      projects = ProjectProvider(storage);
      workbench = WorkbenchProvider(storage);
      procurement = ProcurementProvider(storage);
    });

    test('Arduino Uno R3 added to Rack A expands Rack A with zero overlaps',
        () async {
      final before = WorkbenchLayoutEngine.compute(
        components: inventory.components,
        projects: projects.projects,
        preferredRacks: workbench.racks,
        preferredProjectNodes: workbench.projectNodes,
        userAnnotations: workbench.annotations,
        pendingOrders: procurement.pendingOrders,
      );
      _assertNoOverlaps(before, context: 'before');
      final rackABefore = before.rackRects['rack-a']!;

      // Exact reported regression: add Arduino Uno R3 to Rack A
      final uno = HardwareComponent(
        id: 'arduino-uno-r3-reg',
        name: 'Arduino Uno R3',
        sku: 'MCU-UNO-R3',
        subtitle: 'ATmega328P Dev Board',
        category: ComponentCategory.microcontrollers,
        totalQuantity: 3,
        physicalLocation: 'Bin A3 · S1',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await inventory.addComponent(uno);

      final after = WorkbenchLayoutEngine.compute(
        components: inventory.components,
        projects: projects.projects,
        preferredRacks: workbench.racks,
        preferredProjectNodes: workbench.projectNodes,
        userAnnotations: workbench.annotations,
        pendingOrders: procurement.pendingOrders,
      );
      _assertNoOverlaps(after, context: 'after-add-uno');

      final rackAAfter = after.rackRects['rack-a']!;
      expect(rackAAfter.height, greaterThan(rackABefore.height));
      expect(after.componentRects.containsKey(uno.id), isTrue);
      expect(after.edges.length, equals(before.edges.length));

      // Delete Uno R3 and ensure layout contracts cleanly with zero overlaps
      await inventory.deleteComponent(uno.id);
      final removed = WorkbenchLayoutEngine.compute(
        components: inventory.components,
        projects: projects.projects,
        preferredRacks: workbench.racks,
        preferredProjectNodes: workbench.projectNodes,
        userAnnotations: workbench.annotations,
        pendingOrders: procurement.pendingOrders,
      );
      _assertNoOverlaps(removed, context: 'after-remove-uno');
      expect(removed.rackRects['rack-a']!.height, equals(rackABefore.height));
    });

    test('Adding a brand new rack places it with zero overlap', () async {
      final powerPart = HardwareComponent(
        id: 'lm2596-reg',
        name: 'LM2596 Buck Module',
        sku: 'PWR-LM2596',
        subtitle: 'DC-DC Step Down',
        category: ComponentCategory.power,
        totalQuantity: 5,
        physicalLocation: 'Bin F1 · S1',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await inventory.addComponent(powerPart);

      final layout = WorkbenchLayoutEngine.compute(
        components: inventory.components,
        projects: projects.projects,
        preferredRacks: workbench.racks,
        preferredProjectNodes: workbench.projectNodes,
        userAnnotations: workbench.annotations,
        pendingOrders: procurement.pendingOrders,
      );
      expect(layout.rackRects.containsKey('rack-f'), isTrue);
      _assertNoOverlaps(layout, context: 'new-rack-f');
    });

    test('Procurement sticky notes auto-generate, aggregate, and clear',
        () async {
      final o1 = await procurement.placeOrder(
        drafts: [
          const PurchaseOrderItemDraft(
            componentId: SeedData.w5500Id,
            name: 'W5500 Ethernet Module',
            quantity: 5,
          ),
        ],
        vendor: 'Robu.in',
        expectedDeliveryDate: DateTime(2027, 1, 5),
      );
      var layout = WorkbenchLayoutEngine.compute(
        components: inventory.components,
        projects: projects.projects,
        preferredRacks: workbench.racks,
        preferredProjectNodes: workbench.projectNodes,
        userAnnotations: workbench.annotations,
        pendingOrders: procurement.pendingOrders,
      );
      _assertNoOverlaps(layout, context: 'single-order-sticky');
      expect(layout.procurementStickies.length, equals(1));
      expect(layout.procurementStickies.first.displayText, 'Ordered\n5 more!');

      // Second order for same component aggregates into ONE sticky note
      await procurement.placeOrder(
        drafts: [
          const PurchaseOrderItemDraft(
            componentId: SeedData.w5500Id,
            name: 'W5500 Ethernet Module',
            quantity: 3,
          ),
        ],
        vendor: 'Digi-Key',
      );
      layout = WorkbenchLayoutEngine.compute(
        components: inventory.components,
        projects: projects.projects,
        preferredRacks: workbench.racks,
        preferredProjectNodes: workbench.projectNodes,
        userAnnotations: workbench.annotations,
        pendingOrders: procurement.pendingOrders,
      );
      _assertNoOverlaps(layout, context: 'aggregated-sticky');
      expect(layout.procurementStickies.length, equals(1));
      expect(
        layout.procurementStickies.first.displayText,
        '8 incoming\n2 orders',
      );

      // Receive o1 in full -> only 3 remain incoming
      await procurement.receiveOrderItems(
        orderId: o1.id,
        receiptId: 'rcpt-1',
        receivedByItemId: {o1.items.first.id: 5},
        inventory: inventory,
      );
      layout = WorkbenchLayoutEngine.compute(
        components: inventory.components,
        projects: projects.projects,
        preferredRacks: workbench.racks,
        preferredProjectNodes: workbench.projectNodes,
        userAnnotations: workbench.annotations,
        pendingOrders: procurement.pendingOrders,
      );
      expect(layout.procurementStickies.length, equals(1));
      expect(layout.procurementStickies.first.incomingQty, equals(3));

      // Cancel second order -> sticky clears completely
      final o2 = procurement.pendingOrders.first;
      await procurement.cancelOrder(o2.id);
      layout = WorkbenchLayoutEngine.compute(
        components: inventory.components,
        projects: projects.projects,
        preferredRacks: workbench.racks,
        preferredProjectNodes: workbench.projectNodes,
        userAnnotations: workbench.annotations,
        pendingOrders: procurement.pendingOrders,
      );
      expect(layout.procurementStickies, isEmpty);
    });

    test('Scalability: 10 racks, 100 components compute fast with zero rack overlap',
        () {
      final now = DateTime.now();
      final comps = <HardwareComponent>[];
      for (var r = 0; r < 10; r++) {
        final letter = String.fromCharCode('A'.codeUnitAt(0) + r);
        for (var i = 0; i < 10; i++) {
          comps.add(HardwareComponent(
            id: 'c-$r-$i',
            name: 'Part $letter-$i',
            sku: 'SKU-$letter-$i',
            subtitle: 'Test part',
            category: ComponentCategory.values[r % ComponentCategory.values.length],
            totalQuantity: 10,
            physicalLocation: 'Bin $letter${i + 1} · S1',
            createdAt: now,
            updatedAt: now,
          ));
        }
      }
      final sw = Stopwatch()..start();
      final layout = WorkbenchLayoutEngine.compute(
        components: comps,
        projects: const [],
        preferredRacks: const [],
        preferredProjectNodes: const [],
        userAnnotations: const [],
        pendingOrders: const [],
      );
      sw.stop();
      expect(layout.racks.length, equals(10));
      expect(layout.componentRects.length, equals(100));
      _assertNoOverlaps(layout, context: 'scale-10x10');
      expect(sw.elapsedMilliseconds, lessThan(250));
    });
  });

  group('R02 Procurement Core & Persistence Invariants', () {
    late LocalStorageService storage;
    late InventoryProvider inventory;
    late ProjectProvider projects;
    late ProcurementProvider procurement;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      storage = await LocalStorageService.init();
      inventory = InventoryProvider(storage);
      projects = ProjectProvider(storage);
      procurement = ProcurementProvider(storage);
    });

    test('Place, partial receive, idempotency guard, full receive, and cancel',
        () async {
      final w5500Before = inventory.getComponentById(SeedData.w5500Id)!;
      final startTotal = w5500Before.totalQuantity;
      final startAvail = w5500Before.availableQuantity;

      final order = await procurement.placeOrder(
        drafts: [
          const PurchaseOrderItemDraft(
            componentId: SeedData.w5500Id,
            name: 'W5500 Ethernet Module',
            quantity: 5,
            unitCost: 240.0,
          ),
        ],
        vendor: 'Robu.in',
        externalOrderReference: 'RB-2048',
      );

      // Physical stock MUST NOT change on order placement
      final afterPlace = inventory.getComponentById(SeedData.w5500Id)!;
      expect(afterPlace.totalQuantity, equals(startTotal));
      expect(afterPlace.availableQuantity, equals(startAvail));
      expect(procurement.incomingQuantityForComponent(SeedData.w5500Id), 5);

      // Partial receive of 2 units with idempotency receiptId
      await procurement.receiveOrderItems(
        orderId: order.id,
        receiptId: 'rcpt-partial-1',
        receivedByItemId: {order.items.first.id: 2},
        inventory: inventory,
      );
      // Duplicate call with same receiptId must be ignored!
      await procurement.receiveOrderItems(
        orderId: order.id,
        receiptId: 'rcpt-partial-1',
        receivedByItemId: {order.items.first.id: 2},
        inventory: inventory,
      );

      final afterPartial = inventory.getComponentById(SeedData.w5500Id)!;
      expect(afterPartial.totalQuantity, equals(startTotal + 2));
      expect(afterPartial.availableQuantity, equals(startAvail + 2));
      expect(procurement.incomingQuantityForComponent(SeedData.w5500Id), 3);
      expect(
        procurement.getOrderById(order.id)!.status,
        OrderStatus.partiallyReceived,
      );

      // Trying to receive more than outstanding throws
      expect(
        () => procurement.receiveOrderItems(
          orderId: order.id,
          receiptId: 'rcpt-too-many',
          receivedByItemId: {order.items.first.id: 4},
          inventory: inventory,
        ),
        throwsException,
      );

      // Receive remaining 3 units
      await procurement.receiveOrderItems(
        orderId: order.id,
        receiptId: 'rcpt-final-1',
        receivedByItemId: {order.items.first.id: 3},
        inventory: inventory,
      );
      final afterFull = inventory.getComponentById(SeedData.w5500Id)!;
      expect(afterFull.totalQuantity, equals(startTotal + 5));
      expect(procurement.incomingQuantityForComponent(SeedData.w5500Id), 0);
      expect(procurement.getOrderById(order.id)!.status, OrderStatus.received);

      // Offline purchase immediately adds physical stock with NO pending sticky
      final beforeOffline = inventory.getComponentById(SeedData.esp32Id)!;
      final offlineOrder = await procurement.recordOfflinePurchase(
        inventory: inventory,
        drafts: [
          const PurchaseOrderItemDraft(
            componentId: SeedData.esp32Id,
            name: 'ESP32-WROOM-32D',
            quantity: 2,
            unitCost: 310.0,
          ),
        ],
        vendor: 'SP Road Electronics',
      );
      expect(offlineOrder.isOfflinePurchase, isTrue);
      expect(offlineOrder.status, OrderStatus.received);
      expect(
        inventory.getComponentById(SeedData.esp32Id)!.totalQuantity,
        equals(beforeOffline.totalQuantity + 2),
      );
      expect(procurement.incomingQuantityForComponent(SeedData.esp32Id), 0);

      // Reload from persistence
      final reloaded = ProcurementProvider(storage);
      expect(reloaded.orders.length, equals(2));
      expect(reloaded.receivedOrdersCount, equals(2));

      // JSON export v3 round-trip preserves orders
      final jsonStr = ExportService.exportAsJson(
        inventory.components,
        projects: projects.projects,
        transactions: inventory.transactions,
        orders: procurement.orders,
      );
      final payload = ExportService.parseAndValidateJson(
        jsonStr,
        currentProjects: projects.projects,
        currentTransactions: inventory.transactions,
        currentOrders: procurement.orders,
      );
      expect(payload.orders.length, equals(2));
      expect(payload.orders.any((o) => o.isOfflinePurchase), isTrue);

      // Backwards-compatible v2 export (no orders key) preserves currentOrders
      final map = jsonDecode(jsonStr) as Map<String, dynamic>..remove('orders');
      final legacyPayload = ExportService.parseAndValidateJson(
        jsonEncode(map),
        currentProjects: projects.projects,
        currentTransactions: inventory.transactions,
        currentOrders: procurement.orders,
      );
      expect(legacyPayload.orders.length, equals(2));
    });
  });

  group('R02 Offline Hardware Component Catalogue', () {
    late LocalStorageService storage;
    late CatalogueProvider catalogue;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      storage = await LocalStorageService.init();
      catalogue = CatalogueProvider(storage);
      final raw = await File('assets/catalogue/component_catalogue.json')
          .readAsString();
      catalogue.loadBundledFromJson(raw);
    });

    test('Contains >= 1,000 unique verified entries and supports fuzzy lookup',
        () async {
      expect(catalogue.bundledCount, greaterThanOrEqualTo(1000));

      // Exact name lookup
      final unoHits = catalogue.search('Arduino Uno R3');
      expect(unoHits.first.name, equals('Arduino Uno R3'));

      // Fuzzy misspelling: "Ardiuno R3"
      final fuzzyHits = catalogue.search('Ardiuno R3');
      final fuzzyNames = fuzzyHits.take(6).map((e) => e.name).toList();
      expect(fuzzyNames, contains('Arduino Uno R3'));
      expect(fuzzyNames, contains('Arduino Nano R3'));

      // Bare ESP32-WROOM-32D vs DevKit V1 must remain distinct entries
      final espHits = catalogue.search('ESP32');
      final espNames = espHits.map((e) => e.name).toList();
      expect(espNames, contains('ESP32-WROOM-32D'));
      expect(espNames, contains('ESP32 DevKit V1'));

      // Custom entry persists in separate storage key without mutating bundled count
      final prevBundled = catalogue.bundledCount;
      await catalogue.addCustomEntry(
        name: 'Custom Bench Power Filter Rev B',
        category: 'power',
        tags: const ['filter', 'bench'],
      );
      expect(catalogue.bundledCount, equals(prevBundled));
      expect(catalogue.customCount, equals(1));
      final reloaded = CatalogueProvider(storage);
      expect(reloaded.customCount, equals(1));
      expect(
        reloaded.search('Power Filter Rev B').first.name,
        equals('Custom Bench Power Filter Rev B'),
      );
    });
  });

  group('R02 Widget Navigation, Credits Toggle & Compact Layout', () {
    late LocalStorageService storage;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      storage = await LocalStorageService.init();
    });

    testWidgets(
        'Tapping Smart Garden IoT project node in Vault opens Project Profile & preserves viewport on pop',
        (tester) async {
      tester.view.physicalSize = const Size(852, 1846);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: VaultScreen()),
          ),
          GoRoute(
            path: '/project/:id',
            builder: (_, state) => ProjectProfileScreen(
              projectId: state.pathParameters['id']!,
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => InventoryProvider(storage)),
            ChangeNotifierProvider(create: (_) => ProjectProvider(storage)),
            ChangeNotifierProvider(create: (_) => SettingsProvider(storage)),
            ChangeNotifierProvider(create: (_) => WorkbenchProvider(storage)),
            ChangeNotifierProvider(create: (_) => ProcurementProvider(storage)),
            ChangeNotifierProvider(create: (_) => CatalogueProvider(storage)),
          ],
          child: MaterialApp.router(
            theme: AppTheme.obsidianTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final ivBefore = tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
      final matrixBefore = ivBefore.transformationController!.value.clone();

      final projectNodeFinder = find.byKey(
        const ValueKey('vault-project-${SeedData.gardenProjectId}'),
      );
      expect(projectNodeFinder, findsOneWidget);

      await tester.tap(projectNodeFinder);
      await tester.pumpAndSettle();

      expect(find.byType(ProjectProfileScreen), findsOneWidget);
      expect(find.text('Smart Garden IoT'), findsWidgets);
      // Arbitrary hardcoded HEALTH metric must NOT be displayed on Project Profile
      expect(find.text('HEALTH'), findsNothing);

      // Pop back to Vault and verify exact viewport transform is preserved
      router.pop();
      await tester.pumpAndSettle();
      expect(find.byType(VaultScreen), findsOneWidget);
      final ivAfter = tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
      expect(ivAfter.transformationController!.value, equals(matrixBefore));
      expect(projectNodeFinder, findsOneWidget);
    });

    testWidgets(
        'Project node remains tappable after adding Arduino Uno R3 to Rack A',
        (tester) async {
      tester.view.physicalSize = const Size(852, 1846);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final inventory = InventoryProvider(storage);
      await inventory.addComponent(HardwareComponent(
        id: 'arduino-uno-r3-tap',
        name: 'Arduino Uno R3',
        sku: 'MCU-UNO-R3-TAP',
        subtitle: 'ATmega328P Dev Board',
        category: ComponentCategory.microcontrollers,
        totalQuantity: 3,
        physicalLocation: 'Bin A3 · S1',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ));

      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: VaultScreen()),
          ),
          GoRoute(
            path: '/project/:id',
            builder: (_, state) => ProjectProfileScreen(
              projectId: state.pathParameters['id']!,
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: inventory),
            ChangeNotifierProvider(create: (_) => ProjectProvider(storage)),
            ChangeNotifierProvider(create: (_) => SettingsProvider(storage)),
            ChangeNotifierProvider(create: (_) => WorkbenchProvider(storage)),
            ChangeNotifierProvider(create: (_) => ProcurementProvider(storage)),
            ChangeNotifierProvider(create: (_) => CatalogueProvider(storage)),
          ],
          child: MaterialApp.router(
            theme: AppTheme.obsidianTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Use the independent Focus button so the displaced project node is inside the viewport
      await tester.tap(find.byIcon(Icons.center_focus_strong_rounded));
      await tester.pumpAndSettle();

      final projectNodeFinder = find.byKey(
        const ValueKey('vault-project-${SeedData.gardenProjectId}'),
      );
      expect(projectNodeFinder, findsOneWidget);
      await tester.tap(projectNodeFinder);
      await tester.pumpAndSettle();
      expect(find.byType(ProjectProfileScreen), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      expect(find.byType(VaultScreen), findsOneWidget);
    });

    testWidgets(
        'Global Show illustration credits toggle hides taped card on Component Details',
        (tester) async {
      tester.view.physicalSize = const Size(720, 1600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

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
            home: const ComponentDetailsScreen(componentId: SeedData.esp32Id),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify all 4 tab labels are present without crashing or overflowing at 360dp
      expect(find.text('Overview'), findsOneWidget);
      expect(find.text('Specs'), findsOneWidget);
      expect(find.text('Usage'), findsOneWidget);
      expect(find.text('History'), findsOneWidget);

      // Credits card visible by default
      await tester.drag(find.byType(ListView).first, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.text('Illustration credits'), findsOneWidget);

      // Toggle off -> card removed immediately and persisted
      await settings.setShowIllustrationCredits(false);
      await tester.pumpAndSettle();
      expect(find.text('Illustration credits'), findsNothing);

      final reloadedSettings = SettingsProvider(storage);
      expect(reloadedSettings.showIllustrationCredits, isFalse);
    });

    testWidgets(
        'Projects dashboard at 360dp compact width shows status, priority, date & counts without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(720, 1600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => InventoryProvider(storage)),
            ChangeNotifierProvider(create: (_) => ProjectProvider(storage)),
            ChangeNotifierProvider(create: (_) => SettingsProvider(storage)),
            ChangeNotifierProvider(create: (_) => WorkbenchProvider(storage)),
            ChangeNotifierProvider(create: (_) => ProcurementProvider(storage)),
            ChangeNotifierProvider(create: (_) => CatalogueProvider(storage)),
          ],
          child: MaterialApp(
            theme: AppTheme.obsidianTheme,
            home: Scaffold(
              extendBody: true,
              body: const ProjectsHubScreen(),
              bottomNavigationBar: StudioNavigationDock(
                currentIndex: 1,
                onTabSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Smart Garden IoT'), findsOneWidget);
      expect(find.text('In Progress'), findsWidgets);
      expect(find.text('High'), findsWidgets);
      expect(find.text('Medium'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('LowStockSheet renders cleanly at 360dp width', (tester) async {
      tester.view.physicalSize = const Size(720, 1600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => InventoryProvider(storage)),
            ChangeNotifierProvider(create: (_) => ProjectProvider(storage)),
            ChangeNotifierProvider(create: (_) => SettingsProvider(storage)),
            ChangeNotifierProvider(create: (_) => WorkbenchProvider(storage)),
            ChangeNotifierProvider(create: (_) => ProcurementProvider(storage)),
            ChangeNotifierProvider(create: (_) => CatalogueProvider(storage)),
          ],
          child: MaterialApp(
            theme: AppTheme.obsidianTheme,
            home: const Scaffold(body: LowStockSheet()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Low Stock Alerts'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
