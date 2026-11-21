import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elorack/services/export_service.dart';
import 'package:elorack/services/local_storage_service.dart';
import 'package:elorack/providers/inventory_provider.dart';
import 'package:elorack/providers/project_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('EloRack Hardware Inventory Business Rules', () {
    late LocalStorageService storage;
    late InventoryProvider inventory;
    late ProjectProvider projectProvider;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      storage = await LocalStorageService.init();
      inventory = InventoryProvider(storage);
      projectProvider = ProjectProvider(storage);
    });

    test('Initial seeded data loads correctly', () {
      expect(inventory.components.length, greaterThanOrEqualTo(8));
      expect(projectProvider.projects.length, greaterThanOrEqualTo(3));
      expect(inventory.transactions.length, greaterThanOrEqualTo(9));
      expect(inventory.totalAssetsCount, greaterThan(50));
    });

    test('Computed getters calculate stock correctly', () {
      final esp32 = inventory.components.firstWhere((c) => c.sku == 'MCU-ESP32-32D');
      expect(esp32.availableQuantity, equals(esp32.totalQuantity - esp32.inUseQuantity));
      expect(esp32.isOutOfStock, isFalse);
    });

    test('Checkout part decrements available stock and adds project allocation', () async {
      final esp32 = inventory.components.firstWhere((c) => c.sku == 'MCU-ESP32-32D');
      final gardenProj = projectProvider.projects.firstWhere((p) => p.name == 'Smart Garden IoT');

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

    test('Cannot checkout more than available stock', () async {
      final esp32 = inventory.components.firstWhere((c) => c.sku == 'MCU-ESP32-32D');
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
    });

    test('Return part restores stock to EloRack inventory', () async {
      final gardenProj = projectProvider.projects.firstWhere((p) => p.name == 'Smart Garden IoT');
      final firstAlloc = gardenProj.allocations.first;
      final comp = inventory.getComponentById(firstAlloc.componentId)!;

      final initialAvail = comp.availableQuantity;

      await projectProvider.returnPart(
        projectId: gardenProj.id,
        componentId: comp.id,
        quantity: 1,
        inventory: inventory,
      );

      final updatedComp = inventory.getComponentById(comp.id)!;
      expect(updatedComp.availableQuantity, equals(initialAvail + 1));
    });

    test('Cannot delete component with active checkouts', () async {
      final esp32 = inventory.components.firstWhere((c) => c.sku == 'MCU-ESP32-32D');
      expect(esp32.inUseQuantity, greaterThan(0));

      expect(
        () => inventory.deleteComponent(esp32.id),
        throwsException,
      );
    });

    test('CSV and JSON export generates valid data', () {
      final csv = ExportService.exportAsCsv(inventory.components);
      expect(csv, contains('ID,Name,SKU,Category,Total Quantity'));
      expect(csv, contains('ESP32-WROOM-32D'));

      final json = ExportService.exportAsJson(inventory.components);
      expect(json, contains('"app": "EloRack"'));
      expect(json, contains('"components"'));
    });
  });
}
