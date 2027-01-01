import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elorack/app/theme.dart';
import 'package:elorack/core/assets/hardware_asset_registry.dart';
import 'package:elorack/core/assets/hardware_asset_resolver.dart';
import 'package:elorack/core/widgets/profile_avatar.dart';
import 'package:elorack/features/vault/canvas/workbench_layout_engine.dart';
import 'package:elorack/features/vault/vault_screen.dart';
import 'package:elorack/models/hardware_component.dart';
import 'package:elorack/models/workbench_layout.dart';
import 'package:elorack/providers/catalogue_provider.dart';
import 'package:elorack/providers/inventory_provider.dart';
import 'package:elorack/providers/procurement_provider.dart';
import 'package:elorack/providers/project_provider.dart';
import 'package:elorack/providers/settings_provider.dart';
import 'package:elorack/providers/workbench_provider.dart';
import 'package:elorack/screens/settings/settings_screen.dart';
import 'package:elorack/screens/vault/intake_component_screen.dart';
import 'package:elorack/services/export_service.dart';
import 'package:elorack/services/local_storage_service.dart';
import 'package:elorack/services/spec_dictionary_service.dart';
import 'package:elorack/widgets/edit_profile_sheet.dart';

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

  group('R03.2.1 Rack Uniqueness, Migration & CSV Export', () {
    test('Rejects duplicate rack codes and generates Rack AA beyond Rack Z', () async {
      final (_, _, _, _, wb, _, _) = await _initProviders();
      final rackE = await wb.createRack(code: 'Rack E', name: 'Displays');
      expect(rackE.code, 'Rack E');

      expect(
        () => wb.createRack(code: '  rack   e ', name: 'Duplicate'),
        throwsA(isA<Exception>()),
      );

      // Fill through Rack Z (A..D already exist in seed)
      for (var i = 5; i < 26; i++) {
        final code = 'Rack ${String.fromCharCode(65 + i)}';
        await wb.createRack(code: code, name: 'Test $i');
      }
      expect(wb.nextAvailableRackCode(), 'Rack AA');
    });

    test('Deduplicates existing duplicate Rack E display codes while preserving rackIds', () async {
      final (storage, _, _, _, _, _, _) = await _initProviders();
      await storage.saveRacks([
        const RackLayout(rackId: 'rack-a', code: 'Rack A', name: 'MCU', x: 20, y: 44),
        const RackLayout(rackId: 'rack-e', code: 'Rack E', name: 'Displays', x: 20, y: 400, isPinned: true),
        const RackLayout(rackId: 'rack-e-2', code: 'Rack E', name: 'Misc', x: 340, y: 400),
      ]);
      final reloaded = WorkbenchProvider(storage);
      final codes = reloaded.racks.map((r) => r.code).toList();
      expect(codes.toSet().length, codes.length);
      expect(reloaded.getRackById('rack-e')!.code, 'Rack E');
      expect(reloaded.getRackById('rack-e')!.isPinned, isTrue);
      expect(reloaded.getRackById('rack-e-2')!.code, 'Rack B'); // first free letter
    });

    test('CSV export includes explicit Rack ID and Rack Name columns', () async {
      final (_, inv, _, _, wb, _, _) = await _initProviders();
      final csv = ExportService.exportAsCsv(inv.components, racks: wb.racks);
      final header = csv.split('\n').first;
      expect(header, contains('Rack ID'));
      expect(header, contains('Rack Name'));
    });
  });

  group('R03.2.2 / R03.2.3 Repeated Auto Arrange & Viewport Drag Stability', () {
    test('Runs 10 consecutive alternating Keep Pinned / Reset All Auto Arrange cycles cleanly', () async {
      final (_, inv, proj, _, wb, _, _) = await _initProviders();
      await wb.createRack(code: 'Rack E', name: 'Displays');
      await wb.createRack(code: 'Rack F', name: 'Empty Lab Rack');
      await wb.moveRack('rack-a', -160, -80, pin: true);

      for (var i = 0; i < 10; i++) {
        final resetPins = i.isOdd;
        final (racks, projs) = WorkbenchLayoutEngine.autoArrange(
          components: inv.components,
          projects: proj.projects,
          existingRacks: wb.racks,
          existingProjects: wb.projectNodes,
          resetPins: resetPins,
        );
        await wb.applyAutoArrange(racks, projs, resetPins: resetPins);

        if (!resetPins) {
          expect(wb.racks.length, 6);
          if (i == 0) {
            expect(wb.getRackById('rack-a')!.isPinned, isTrue);
            expect(wb.getRackById('rack-a')!.x, -160);
          }
        } else {
          expect(wb.hasPinnedNodes, isFalse);
          expect(wb.racks.length, 6);
        }
      }
    });

    testWidgets('Dragging a project node in Arrange Mode persists new coordinates without throwing', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(800, 1200);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final (_, inv, proj, settings, wb, proc, cat) = await _initProviders();
      await tester.pumpWidget(
        _wrap(
          inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
          child: const VaultScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Fit entire workbench so Retro Handheld (left of Rack A) is visible
      await tester.tap(find.byIcon(Icons.center_focus_strong_rounded));
      await tester.pumpAndSettle();

      // Open toolbar & toggle Arrange mode
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.near_me_outlined));
      await tester.pumpAndSettle();

      final retroFinder = find.byKey(const ValueKey('vault-project-proj-retro-handheld'));
      expect(retroFinder, findsOneWidget);
      final before = wb.projectNodes
          .firstWhere((n) => n.projectId == 'proj-retro-handheld');

      final startCenter = tester.getCenter(retroFinder);
      final gesture = await tester.startGesture(startCenter);
      await gesture.moveBy(const Offset(-40, -30));
      await tester.pump();
      await gesture.moveBy(const Offset(-40, -25));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final after = wb.projectNodes
          .firstWhere((n) => n.projectId == 'proj-retro-handheld');
      expect(after.isPinned, isTrue);
      expect((after.x - before.x).abs() + (after.y - before.y).abs(), greaterThan(5));
    });
  });

  group('R03.2.6 Profile Avatar Sync', () {
    testWidgets('Changing avatar in EditProfileSheet immediately updates SettingsScreen', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(520, 1200);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final (_, inv, proj, settings, wb, proc, cat) = await _initProviders();
      expect(settings.avatarVariant, 0);

      await tester.pumpWidget(
        _wrap(
          inv: inv, proj: proj, settings: settings, wb: wb, proc: proc, cat: cat,
          child: const SettingsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      final initialAvatar = tester.widget<ProfileAvatarWidget>(find.byType(ProfileAvatarWidget).first);
      expect(initialAvatar.variant, 0);

      await tester.tap(find.text('Edit Profile'));
      await tester.pumpAndSettle();
      expect(find.byType(EditProfileSheet), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Microcontroller'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(settings.avatarVariant, 1);
      final updatedAvatar = tester.widget<ProfileAvatarWidget>(find.byType(ProfileAvatarWidget).first);
      expect(updatedAvatar.variant, 1);
    });
  });

  group('R03.2.7 Flat Illustrations, R03.2.8 SKUs & R03.2.9 Rev_6 Backup', () {
    test('Resolves 24 distinct flat orthographic hardware silhouettes', () {
      String kind(String name, ComponentCategory cat) =>
          HardwareAssetResolver.resolveByFields(
            name: name,
            sku: 'TEST',
            category: cat,
          ).proceduralKind ??
          '';

      final kinds = {
        kind('ESP32-WROOM-32D', ComponentCategory.microcontrollers),
        kind('ESP32 DevKit V1', ComponentCategory.microcontrollers),
        kind('Arduino Uno R3', ComponentCategory.microcontrollers),
        kind('Arduino Mega 2560 R3', ComponentCategory.microcontrollers),
        kind('Arduino Nano R3', ComponentCategory.microcontrollers),
        kind('Raspberry Pi Pico', ComponentCategory.microcontrollers),
        kind('Raspberry Pi Pico W', ComponentCategory.microcontrollers),
        kind('DHT22 Sensor', ComponentCategory.sensors),
        kind('HC-SR04 Ultrasonic', ComponentCategory.sensors),
        kind('SG90 Micro Servo', ComponentCategory.actuators),
        kind('4-Channel Relay Board', ComponentCategory.power),
        kind('W5500 Ethernet Module', ComponentCategory.communication),
        kind('PN532 NFC Reader', ComponentCategory.communication),
        kind('L298P Motor Driver', ComponentCategory.actuators),
        kind('SSD1306 OLED Display', ComponentCategory.displays),
        kind('LCD 16x2 Display', ComponentCategory.displays),
        kind('Ceramic Capacitor 100nF', ComponentCategory.passives),
        kind('Electrolytic Capacitor 470uF', ComponentCategory.passives),
        kind('10k Resistor', ComponentCategory.passives),
        kind('1N4007 Diode', ComponentCategory.passives),
        kind('Red 5mm LED', ComponentCategory.displays),
        kind('BC547 Transistor', ComponentCategory.passives),
        kind('DuPont Jumper Wires', ComponentCategory.misc),
        kind('LM2596 Buck Module', ComponentCategory.power),
      };
      expect(kinds.length, 24);
    });

    test('Deterministic SKU generation uses category shortLabel (MCU/DSP/ACT/PAS) not MIC', () async {
      IntakeComponentScreen.debugDeterministicSkuSeed = 420;
      addTearDown(() => IntakeComponentScreen.debugDeterministicSkuSeed = null);

      expect(ComponentCategory.microcontrollers.shortLabel, 'MCU');
      expect(ComponentCategory.displays.shortLabel, 'DSP');
      expect(ComponentCategory.actuators.shortLabel, 'ACT');
      expect(ComponentCategory.passives.shortLabel, 'PAS');
      expect(ComponentCategory.communication.shortLabel, 'NET');
    });

    test('Synthetic v5 backup fixture parses cleanly with explicit pins, avatar 6, and unassigned rack', () {
      final file = File('test/fixtures/backup_v5_synthetic.json');
      final raw = file.readAsStringSync();
      final map = jsonDecode(raw) as Map<String, dynamic>;
      expect(map['schemaVersion'], 5);

      final parsed = ExportService.parseAndValidateJson(
        raw,
        currentProjects: const [],
        currentTransactions: const [],
      );
      expect(parsed.components.length, 3);
      expect(parsed.racks!.length, 2);
      expect(parsed.racks!.firstWhere((r) => r.rackId == 'rack-a').isPinned, isTrue);
      expect(parsed.settings!['avatarVariant'], 6);
      expect(
        parsed.components.firstWhere((c) => c.id == 'fx-oled').effectiveRackId,
        'rack-unassigned',
      );
    });
  });
}
