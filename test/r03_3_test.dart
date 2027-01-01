import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elorack/app/theme.dart';
import 'package:elorack/core/assets/hardware_asset_registry.dart';
import 'package:elorack/core/assets/hardware_asset_resolver.dart';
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
import 'package:elorack/screens/vault/inventory_list_screen.dart';
import 'package:elorack/services/export_service.dart';
import 'package:elorack/services/local_storage_service.dart';
import 'package:elorack/services/spec_dictionary_service.dart';
import 'package:elorack/widgets/catalogue_metadata_sheet.dart';
import 'package:elorack/widgets/location_editor_sheet.dart';

Future<(
  InventoryProvider,
  ProjectProvider,
  SettingsProvider,
  WorkbenchProvider,
  ProcurementProvider,
  CatalogueProvider,
)> _init() async {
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

Widget _wrap({
  required Widget child,
  required InventoryProvider inv,
  required ProjectProvider proj,
  required SettingsProvider settings,
  required WorkbenchProvider wb,
  required ProcurementProvider proc,
  required CatalogueProvider cat,
  Widget? bottomNav,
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
      home: Scaffold(
        extendBody: bottomNav != null,
        body: child,
        bottomNavigationBar: bottomNav,
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await HardwareAssetRegistry.instance.ensureLoaded();
    await SpecDictionaryService.instance.ensureLoaded();
  });

  testWidgets('R03.3.1 Dedicated LocationEditorSheet returns new Bin/Shelf without full edit form', (tester) async {
    final (inv, proj, settings, wb, proc, cat) = await _init();
    String? saved;
    await tester.pumpWidget(
      _wrap(
        inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
        child: Builder(
          builder: (ctx) => Center(
            child: ElevatedButton(
              onPressed: () async {
                saved = await LocationEditorSheet.show(
                  ctx,
                  currentLocation: 'Bin A1 · S1',
                  rackLabel: 'Rack E · Displays',
                  recentLocations: const ['Bin E1 · S5', 'Bin C1 · S2'],
                );
              },
              child: const Text('Edit Loc'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Edit Loc'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Location'), findsOneWidget);
    expect(find.text('Rack: Rack E · Displays'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'E2');
    await tester.enterText(find.byType(TextField).at(1), '4');
    await tester.tap(find.text('Save Location'));
    await tester.pumpAndSettle();
    expect(saved, 'Bin E2 · S4');
  });

  testWidgets(
    'R03.3.2 Drag release keeps released node AND stationary rack numerically steady (<= 2px)',
    (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(800, 1200);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final (inv, proj, settings, wb, proc, cat) = await _init();
      await tester.pumpWidget(
        _wrap(
          inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
          child: const VaultScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Fit full workbench so Retro Handheld (negative X) and Rack B are both visible
      await tester.tap(find.byIcon(Icons.center_focus_strong_rounded));
      await tester.pumpAndSettle();

      // Enter Arrange Mode
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.near_me_outlined));
      await tester.pumpAndSettle();

      final retro = find.byKey(const ValueKey('vault-project-proj-retro-handheld'));
      final rackB = find.byKey(const ValueKey('vault-rack-rack-b'));
      expect(retro, findsOneWidget);
      expect(rackB, findsOneWidget);

      final rackBBefore = tester.getTopLeft(rackB);
      final gesture = await tester.startGesture(tester.getCenter(retro));
      await gesture.moveBy(const Offset(-50, -30));
      await tester.pump();
      await gesture.moveBy(const Offset(-50, -20));
      await tester.pump();

      final retroBeforeRelease = tester.getTopLeft(retro);
      await gesture.up();
      await tester.pumpAndSettle();

      final retroAfterRelease = tester.getTopLeft(retro);
      final rackBAfter = tester.getTopLeft(rackB);

      expect((retroAfterRelease - retroBeforeRelease).distance, lessThanOrEqualTo(1.0));
      expect((rackBAfter - rackBBefore).distance, lessThanOrEqualTo(1.0));
    },
  );

  testWidgets('R03.3.3 Notification sits directly above StudioNavigationDock without double offset', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final (inv, proj, settings, wb, proc, cat) = await _init();
    await tester.pumpWidget(
      _wrap(
        inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
        bottomNav: StudioNavigationDock(currentIndex: 0, onTabSelected: (_) {}),
        child: Builder(
          builder: (ctx) => Center(
            child: ElevatedButton(
              onPressed: () => StudioFeedback.success(ctx, 'Saved cleanly', aboveDock: true),
              child: const Text('Notify'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Notify'));
    await tester.pumpAndSettle();

    final dockRect = tester.getRect(find.byType(StudioNavigationDock));
    final noteRect = tester.getRect(find.text('Saved cleanly'));
    final gap = dockRect.top - noteRect.bottom;
    expect(gap, greaterThan(4));
    expect(gap, lessThan(48)); // NO double-stacked 120dp gap!
  });

  testWidgets('R03.3.4 AssetLibraryScreen defaults to 24 active flat illustrations with Legacy 3D tab', (tester) async {
    final (inv, proj, settings, wb, proc, cat) = await _init();
    await tester.pumpWidget(
      _wrap(
        inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
        child: const AssetLibraryScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Active Flat (${HardwareAssetResolver.flatFamilies.length})'), findsOneWidget);
    expect(find.textContaining('Legacy 3D'), findsOneWidget);

    await tester.tap(find.textContaining('Legacy 3D'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Archived isometric renders'), findsOneWidget);
  });

  testWidgets('R03.3.5 InventoryListScreen toggles cleanly between Flat List and By Rack', (tester) async {
    final (inv, proj, settings, wb, proc, cat) = await _init();
    await tester.pumpWidget(
      _wrap(
        inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
        child: const InventoryListScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Flat List'), findsOneWidget);
    expect(find.text('By Rack'), findsOneWidget);

    await tester.tap(find.text('By Rack'));
    await tester.pumpAndSettle();
    expect(find.text('RACK A'), findsOneWidget);
  });

  test('R03.3.6 Explicit unassigned never falls back to Rack A & CSV marks inferred vs unassigned', () async {
    final (_, _, _, wb, _, _) = await _init();
    final comp = HardwareComponent(
      id: 'c-unassigned',
      name: 'Loose Wire Bundle',
      sku: 'MISC-001',
      subtitle: '',
      category: ComponentCategory.misc,
      totalQuantity: 10,
      physicalLocation: 'Bin A1 · S1',
      rackId: 'unassigned',
      createdAt: DateTime(2027),
      updatedAt: DateTime(2027),
    );
    expect(comp.effectiveRackId, 'rack-unassigned');

    final csv = ExportService.exportAsCsv([comp], racks: wb.racks);
    expect(csv, contains('unassigned'));
    expect(csv, contains('Unassigned'));
  });

  testWidgets('R03.3.7 CatalogueMetadataSheet repairs L298P tags/datasheet while preserving SKU, rack & stock', (tester) async {
    final (inv, proj, settings, wb, proc, cat) = await _init();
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

    HardwareComponent? repaired;
    await tester.pumpWidget(
      _wrap(
        inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
        child: Builder(
          builder: (ctx) => Center(
            child: ElevatedButton(
              onPressed: () async {
                repaired = await CatalogueMetadataSheet.show(
                  ctx,
                  component: corrupted,
                  entry: cleanEntry,
                );
              },
              child: const Text('Repair'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Repair'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply Selected'));
    await tester.pumpAndSettle();

    expect(repaired, isNotNull);
    expect(repaired!.id, 'c-l298p');
    expect(repaired!.sku, 'ACT-644');
    expect(repaired!.rackId, 'rack-c');
    expect(repaired!.totalQuantity, 4);
    expect(repaired!.subtitle, 'Dual full bridge motor driver, up to 46V, 4A');
    expect(repaired!.tags, ['h-bridge', 'motor', 'driver']);
    expect(repaired!.datasheetUrl, 'https://www.st.com/resource/en/datasheet/l298.pdf');
  });
}
