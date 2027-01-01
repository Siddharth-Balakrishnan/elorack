import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/assets/hardware_asset_registry.dart';
import '../../core/theme/obsidian_colors.dart';
import '../../core/theme/obsidian_tokens.dart';
import '../../core/theme/obsidian_typography.dart';
import '../../core/widgets/studio_background.dart';
import '../../core/widgets/studio_doodles.dart';
import '../../core/widgets/studio_feedback.dart';
import '../../core/widgets/studio_header.dart';
import '../../core/widgets/studio_selectors.dart';
import '../../providers/catalogue_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/procurement_provider.dart';
import '../../providers/project_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workbench_provider.dart';
import '../../services/export_service.dart';
import '../../services/file_export_helper.dart';
import '../../widgets/edit_profile_sheet.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  void _showEditProfileDialog(BuildContext context) {
    EditProfileSheet.show(context);
  }

  void _showCurrencyDialog(BuildContext context) {
    final settings = context.read<SettingsProvider>();
    const options = [
      ('INR', '₹', 'Indian Rupee'),
      ('USD', '\$', 'US Dollar'),
      ('EUR', '€', 'Euro'),
      ('GBP', '£', 'British Pound'),
    ];
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Default Currency'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (code, sym, name) in options)
              ListTile(
                dense: true,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: Text(
                  sym,
                  style: ObsidianTypography.mono(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: settings.currencyCode == code
                        ? ObsidianColors.sage
                        : ObsidianColors.textSecondary,
                  ),
                ),
                title: Text('$name ($code)'),
                trailing: settings.currencyCode == code
                    ? const Icon(Icons.check_rounded, color: ObsidianColors.sage)
                    : null,
                onTap: () async {
                  await settings.setCurrency(code: code, symbol: sym);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showExportSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: ObsidianColors.surfacePrimary,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          border: Border(
            top: BorderSide(color: ObsidianColors.outline),
            left: BorderSide(color: ObsidianColors.outline),
            right: BorderSide(color: ObsidianColors.outline),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: ObsidianColors.outlineStrong,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Text(
                  'Export Local Data',
                  style: ObsidianTypography.sans(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Material(
                  type: MaterialType.transparency,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(
                          Icons.data_object_rounded,
                          color: ObsidianColors.sage,
                        ),
                        title: const Text('Full JSON Backup'),
                        subtitle: const Text(
                          'Complete restorable app backup',
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          _showExportPreview(context, isJson: true);
                        },
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(
                          Icons.table_chart_outlined,
                          color: ObsidianColors.sand,
                        ),
                        title: const Text('CSV Inventory Sheet'),
                        subtitle: const Text(
                          'Spreadsheet-ready inventory export',
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          _showExportPreview(context, isJson: false);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showExportPreview(BuildContext context, {required bool isJson}) {
    final inventory = context.read<InventoryProvider>();
    final projects = context.read<ProjectProvider>();
    final procurement = context.read<ProcurementProvider>();
    final workbench = context.read<WorkbenchProvider>();
    final catalogue = context.read<CatalogueProvider>();
    final settings = context.read<SettingsProvider>();
    final now = DateTime.now();

    final data = isJson
        ? ExportService.exportAsJson(
            inventory.components,
            projects: projects.projects,
            transactions: inventory.transactions,
            orders: procurement.orders,
            racks: workbench.racks,
            projectNodes: workbench.projectNodes,
            annotations: workbench.annotations,
            customCatalogue: catalogue.customEntries,
            settings: settings.toBackupJson(),
            exportedAt: now,
          )
        : ExportService.exportAsCsv(
            inventory.components,
            currencyCode: settings.currencyCode,
          );
    final fileName = ExportService.timestampedFilename(isJson: isJson, at: now);
    final byteCount = utf8.encode(data).length;
    final mimeType = isJson ? 'application/json' : 'text/csv';
    var showPreview = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(isJson ? 'JSON Full Backup' : 'CSV Inventory Export'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: ObsidianColors.surfaceSecondary,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: ObsidianColors.outlineSubtle),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ObsidianTypography.mono(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: ObsidianColors.sand,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${DateFormat('MMM d, y · HH:mm:ss').format(now)} · ${ExportService.formatBytes(byteCount)}',
                          style: ObsidianTypography.mono(
                            fontSize: 10.5,
                            color: ObsidianColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isJson
                              ? '${inventory.components.length} components · ${projects.projects.length} projects · ${procurement.orders.length} orders · ${workbench.annotations.length} notes'
                              : '${inventory.components.length} inventory rows (spreadsheet export — not a full backup)',
                          style: ObsidianTypography.sans(
                            fontSize: 11.5,
                            color: ObsidianColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () => setDlg(() => showPreview = !showPreview),
                    icon: Icon(
                      showPreview
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      size: 18,
                    ),
                    label: Text(showPreview ? 'Hide preview' : 'Show preview'),
                  ),
                  if (showPreview)
                    Container(
                      height: 180,
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: ObsidianColors.surfaceSecondary,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: ObsidianColors.outlineSubtle),
                      ),
                      child: SingleChildScrollView(
                        child: SelectableText(
                          data,
                          style: ObsidianTypography.mono(
                            fontSize: 10,
                            color: ObsidianColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          actions: [
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(0, 40),
                  ),
                  child: const Text('Close'),
                ),
                const Spacer(),
                OutlinedButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: data));
                    StudioFeedback.success(
                      context,
                      'Copied $fileName to clipboard.',
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    minimumSize: const Size(0, 40),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 15),
                  label: const Text('Copy'),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: () async {
                    try {
                      final res = await FileExportHelper.saveTextFile(
                        fileName: fileName,
                        content: data,
                        mimeType: mimeType,
                      );
                      if (!ctx.mounted) return;
                      if (res.cancelled) {
                        StudioFeedback.info(context, 'Export cancelled.');
                        return;
                      }
                      Navigator.pop(ctx);
                      StudioFeedback.success(
                        context,
                        res.location != null
                            ? 'Saved ${res.fileName}'
                            : 'Saved $fileName',
                      );
                    } catch (e) {
                      if (ctx.mounted) {
                        StudioFeedback.error(
                          context,
                          'Failed to save file: $e',
                        );
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    minimumSize: const Size(0, 40),
                  ),
                  icon: const Icon(Icons.download_rounded, size: 16),
                  label: const Text('Download'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showImportDialog(BuildContext context) {
    final jsonCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import JSON Backup'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pick a JSON backup file or paste its contents below. Data is strictly validated before replacing existing records.',
                style: ObsidianTypography.sans(
                  fontSize: 12.5,
                  color: ObsidianColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await FileExportHelper.pickJsonFile();
                  if (picked != null && picked.isNotEmpty) {
                    jsonCtrl.text = picked;
                  }
                },
                icon: const Icon(Icons.folder_open_outlined, size: 17),
                label: const Text('Pick JSON File'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: jsonCtrl,
                maxLines: 6,
                style: ObsidianTypography.mono(
                  fontSize: 11,
                  color: ObsidianColors.textPrimary,
                ),
                decoration: const InputDecoration(
                  hintText: '{"app": "EloRack", "components": [...]}',
                ),
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final inv = context.read<InventoryProvider>();
              final proj = context.read<ProjectProvider>();
              final proc = context.read<ProcurementProvider>();
              final wb = context.read<WorkbenchProvider>();
              final cat = context.read<CatalogueProvider>();
              final set = context.read<SettingsProvider>();
              try {
                final payload = ExportService.parseAndValidateJson(
                  jsonCtrl.text.trim(),
                  currentProjects: proj.projects,
                  currentTransactions: inv.transactions,
                  currentOrders: proc.orders,
                );
                await inv.replaceFromImport(
                  payload.components,
                  payload.transactions,
                );
                await proj.replaceFromImport(payload.projects);
                await proc.replaceFromImport(payload.orders);
                if (payload.racks != null ||
                    payload.projectNodes != null ||
                    payload.annotations != null) {
                  await wb.replaceFromImport(
                    racks: payload.racks,
                    projectNodes: payload.projectNodes,
                    annotations: payload.annotations,
                  );
                }
                if (payload.customCatalogue != null) {
                  await cat.replaceCustomFromImport(payload.customCatalogue!);
                }
                if (payload.settings != null) {
                  await set.replaceFromImport(payload.settings!);
                }
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Imported ${payload.components.length} components and ${payload.projects.length} projects.',
                      ),
                    ),
                  );
                }
              } on FormatException catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: ObsidianColors.coralTint,
                      content: Text('Import rejected: ${e.message}'),
                    ),
                  );
                }
              }
            },
            child: const Text('Validate & Import'),
          ),
        ],
      ),
    );
  }

  void _showResetDemoDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Demo Data?'),
        content: const Text(
          'This restores the initial seeded components, projects, racks, annotations, and transactions. Your custom edits will be replaced.',
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final inv = context.read<InventoryProvider>();
              final proj = context.read<ProjectProvider>();
              final wb = context.read<WorkbenchProvider>();
              await context.read<SettingsProvider>().resetDemoData(inv, proj, wb);
              if (ctx.mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Demo workspace restored.')),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: ObsidianColors.coralTint,
              foregroundColor: ObsidianColors.coral,
            ),
            child: const Text('Reset Data'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final projectProvider = context.watch<ProjectProvider>();
    final inventory = context.watch<InventoryProvider>();
    final assetCount = HardwareAssetRegistry.instance.effectiveAssets.length;
    final activeCount = projectProvider.activeProjectsCount;

    return StudioBackground(
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const StudioHeader(showHatch: true, showActions: false),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  ObsidianTokens.pagePaddingH,
                  2,
                  ObsidianTokens.pagePaddingH,
                  ObsidianTokens.dockClearance + 36 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  // Title + smiling microchip doodle (NO promotional subtitle per R03 §4.2)
                  const Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          'Settings',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 32,
                            fontWeight: FontWeight.w700,
                            color: ObsidianColors.textPrimary,
                            letterSpacing: -0.9,
                            height: 1.05,
                          ),
                        ),
                      ),
                      SmilingChipDoodle(size: 52, rotation: 0.28),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Profile Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: ObsidianColors.surfacePrimary,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: ObsidianColors.outline),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: const Color(0xFF332923),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: ObsidianColors.sand.withValues(alpha: 0.28),
                            ),
                          ),
                          child: const Center(child: _CatMascotIcon(size: 42)),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      settings.userName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: ObsidianTypography.sans(
                                        fontSize: 17.5,
                                        fontWeight: FontWeight.w700,
                                        color: ObsidianColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        _showEditProfileDialog(context),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor:
                                          ObsidianColors.surfaceSecondary,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      minimumSize: const Size(0, 32),
                                    ),
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 13.5,
                                    ),
                                    label: const Text(
                                      'Edit Profile',
                                      style: TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                settings.userRole,
                                style: ObsidianTypography.sans(
                                  fontSize: 12.5,
                                  color: ObsidianColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 10,
                                runSpacing: 2,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.science_outlined,
                                        size: 13.5,
                                        color: ObsidianColors.textSecondary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        settings.labName,
                                        style: ObsidianTypography.sans(
                                          fontSize: 12,
                                          color: ObsidianColors.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.bolt_rounded,
                                        size: 14,
                                        color: ObsidianColors.sage,
                                      ),
                                      const SizedBox(width: 2),
                                      Text(
                                        '$activeCount active ${activeCount == 1 ? 'project' : 'projects'}',
                                        style: ObsidianTypography.sans(
                                          fontSize: 12,
                                          color: ObsidianColors.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Asset Library Card (actual validated catalogue count)
                  _sectionSurface(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => context.push('/settings/assets'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.layers_outlined,
                              size: 24,
                              color: ObsidianColors.textPrimary,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Asset Library',
                                    style: ObsidianTypography.sans(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w600,
                                      color: ObsidianColors.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    'Component illustrations & footprints',
                                    style: ObsidianTypography.sans(
                                      fontSize: 12,
                                      color: ObsidianColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: ObsidianColors.sageTint,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: ObsidianColors.sageBorder,
                                ),
                              ),
                              child: Text(
                                '$assetCount assets',
                                style: ObsidianTypography.mono(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: ObsidianColors.sage,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: ObsidianColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Appearance
                  _sectionLabel(Icons.brush_outlined, 'Appearance'),
                  const SizedBox(height: 8),
                  _sectionSurface(
                    child: Column(
                      children: [
                        _navRow(
                          icon: Icons.dark_mode_outlined,
                          title: 'Theme',
                          subtitle: 'Obsidian Studio (Dark)',
                        ),
                        const Divider(height: 1),
                        _navRow(
                          icon: Icons.text_fields_rounded,
                          title: 'Typography',
                          subtitle: 'Inter (App) · JetBrains Mono (Technical)',
                        ),
                        const Divider(height: 1),
                        _navRow(
                          icon: Icons.payments_outlined,
                          title: 'Currency',
                          subtitle:
                              '${settings.currencyCode} (${settings.currencySymbol})',
                          onTap: () => _showCurrencyDialog(context),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Offline Storage (real measured JSON size — no fake quota!)
                  _sectionLabel(Icons.storage_outlined, 'Offline Storage'),
                  const SizedBox(height: 8),
                  _sectionSurface(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.inventory_2_outlined,
                                size: 22,
                                color: ObsidianColors.textPrimary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Local Database',
                                      style: ObsidianTypography.sans(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: ObsidianColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      '${inventory.components.length} parts · ${projectProvider.projects.length} projects · ${inventory.transactions.length} events',
                                      style: ObsidianTypography.sans(
                                        fontSize: 12,
                                        color: ObsidianColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                settings.formattedStorageSize,
                                style: ObsidianTypography.mono(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: ObsidianColors.sage,
                                ),
                              ),
                            ],
                          ),
                          if (settings.storageWarning != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              settings.storageWarning!,
                              style: ObsidianTypography.sans(
                                fontSize: 11.5,
                                color: ObsidianColors.amber,
                              ),
                            ),
                          ],
                          Builder(builder: (ctx) {
                            final integrity = inventory
                                .checkIntegrity(projectProvider.projects);
                            if (integrity.isClean) return const SizedBox.shrink();
                            return Container(
                              margin: const EdgeInsets.only(top: 12),
                              padding: const EdgeInsets.all(11),
                              decoration: BoxDecoration(
                                color: ObsidianColors.amberTint,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: ObsidianColors.amber
                                      .withValues(alpha: 0.45),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.warning_amber_rounded,
                                    size: 18,
                                    color: ObsidianColors.amber,
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Text(
                                      '${integrity.mismatches.length} part(s) have ${integrity.unassignedUnits} unassigned in-use unit(s).',
                                      style: ObsidianTypography.sans(
                                        fontSize: 11.5,
                                        color: ObsidianColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () async {
                                      final ok = await StudioConfirmDialog.show(
                                        context,
                                        title: 'Reconcile Allocations?',
                                        message:
                                            'Sync in-use counts to match recorded project allocations across ${integrity.mismatches.length} component(s). Audit transactions will be logged; total stock stays unchanged.',
                                        body: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: integrity.mismatches
                                              .map((m) => Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                            bottom: 4),
                                                    child: Text(
                                                      '• ${m.component.name}: ${m.inUseQuantity} in use → ${m.recordedAllocated} allocated',
                                                      style: ObsidianTypography
                                                          .mono(
                                                        fontSize: 11,
                                                        color: ObsidianColors
                                                            .textSecondary,
                                                      ),
                                                    ),
                                                  ))
                                              .toList(),
                                        ),
                                        confirmLabel: 'Reconcile',
                                        icon: Icons.balance_rounded,
                                      );
                                      if (ok && context.mounted) {
                                        final n = await inventory
                                            .reconcileAllAllocations(
                                          projectProvider.projects,
                                        );
                                        if (context.mounted) {
                                          StudioFeedback.success(
                                            context,
                                            'Reconciled $n component(s).',
                                          );
                                        }
                                      }
                                    },
                                    style: TextButton.styleFrom(
                                      foregroundColor: ObsidianColors.amber,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8),
                                      minimumSize: const Size(0, 32),
                                    ),
                                    child: const Text('Review'),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Notifications & Preferences
                  _sectionLabel(Icons.notifications_none_rounded, 'Preferences'),
                  const SizedBox(height: 8),
                  _sectionSurface(
                    child: Column(
                      children: [
                        SwitchListTile(
                          secondary: const Icon(
                            Icons.warning_amber_rounded,
                            color: ObsidianColors.textPrimary,
                            size: 21,
                          ),
                          title: const Text(
                            'Low Stock Alerts',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: const Text(
                            'Show alert dot when parts reach minimum stock',
                            style: TextStyle(
                              fontSize: 12,
                              color: ObsidianColors.textSecondary,
                            ),
                          ),
                          value: settings.lowStockAlerts,
                          onChanged: settings.setLowStockAlerts,
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          secondary: const Icon(
                            Icons.vibration_rounded,
                            color: ObsidianColors.textPrimary,
                            size: 21,
                          ),
                          title: const Text(
                            'Scanner Haptics',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: const Text(
                            'Vibrate when a barcode or QR is detected',
                            style: TextStyle(
                              fontSize: 12,
                              color: ObsidianColors.textSecondary,
                            ),
                          ),
                          value: settings.barcodeVibrate,
                          onChanged: settings.setBarcodeVibrate,
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          secondary: const Icon(
                            Icons.hub_outlined,
                            color: ObsidianColors.textPrimary,
                            size: 21,
                          ),
                          title: const Text(
                            'Project Connections',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: const Text(
                            'Show allocation splines on Vault canvas',
                            style: TextStyle(
                              fontSize: 12,
                              color: ObsidianColors.textSecondary,
                            ),
                          ),
                          value: settings.showConnections,
                          onChanged: settings.setShowConnections,
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          secondary: const Icon(
                            Icons.folder_outlined,
                            color: ObsidianColors.textPrimary,
                            size: 21,
                          ),
                          title: const Text(
                            'Show Projects on Vault',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: const Text(
                            'Display project nodes and allocation links on canvas',
                            style: TextStyle(
                              fontSize: 12,
                              color: ObsidianColors.textSecondary,
                            ),
                          ),
                          value: settings.showProjects,
                          onChanged: settings.setShowProjects,
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          secondary: const Icon(
                            Icons.attribution_outlined,
                            color: ObsidianColors.textPrimary,
                            size: 21,
                          ),
                          title: const Text(
                            'Show illustration credits',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: const Text(
                            'Display asset attribution cards on component pages',
                            style: TextStyle(
                              fontSize: 12,
                              color: ObsidianColors.textSecondary,
                            ),
                          ),
                          value: settings.showIllustrationCredits,
                          onChanged: settings.setShowIllustrationCredits,
                        ),
                        const Divider(height: 1),
                        _navRow(
                          icon: Icons.local_shipping_outlined,
                          title: 'Orders & Procurement',
                          subtitle: 'Track incoming deliveries and offline buys',
                          onTap: () => context.push('/orders'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Data Export / Import
                  _sectionLabel(Icons.upload_outlined, 'Data Export'),
                  const SizedBox(height: 8),
                  _sectionSurface(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.description_outlined,
                                size: 22,
                                color: ObsidianColors.textPrimary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Export / Import Data',
                                      style: ObsidianTypography.sans(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      'Backup or move your inventory offline',
                                      style: ObsidianTypography.sans(
                                        fontSize: 12,
                                        color: ObsidianColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _showExportSheet(context),
                                  icon: const Icon(Icons.upload_rounded, size: 16),
                                  label: const Text('Export'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _showImportDialog(context),
                                  icon: const Icon(Icons.download_rounded, size: 16),
                                  label: const Text('Import'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: TextButton.icon(
                              onPressed: () => _showResetDemoDialog(context),
                              icon: const Icon(
                                Icons.restart_alt_rounded,
                                size: 16,
                                color: ObsidianColors.coral,
                              ),
                              label: const Text(
                                'Reset Demo Data',
                                style: TextStyle(color: ObsidianColors.coral),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Attribution & Licenses
                  _sectionLabel(
                    Icons.verified_outlined,
                    'Attribution & Licenses',
                    trailing: const MiniSchematicDoodle(width: 58, height: 22),
                  ),
                  const SizedBox(height: 8),
                  _sectionSurface(
                    child: Column(
                      children: [
                        _navRow(
                          icon: Icons.menu_book_outlined,
                          title: 'Asset Credits & Licenses',
                          subtitle: 'Hardware artwork sources and license details',
                          onTap: () => context.push('/settings/credits'),
                        ),
                        const Divider(height: 1),
                        _navRow(
                          icon: Icons.article_outlined,
                          title: 'Package Licenses',
                          subtitle: 'Flutter & open-source dependency notices',
                          onTap: () => context.push('/settings/licenses'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // About
                  _sectionLabel(Icons.info_outline_rounded, 'About'),
                  const SizedBox(height: 8),
                  _sectionSurface(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          const EloRackLogoMark(
                            size: 24,
                            color: ObsidianColors.sand,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: 'EloRack  ',
                                        style: ObsidianTypography.sans(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                          color: ObsidianColors.textPrimary,
                                        ),
                                      ),
                                      TextSpan(
                                        text: 'v1.0.0',
                                        style: ObsidianTypography.mono(
                                          fontSize: 12.5,
                                          color: ObsidianColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Hardware Inventory & Workbench · Offline First',
                                  style: ObsidianTypography.sans(
                                    fontSize: 12,
                                    color: ObsidianColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Subtle maker footer
                  SizedBox(
                    height: 68,
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.centerRight,
                      children: const [
                        Positioned(
                          right: 68,
                          bottom: 12,
                          child: MakerEasterEggText(
                            text: '0 magic smoke ♡',
                            rotation: -0.07,
                            fontSize: 19,
                          ),
                        ),
                        Positioned(
                          right: -12,
                          bottom: -14,
                          child: CoffeeRingMark(size: 80, opacity: 0.44),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(IconData icon, String title, {Widget? trailing}) {
    return Row(
      children: [
        Icon(icon, size: 17, color: ObsidianColors.sand),
        const SizedBox(width: 8),
        Text(
          title,
          style: ObsidianTypography.sans(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            color: ObsidianColors.textPrimary,
          ),
        ),
        const Spacer(),
        ?trailing,
      ],
    );
  }

  Widget _sectionSurface({required Widget child}) => Material(
        color: ObsidianColors.surfacePrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: ObsidianColors.outlineSubtle),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      );

  Widget _navRow({
    required IconData icon,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
  }) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, size: 21, color: ObsidianColors.textPrimary),
      title: Text(
        title,
        style: ObsidianTypography.sans(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: ObsidianColors.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: ObsidianTypography.sans(
          fontSize: 12,
          color: ObsidianColors.textSecondary,
        ),
      ),
      trailing: onTap != null
          ? const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: ObsidianColors.textMuted,
            )
          : null,
    );
  }
}

/// Original lightweight line-art cat avatar doodle seen on the Settings reference.
class _CatMascotIcon extends StatelessWidget {
  final double size;

  const _CatMascotIcon({this.size = 40});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _CatMascotPainter(),
    );
  }
}

class _CatMascotPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final p = Paint()
      ..color = ObsidianColors.sand.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final head = Path()
      ..moveTo(s * 0.22, s * 0.42)
      ..lineTo(s * 0.20, s * 0.16)
      ..lineTo(s * 0.37, s * 0.30)
      ..quadraticBezierTo(s * 0.50, s * 0.26, s * 0.63, s * 0.30)
      ..lineTo(s * 0.80, s * 0.16)
      ..lineTo(s * 0.78, s * 0.42)
      ..quadraticBezierTo(s * 0.86, s * 0.64, s * 0.70, s * 0.78)
      ..quadraticBezierTo(s * 0.50, s * 0.88, s * 0.30, s * 0.78)
      ..quadraticBezierTo(s * 0.14, s * 0.64, s * 0.22, s * 0.42);
    canvas.drawPath(head, p);

    final fill = Paint()..color = ObsidianColors.sand;
    canvas.drawCircle(Offset(s * 0.38, s * 0.52), 2.1, fill);
    canvas.drawCircle(Offset(s * 0.62, s * 0.52), 2.1, fill);

    // Nose & tiny mouth
    final mouth = Path()
      ..moveTo(s * 0.44, s * 0.62)
      ..quadraticBezierTo(s * 0.50, s * 0.66, s * 0.50, s * 0.59)
      ..quadraticBezierTo(s * 0.50, s * 0.66, s * 0.56, s * 0.62);
    canvas.drawPath(mouth, p..strokeWidth = 1.5);

    // Whiskers
    canvas.drawLine(Offset(s * 0.12, s * 0.56), Offset(s * 0.26, s * 0.58), p);
    canvas.drawLine(Offset(s * 0.14, s * 0.64), Offset(s * 0.27, s * 0.63), p);
    canvas.drawLine(Offset(s * 0.88, s * 0.56), Offset(s * 0.74, s * 0.58), p);
    canvas.drawLine(Offset(s * 0.86, s * 0.64), Offset(s * 0.73, s * 0.63), p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
