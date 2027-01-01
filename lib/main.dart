import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'app/router.dart';
import 'app/theme.dart';
import 'core/assets/hardware_asset_registry.dart';
import 'providers/catalogue_provider.dart';
import 'providers/inventory_provider.dart';
import 'providers/procurement_provider.dart';
import 'providers/project_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/workbench_provider.dart';
import 'services/local_storage_service.dart';
import 'services/spec_dictionary_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // Load offline hardware asset catalogue and local JSON storage in parallel
  final results = await Future.wait([
    LocalStorageService.init(),
    HardwareAssetRegistry.instance.ensureLoaded(),
    SpecDictionaryService.instance.ensureLoaded(),
  ]);
  final storageService = results[0] as LocalStorageService;
  final catalogueProvider = CatalogueProvider(storageService);
  await catalogueProvider.ensureLoaded();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => InventoryProvider(storageService),
        ),
        ChangeNotifierProvider(
          create: (_) => ProjectProvider(storageService),
        ),
        ChangeNotifierProvider(
          create: (_) => SettingsProvider(storageService),
        ),
        ChangeNotifierProvider(
          create: (_) => WorkbenchProvider(storageService),
        ),
        ChangeNotifierProvider(
          create: (_) => ProcurementProvider(storageService),
        ),
        ChangeNotifierProvider.value(value: catalogueProvider),
      ],
      child: const EloRackApp(),
    ),
  );
}

class EloRackApp extends StatelessWidget {
  const EloRackApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'EloRack',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.obsidianTheme,
      darkTheme: AppTheme.obsidianTheme,
      themeMode: ThemeMode.dark,
      routerConfig: AppRouter.router,
    );
  }
}
