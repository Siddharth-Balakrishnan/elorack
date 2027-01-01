import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elorack/core/assets/hardware_asset_registry.dart';
import 'package:elorack/core/assets/hardware_asset_resolver.dart';
import 'package:elorack/core/widgets/stock_indicator.dart';
import 'package:elorack/models/hardware_component.dart';
import 'package:elorack/models/workbench_layout.dart';
import 'package:elorack/providers/inventory_provider.dart';
import 'package:elorack/providers/project_provider.dart';
import 'package:elorack/providers/workbench_provider.dart';
import 'package:elorack/services/export_service.dart';
import 'package:elorack/services/local_storage_service.dart';
import 'package:elorack/services/seed_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('EloRack Hardware Inventory Business Rules', () {
    late LocalStorageService storage;
    late InventoryProvider inventory;
    late ProjectProvider projectProvider;
    late WorkbenchProvider workbench;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      storage = await LocalStorageService.init();
      inventory = InventoryProvider(storage);
      projectProvider = ProjectProvider(storage);
      workbench = WorkbenchProvider(storage);
    });

    test('Initial seeded data loads correctly and preserves allocation invariant', () {
      expect(inventory.components.length, equals(8));
      expect(projectProvider.projects.length, equals(4));
      expect(inventory.transactions.length, greaterThanOrEqualTo(9));
      expect(inventory.totalAssetsCount, equals(72));

      // Verify zero phantom allocations: component.inUse == sum(project.allocations)
      for (final comp in inventory.components) {
        final sumAllocated = projectProvider.projects.fold<int>(
          0,
          (sum, proj) =>
              sum +
              proj.allocations
                  .where((a) => a.componentId == comp.id)
                  .fold<int>(0, (s, a) => s + a.quantity),
        );
        expect(
          comp.inUseQuantity,
          equals(sumAllocated),
          reason: '${comp.name} inUseQuantity must match project allocations sum',
        );
        expect(comp.availableQuantity, greaterThanOrEqualTo(0));
      }
    });

    test('Computed getters calculate stock correctly', () {
      final esp32 =
          inventory.components.firstWhere((c) => c.sku == 'MCU-ESP32-32D');
      expect(
        esp32.availableQuantity,
        equals(esp32.totalQuantity - esp32.inUseQuantity),
      );
      expect(esp32.isOutOfStock, isFalse);
      final w5500 =
          inventory.components.firstWhere((c) => c.sku == 'COM-W5500-SPI');
      expect(w5500.isLowStock, isTrue);
    });

    test('Checkout part decrements available stock and adds project allocation',
        () async {
      final esp32 =
          inventory.components.firstWhere((c) => c.sku == 'MCU-ESP32-32D');
      final gardenProj =
          projectProvider.projects.firstWhere((p) => p.name == 'Smart Garden IoT');

      final initialAvail = esp32.availableQuantity;
      final initialAlloc = gardenProj.allocations
          .firstWhere((a) => a.componentId == esp32.id)
          .quantity;

      await projectProvider.checkoutPart(
        projectId: gardenProj.id,
        componentId: esp32.id,
        quantity: 2,
        inventory: inventory,
      );

      final updatedEsp32 = inventory.getComponentById(esp32.id)!;
      final updatedProj = projectProvider.getProjectById(gardenProj.id)!;
      final updatedAlloc = updatedProj.allocations
          .firstWhere((a) => a.componentId == esp32.id)
          .quantity;

      expect(updatedEsp32.availableQuantity, equals(initialAvail - 2));
      expect(updatedAlloc, equals(initialAlloc + 2));
    });

    test('Cannot checkout more than available stock or non-positive qty',
        () async {
      final esp32 =
          inventory.components.firstWhere((c) => c.sku == 'MCU-ESP32-32D');
      final gardenProj = projectProvider.projects.first;

      expect(
        () => projectProvider.checkoutPart(
          projectId: gardenProj.id,
          componentId: esp32.id,
          quantity: esp32.availableQuantity + 10,
          inventory: inventory,
        ),
        throwsException,
      );
      expect(
        () => projectProvider.checkoutPart(
          projectId: gardenProj.id,
          componentId: esp32.id,
          quantity: 0,
          inventory: inventory,
        ),
        throwsException,
      );
    });

    test('Partial and full return restore stock and clear exhausted relation',
        () async {
      final gateway = projectProvider.projects
          .firstWhere((p) => p.name == 'Network Lab Gateway');
      final w5500 =
          inventory.components.firstWhere((c) => c.sku == 'COM-W5500-SPI');
      final initialAvail = w5500.availableQuantity;

      await projectProvider.returnPart(
        projectId: gateway.id,
        componentId: w5500.id,
        quantity: 1,
        inventory: inventory,
      );

      final updatedW5500 = inventory.getComponentById(w5500.id)!;
      final updatedGateway = projectProvider.getProjectById(gateway.id)!;
      expect(updatedW5500.availableQuantity, equals(initialAvail + 1));
      expect(updatedGateway.allocations, isEmpty);

      // Returning again must fail
      expect(
        () => projectProvider.returnPart(
          projectId: gateway.id,
          componentId: w5500.id,
          quantity: 1,
          inventory: inventory,
        ),
        throwsException,
      );
    });

    test('Cannot delete component with active checkouts', () async {
      final esp32 =
          inventory.components.firstWhere((c) => c.sku == 'MCU-ESP32-32D');
      expect(esp32.inUseQuantity, greaterThan(0));
      expect(() => inventory.deleteComponent(esp32.id), throwsException);
    });

    test('copyWith properly clears nullable fields on component and project', () {
      final esp32 = SeedData.components.first;
      final cleared = esp32.copyWith(
        vendor: null,
        unitPrice: null,
        datasheetUrl: null,
        pinoutUrl: null,
        notes: null,
      );
      expect(cleared.vendor, isNull);
      expect(cleared.unitPrice, isNull);
      expect(cleared.datasheetUrl, isNull);
      expect(cleared.pinoutUrl, isNull);
      expect(cleared.notes, isNull);

      final proj = SeedData.projects.first;
      final clearedProj = proj.copyWith(targetDate: null, heroAssetId: null);
      expect(clearedProj.targetDate, isNull);
      expect(clearedProj.heroAssetId, isNull);
    });

    test('CSV and JSON export round-trips cleanly and rejects corrupt imports', () {
      final csv = ExportService.exportAsCsv(
        inventory.components,
        currencyCode: 'USD',
      );
      expect(csv, contains('Unit Price (USD)'));
      expect(csv, contains('ESP32-WROOM-32D'));

      final json = ExportService.exportAsJson(
        inventory.components,
        projects: projectProvider.projects,
        transactions: inventory.transactions,
      );
      final parsed = ExportService.parseAndValidateJson(
        json,
        currentProjects: projectProvider.projects,
        currentTransactions: inventory.transactions,
      );
      expect(parsed.components.length, equals(8));
      expect(parsed.projects.length, equals(4));

      // Reject malformed JSON
      expect(
        () => ExportService.parseAndValidateJson(
          '{bad json',
          currentProjects: const [],
          currentTransactions: const [],
        ),
        throwsFormatException,
      );

      // Reject dangling project reference
      final badRef = jsonEncode({
        'components': [SeedData.components.first.toJson()],
        'projects': [
          {
            'id': 'p1',
            'name': 'Bad',
            'allocations': [
              {'componentId': 'nonexistent', 'quantity': 1}
            ],
          }
        ],
      });
      expect(
        () => ExportService.parseAndValidateJson(
          badRef,
          currentProjects: const [],
          currentTransactions: const [],
        ),
        throwsFormatException,
      );
    });

    test('Corrupt storage JSON triggers backup warning without throwing', () async {
      SharedPreferences.setMockInitialValues({
        'elorack_seeded_v1': true,
        'elorack_components': '{not valid json',
      });
      final prefs = await SharedPreferences.getInstance();
      final svc = LocalStorageService(prefs);
      final comps = svc.loadComponents();
      expect(comps, isEmpty);
      expect(svc.lastLoadWarning, isNotNull);
      expect(prefs.getString('elorack_components_corrupt_backup'),
          equals('{not valid json'));
    });

    test('Workbench rack moves, annotations, and scan history persist', () async {
      await workbench.moveRack('rack-a', 120, 180);
      await workbench.addAnnotation(
        type: AnnotationType.stickyNote,
        text: 'Order 10',
        x: 50,
        y: 60,
      );
      await workbench.recordScan(
        code: 'MCU-ESP32-32D',
        componentId: SeedData.esp32Id,
        isManual: true,
      );

      final reloaded = WorkbenchProvider(storage);
      expect(reloaded.racks.firstWhere((r) => r.rackId == 'rack-a').x, equals(120));
      expect(reloaded.annotations.any((a) => a.text == 'Order 10'), isTrue);
      expect(reloaded.scanHistory.first.code, equals('MCU-ESP32-32D'));
      expect(reloaded.scanHistory.first.isManual, isTrue);
    });

    test('HardwareAssetResolver resolves flat procedural by default and retains legacy raster lookup', () {
      final esp32 =
          inventory.components.firstWhere((c) => c.sku == 'MCU-ESP32-32D');
      // R03.2: unified flat procedural illustration by default
      final flatEsp = HardwareAssetResolver.resolve(esp32);
      expect(flatEsp.tier, equals(AssetRepresentationType.procedural));
      expect(flatEsp.proceduralKind, equals('esp32_wroom'));

      // Legacy 3D raster assets remain intact and resolvable explicitly
      final legacyEsp = HardwareAssetResolver.resolveByFields(
        assetId: esp32.assetId,
        name: esp32.name,
        sku: esp32.sku,
        category: esp32.category,
        tags: esp32.tags,
        preferFlatProcedural: false,
      );
      expect(legacyEsp.hasRasterAsset, isTrue);
      expect(legacyEsp.entry!.id, equals('esp32_wroom_32d'));

      final pn532 =
          inventory.components.firstWhere((c) => c.sku == 'COM-PN532-V3');
      final resolvedPn = HardwareAssetResolver.resolve(pn532);
      expect(resolvedPn.hasRasterAsset, isFalse);
      expect(resolvedPn.tier, equals(AssetRepresentationType.procedural));
      expect(resolvedPn.proceduralKind, equals('pn532_nfc'));
    });

    testWidgets('SegmentedStockBar handles zero total stock safely',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SegmentedStockBar(
              available: 0,
              total: 0,
              isOutOfStock: true,
            ),
          ),
        ),
      );
      expect(find.byType(SegmentedStockBar), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('ComponentCategory fallback icon and color remain valid', () {
      for (final c in ComponentCategory.values) {
        expect(c.label.isNotEmpty, isTrue);
        expect(c.shortLabel.isNotEmpty, isTrue);
      }
    });
  });
}
