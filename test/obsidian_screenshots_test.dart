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
import 'package:elorack/providers/catalogue_provider.dart';
import 'package:elorack/providers/inventory_provider.dart';
import 'package:elorack/providers/procurement_provider.dart';
import 'package:elorack/providers/project_provider.dart';
import 'package:elorack/providers/settings_provider.dart';
import 'package:elorack/providers/workbench_provider.dart';
import 'package:elorack/screens/projects/projects_hub_screen.dart';
import 'package:elorack/screens/scan/scan_screen.dart';
import 'package:elorack/screens/settings/asset_credits_screen.dart';
import 'package:elorack/screens/settings/settings_screen.dart';
import 'package:elorack/screens/vault/component_details_screen.dart';
import 'package:elorack/services/local_storage_service.dart';
import 'package:elorack/services/seed_data.dart';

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

  // Load Flutter SDK MaterialIcons font so real vector icons render in goldens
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

Future<void> _captureScreen({
  required WidgetTester tester,
  required Widget screen,
  required int? dockIndex,
  required String goldenPath,
  required LocalStorageService storage,
}) async {
  tester.view.physicalSize = const Size(852, 1846);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final key = GlobalKey();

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
        debugShowCheckedModeBanner: false,
        theme: AppTheme.obsidianTheme,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(426, 923),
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

  // Precache all bundled hardware WebP illustrations so they render synchronously in the golden frame
  await tester.runAsync(() async {
    final ctx = key.currentContext;
    if (ctx != null) {
      for (final asset in HardwareAssetRegistry.instance.effectiveAssets) {
        await precacheImage(AssetImage(asset.assetPath), ctx);
      }
      await Future.delayed(const Duration(milliseconds: 120));
    }
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pump(const Duration(milliseconds: 250));

  await expectLater(
    find.byKey(key),
    matchesGoldenFile(goldenPath),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LocalStorageService storage;

  setUpAll(() async {
    await _loadLocalFonts();
    await HardwareAssetRegistry.instance.ensureLoaded();
    SharedPreferences.setMockInitialValues({});
    storage = await LocalStorageService.init();
  });

  testWidgets('Golden: Vault', (tester) async {
    await _captureScreen(
      tester: tester,
      screen: const VaultScreen(),
      dockIndex: 0,
      goldenPath: '../artifacts/obsidian-studio/vault.png',
      storage: storage,
    );
  });

  testWidgets('Golden: Projects', (tester) async {
    await _captureScreen(
      tester: tester,
      screen: const ProjectsHubScreen(),
      dockIndex: 1,
      goldenPath: '../artifacts/obsidian-studio/projects.png',
      storage: storage,
    );
  });

  testWidgets('Golden: Scan', (tester) async {
    await _captureScreen(
      tester: tester,
      screen: const ScanScreen(isTabActive: false),
      dockIndex: 2,
      goldenPath: '../artifacts/obsidian-studio/scan.png',
      storage: storage,
    );
  });

  testWidgets('Golden: Settings', (tester) async {
    await _captureScreen(
      tester: tester,
      screen: const SettingsScreen(),
      dockIndex: 3,
      goldenPath: '../artifacts/obsidian-studio/settings.png',
      storage: storage,
    );
  });

  testWidgets('Golden: Component Details', (tester) async {
    await _captureScreen(
      tester: tester,
      screen: const ComponentDetailsScreen(componentId: SeedData.esp32Id),
      dockIndex: null,
      goldenPath: '../artifacts/obsidian-studio/component-details.png',
      storage: storage,
    );
  });

  testWidgets('Golden: Asset Credits', (tester) async {
    await _captureScreen(
      tester: tester,
      screen: const AssetCreditsScreen(),
      dockIndex: null,
      goldenPath: '../artifacts/obsidian-studio/asset-credits.png',
      storage: storage,
    );
  });
}
