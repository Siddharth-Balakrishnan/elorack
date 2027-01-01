import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elorack/app/theme.dart';
import 'package:elorack/core/assets/hardware_asset_registry.dart';
import 'package:elorack/core/assets/hardware_asset_resolver.dart';
import 'package:elorack/features/vault/canvas/workbench_layout_engine.dart';
import 'package:elorack/features/vault/vault_screen.dart';
import 'package:elorack/models/hardware_component.dart';
import 'package:elorack/providers/catalogue_provider.dart';
import 'package:elorack/providers/inventory_provider.dart';
import 'package:elorack/providers/procurement_provider.dart';
import 'package:elorack/providers/project_provider.dart';
import 'package:elorack/providers/settings_provider.dart';
import 'package:elorack/providers/workbench_provider.dart';
import 'package:elorack/screens/scan/scan_screen.dart';
import 'package:elorack/screens/settings/package_licenses_screen.dart';
import 'package:elorack/screens/vault/component_details_screen.dart';
import 'package:elorack/services/export_service.dart';
import 'package:elorack/services/local_storage_service.dart';
import 'package:elorack/services/seed_data.dart';
import 'package:elorack/services/spec_dictionary_service.dart';
import 'package:elorack/widgets/spec_picker_sheet.dart';
import 'package:elorack/widgets/spec_value_editor.dart';

Future<(
  LocalStorageService,
  InventoryProvider,
  ProjectProvider,
  SettingsProvider,
  WorkbenchProvider,
  ProcurementProvider,
  CatalogueProvider,
)> _initProviders() async {
  SharedPreferences.setMockInitialValues({});
  final storage = await LocalStorageService.init();
  final inv = InventoryProvider(storage);
  final proj = ProjectProvider(storage);
  final settings = SettingsProvider(storage);
  final wb = WorkbenchProvider(storage);
  final proc = ProcurementProvider(storage);
  final cat = CatalogueProvider(storage);
  return (storage, inv, proj, settings, wb, proc, cat);
}

Widget _wrap({
  required Widget child,
  required InventoryProvider inv,
  required ProjectProvider proj,
  required SettingsProvider settings,
  required WorkbenchProvider wb,
  required ProcurementProvider proc,
  required CatalogueProvider cat,
}) {
  return MultiProvider(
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
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await HardwareAssetRegistry.instance.ensureLoaded();
    await SpecDictionaryService.instance.ensureLoaded();
  });

  group('R03.1.1 Stability, Live Qty & Allocation Integrity', () {
    testWidgets(
      'Custom specification editor Cancel/Add repeatedly throws zero assertions',
      (tester) async {
        final (_, inv, proj, settings, wb, proc, cat) = await _initProviders();
        List<String>? lastResult;

        await tester.pumpWidget(
          _wrap(
            inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
            child: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () async {
                    lastResult = await SpecPickerSheet.show(
                      ctx,
                      categoryName: 'microcontrollers',
                    );
                  },
                  child: const Text('Open Picker'),
                ),
              ),
            ),
          ),
        );

        // Repeat Cancel flow 3 times — previously threw '_dependents.isEmpty'
        for (var i = 0; i < 3; i++) {
          await tester.tap(find.text('Open Picker'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Add custom specification'));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField).last, 'ESD Rating');
          await tester.tap(find.text('Cancel').last);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          // Dismiss picker
          await tester.tapAt(const Offset(10, 10));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        // Empty submission shows validation error without crashing
        await tester.tap(find.text('Open Picker'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add custom specification'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add').last);
        await tester.pumpAndSettle();
        expect(find.text('Enter a specification name.'), findsOneWidget);

        // Valid submission returns custom key cleanly
        await tester.enterText(find.byType(TextField).last, 'ESD Rating');
        await tester.tap(find.text('Add').last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(lastResult, equals(['ESD Rating']));
      },
    );

    testWidgets(
      'Component Details stepper updates immediately on live restock & ignores stale draft on metadata save',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(520, 1200);
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        final (_, inv, proj, settings, wb, proc, cat) = await _initProviders();
        final base = inv.getComponentById(SeedData.esp32Id)!;

        // Pump mounted ComponentDetailsScreen
        await tester.pumpWidget(
          _wrap(
            inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
            child: ComponentDetailsScreen(componentId: base.id),
          ),
        );
        await tester.pumpAndSettle();

        // Initially 12 total
        expect(find.text('${base.totalQuantity}'), findsWidgets);

        // External restock +5 while ComponentDetailsScreen stays mounted
        await inv.restockComponent(base.id, 5, note: 'Incoming box');
        await tester.pumpAndSettle();

        final expectedTotal = base.totalQuantity + 5;
        expect(inv.getComponentById(base.id)!.totalQuantity, expectedTotal);
        expect(find.text('$expectedTotal'), findsWidgets);

        // Scroll and tap Update component — must NOT revert stock!
        await tester.drag(find.byType(ListView).first, const Offset(0, -450));
        await tester.pumpAndSettle();
        final saveBtn = find.text('Update component');
        await tester.ensureVisible(saveBtn);
        await tester.pumpAndSettle();
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        expect(inv.getComponentById(base.id)!.totalQuantity, expectedTotal);
      },
    );

    test(
      'Allocation integrity detects unassigned units & reconciles non-destructively',
      () async {
        final (_, inv, proj, _, _, _, _) = await _initProviders();
        final nano = inv.getComponentById(SeedData.nanoId)!;
        // Simulate legacy phantom in-use (+1 above recorded allocations)
        await inv.replaceFromImport(
          inv.components.map((c) {
            if (c.id == nano.id) {
              return c.copyWith(inUseQuantity: c.inUseQuantity + 1);
            }
            return c;
          }).toList(),
          inv.transactions,
        );

        final report = inv.checkIntegrity(proj.projects);
        expect(report.isClean, isFalse);
        expect(report.unassignedUnits, 1);
        expect(report.mismatches.single.component.id, nano.id);

        // Explicit reconciliation logs audit & restores clean invariant
        final fixed = await inv.reconcileAllAllocations(proj.projects);
        expect(fixed, 1);
        expect(inv.checkIntegrity(proj.projects).isClean, isTrue);
      },
    );
  });

  group('R03.1.2 Rack Management & Canvas Controls', () {
    test(
      'Explicit rack creation & assignment keeps OLED Display out of Microcontrollers',
      () async {
        final (_, inv, _, _, wb, _, _) = await _initProviders();
        final rackE = await wb.createRack(code: 'Rack E', name: 'Displays');
        expect(rackE.rackId, 'rack-e');

        final oled = HardwareComponent(
          id: 'comp-oled-test',
          name: 'SSD1306 OLED Display',
          sku: 'DSP-OLED-096',
          subtitle: '0.96 inch I2C OLED',
          category: ComponentCategory.displays,
          totalQuantity: 4,
          physicalLocation: 'Bin A1 · S1', // deliberately misleading legacy default
          rackId: rackE.rackId,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        await inv.addComponent(oled);

        expect(oled.effectiveRackId, 'rack-e');
        final layout = WorkbenchLayoutEngine.compute(
          components: inv.components,
          projects: const [],
          preferredRacks: wb.racks,
          preferredProjectNodes: const [],
          userAnnotations: const [],
          pendingOrders: const [],
        );
        expect(layout.componentIdsByRack['rack-e'], contains('comp-oled-test'));
        expect(
          layout.componentIdsByRack['rack-a']?.contains('comp-oled-test') ?? false,
          isFalse,
        );
      },
    );

    test(
      'Auto Arrange preserves pinned racks/nodes with Keep Pinned and resets all with Reset All',
      () async {
        final (_, inv, proj, _, wb, _, _) = await _initProviders();
        await wb.moveRack('rack-a', -180, -60, pin: true);

        final (keptRacks, _) = WorkbenchLayoutEngine.autoArrange(
          components: inv.components,
          projects: proj.projects,
          existingRacks: wb.racks,
          existingProjects: wb.projectNodes,
          resetPins: false,
        );
        final keptA = keptRacks.firstWhere((r) => r.rackId == 'rack-a');
        expect(keptA.x, -180);
        expect(keptA.y, -60);
        expect(keptA.isPinned, isTrue);

        final (resetRacks, resetProjs) = WorkbenchLayoutEngine.autoArrange(
          components: inv.components,
          projects: proj.projects,
          existingRacks: wb.racks,
          existingProjects: wb.projectNodes,
          resetPins: true,
        );
        expect(resetRacks.any((r) => r.isPinned), isFalse);
        expect(resetProjs.any((n) => n.isPinned), isFalse);
      },
    );

    testWidgets('Vault Show Projects toggle hides project nodes cleanly', (tester) async {
      final (_, inv, proj, settings, wb, proc, cat) = await _initProviders();
      await tester.pumpWidget(
        _wrap(
          inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
          child: const VaultScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('vault-project-proj-smart-garden-iot')), findsOneWidget);

      await settings.setShowProjects(false);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('vault-project-proj-smart-garden-iot')), findsNothing);
      expect(settings.showProjects, isFalse);
    });
  });

  group('R03.1.3 Duplicate Detection & Distinguishable Illustrations', () {
    test('Detects duplicate names & SKUs without auto-merging', () async {
      final (_, inv, _, _, _, _, _) = await _initProviders();
      final byName = inv.findDuplicateCandidates(
        name: 'ESP32-WROOM-32D',
        sku: 'UNIQUE-999',
        category: ComponentCategory.microcontrollers,
      );
      expect(byName, isNotEmpty);
      expect(byName.first.component.id, SeedData.esp32Id);

      final bySku = inv.findDuplicateCandidates(
        name: 'Renamed Board',
        sku: 'MCU-ESP32-32D',
      );
      expect(bySku, isNotEmpty);
      expect(bySku.first.score, 100);
    });

    test('HardwareAssetResolver produces distinct procedural kinds for common hardware', () {
      String kindFor(String name, ComponentCategory cat) =>
          HardwareAssetResolver.resolveByFields(
            name: name,
            sku: 'TEST',
            category: cat,
          ).proceduralKind ??
          '';

      final kinds = {
        kindFor('Arduino Uno R3', ComponentCategory.microcontrollers),
        kindFor('Arduino Mega 2560 R3', ComponentCategory.microcontrollers),
        kindFor('Raspberry Pi Pico', ComponentCategory.microcontrollers),
        kindFor('Raspberry Pi Pico W', ComponentCategory.microcontrollers),
        kindFor('SSD1306 OLED Display', ComponentCategory.displays),
        kindFor('Ceramic Capacitor 100nF', ComponentCategory.passives),
        kindFor('Electrolytic Capacitor 470uF', ComponentCategory.passives),
        kindFor('DuPont Jumper Wires', ComponentCategory.misc),
      };
      expect(kinds.length, 8);
    });
  });

  group('R03.1.4 Procurement Order Deletion & R03.1.8 Backup v5', () {
    test('Deletes unreceived order safely and blocks deletion of received order', () async {
      final (_, inv, _, _, _, proc, _) = await _initProviders();
      final baseEsp = inv.getComponentById(SeedData.esp32Id)!.totalQuantity;

      final pending = await proc.placeOrder(
        drafts: const [
          PurchaseOrderItemDraft(
            componentId: SeedData.esp32Id,
            name: 'ESP32-WROOM-32D',
            quantity: 4,
          ),
        ],
        vendor: 'Robu.in',
      );
      expect(proc.incomingQuantityForComponent(SeedData.esp32Id), 4);

      await proc.deletePendingOrder(pending.id);
      expect(proc.incomingQuantityForComponent(SeedData.esp32Id), 0);
      expect(inv.getComponentById(SeedData.esp32Id)!.totalQuantity, baseEsp);

      // Offline / received order cannot be deleted destructively
      final offline = await proc.recordOfflinePurchase(
        inventory: inv,
        drafts: const [
          PurchaseOrderItemDraft(
            componentId: SeedData.esp32Id,
            name: 'ESP32-WROOM-32D',
            quantity: 2,
          ),
        ],
        vendor: 'Local Shop',
      );
      expect(
        () => proc.deletePendingOrder(offline.id),
        throwsA(isA<Exception>()),
      );
    });

    test('JSON Backup v5 explicitly preserves isPinned and showProjects round-trip', () async {
      final (_, inv, proj, settings, wb, proc, cat) = await _initProviders();
      await wb.moveRack('rack-a', -40, 20, pin: true);
      await wb.moveProjectNode('proj-smart-garden-iot', 520, 140, pin: false);
      await settings.setShowProjects(false);

      final raw = ExportService.exportAsJson(
        inv.components,
        projects: proj.projects,
        transactions: inv.transactions,
        orders: proc.orders,
        racks: wb.racks,
        projectNodes: wb.projectNodes,
        annotations: wb.annotations,
        customCatalogue: cat.customEntries,
        settings: settings.toBackupJson(),
      );
      final map = jsonDecode(raw) as Map<String, dynamic>;
      expect(map['schemaVersion'], 5);
      final racksJson = map['racks'] as List;
      expect(racksJson.every((r) => (r as Map).containsKey('isPinned')), isTrue);
      final pnodesJson = map['projectNodes'] as List;
      expect(pnodesJson.every((n) => (n as Map).containsKey('isPinned')), isTrue);
      expect((map['settings'] as Map)['showProjects'], isFalse);

      final parsed = ExportService.parseAndValidateJson(
        raw,
        currentProjects: proj.projects,
        currentTransactions: inv.transactions,
        currentOrders: proc.orders,
      );
      expect(parsed.racks!.firstWhere((r) => r.rackId == 'rack-a').isPinned, isTrue);
      expect(parsed.settings!['showProjects'], isFalse);
    });

    test('Existing Rev_5 physical-device backup parses cleanly without dropping unassigned units', () {
      final file = File('Dev_SS/Rev_5/elorack_backup_2027-01-01_15-23-16.json');
      if (!file.existsSync()) return;
      final raw = file.readAsStringSync();
      final parsed = ExportService.parseAndValidateJson(
        raw,
        currentProjects: const [],
        currentTransactions: const [],
      );
      final total = parsed.components.fold(0, (s, c) => s + c.totalQuantity);
      final inUse = parsed.components.fold(0, (s, c) => s + c.inUseQuantity);
      expect(total, 111);
      expect(inUse, 19); // preserved instead of silently wiped!
    });
  });

  group('R03.1.5 / R03.1.6 / R03.1.7 UI Refinement Checks', () {
    testWidgets('Scan Manual Entry contains no debug SKU section', (tester) async {
      final (_, inv, proj, settings, wb, proc, cat) = await _initProviders();
      await tester.pumpWidget(
        _wrap(
          inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
          child: const ScanScreen(isTabActive: false),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Manual Entry'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('QUICK-TEST INVENTORY SKUS'), findsNothing);
    });

    testWidgets('SpecValueEditor uses inline unit chips for SRAM without DropdownButton', (tester) async {
      final (_, inv, proj, settings, wb, proc, cat) = await _initProviders();
      await tester.pumpWidget(
        _wrap(
          inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
          child: const SpecValueEditorSheet(specKey: 'SRAM', initialValue: '256 KB'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DropdownButtonFormField<String>), findsNothing);
      expect(find.text('KB'), findsOneWidget);
      expect(find.text('MB'), findsOneWidget);
    });

    testWidgets('PackageLicensesScreen renders searchable Obsidian Studio license browser', (tester) async {
      final (_, inv, proj, settings, wb, proc, cat) = await _initProviders();
      await tester.pumpWidget(
        _wrap(
          inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
          child: const PackageLicensesScreen(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Package Licenses'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
    });
  });
}
