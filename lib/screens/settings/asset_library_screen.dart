import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/assets/hardware_asset_registry.dart';
import '../../core/assets/hardware_asset_resolver.dart';
import '../../core/assets/hardware_illustration.dart';
import '../../core/theme/obsidian_colors.dart';
import '../../core/theme/obsidian_tokens.dart';
import '../../core/theme/obsidian_typography.dart';
import '../../core/widgets/organic_surface.dart';
import '../../core/widgets/studio_background.dart';
import '../../core/widgets/studio_header.dart';

/// Unified Obsidian Studio Asset Library (R03.3.4).
///
/// Default view presents the 24 active flat orthographic procedural hardware
/// families rendered through the EXACT same [HardwareIllustration] painter used
/// by Vault and Component Details. Legacy 3D WebP renders remain safely
/// preserved under a clearly separated secondary tab.
class AssetLibraryScreen extends StatefulWidget {
  const AssetLibraryScreen({super.key});

  @override
  State<AssetLibraryScreen> createState() => _AssetLibraryScreenState();
}

class _AssetLibraryScreenState extends State<AssetLibraryScreen> {
  bool _showLegacy = false;

  @override
  Widget build(BuildContext context) {
    final flat = HardwareAssetResolver.flatFamilies;
    final legacy = HardwareAssetRegistry.instance.effectiveAssets;

    return Scaffold(
      backgroundColor: ObsidianColors.canvas,
      body: StudioBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StudioSubHeader(
                title: 'Asset Library',
                titleFontSize: 25,
                subtitle: _showLegacy
                    ? '${legacy.length} preserved legacy 3D renders'
                    : '${flat.length} active flat illustrations',
                onBack: () => context.pop(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  ObsidianTokens.pagePaddingH,
                  0,
                  ObsidianTokens.pagePaddingH,
                  10,
                ),
                child: Row(
                  children: [
                    _tabChip(
                      label: 'Active Flat (${flat.length})',
                      selected: !_showLegacy,
                      onTap: () => setState(() => _showLegacy = false),
                    ),
                    const SizedBox(width: 8),
                    _tabChip(
                      label: 'Legacy 3D (${legacy.length})',
                      selected: _showLegacy,
                      onTap: () => setState(() => _showLegacy = true),
                    ),
                  ],
                ),
              ),
              if (_showLegacy)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    ObsidianTokens.pagePaddingH,
                    0,
                    ObsidianTokens.pagePaddingH,
                    10,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: ObsidianColors.amberTint,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: ObsidianColors.amber.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      'Archived isometric renders preserved for attribution & compatibility. Not used in the default UI.',
                      style: ObsidianTypography.sans(
                        fontSize: 11.5,
                        color: ObsidianColors.amber,
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: _showLegacy
                    ? GridView.builder(
                        padding: EdgeInsets.fromLTRB(
                          ObsidianTokens.pagePaddingH,
                          4,
                          ObsidianTokens.pagePaddingH,
                          28 + MediaQuery.paddingOf(context).bottom,
                        ),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.90,
                        ),
                        itemCount: legacy.length,
                        itemBuilder: (_, idx) {
                          final a = legacy[idx];
                          return OrganicSurface(
                            variant: idx,
                            cornerRadius: 20,
                            waveAmplitude: 2.5,
                            color: ObsidianColors.surfacePrimary,
                            borderColor: ObsidianColors.outlineSubtle,
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              children: [
                                Expanded(
                                  child: Center(
                                    child: HardwareIllustration.byAssetId(
                                      assetId: a.id,
                                      size: 86,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  a.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: ObsidianTypography.sans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: ObsidianColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'legacy · ${a.licenseId}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: ObsidianTypography.mono(
                                    fontSize: 9.5,
                                    color: ObsidianColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      )
                    : GridView.builder(
                        padding: EdgeInsets.fromLTRB(
                          ObsidianTokens.pagePaddingH,
                          4,
                          ObsidianTokens.pagePaddingH,
                          28 + MediaQuery.paddingOf(context).bottom,
                        ),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.92,
                        ),
                        itemCount: flat.length,
                        itemBuilder: (_, idx) {
                          final f = flat[idx];
                          return OrganicSurface(
                            variant: idx,
                            cornerRadius: 20,
                            waveAmplitude: 2.5,
                            color: ObsidianColors.surfacePrimary,
                            borderColor: ObsidianColors.outlineSubtle,
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              children: [
                                Expanded(
                                  child: Center(
                                    child:
                                        HardwareIllustration.byProceduralKind(
                                      kind: f.kind,
                                      size: 74,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  f.displayName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: ObsidianTypography.sans(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: ObsidianColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${f.category.shortLabel} · ${f.kind}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: ObsidianTypography.mono(
                                    fontSize: 9.5,
                                    color: ObsidianColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected ? ObsidianColors.sageTint : ObsidianColors.surfaceSecondary,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? ObsidianColors.sageBorder
                  : ObsidianColors.outline,
            ),
          ),
          child: Text(
            label,
            style: ObsidianTypography.sans(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected
                  ? ObsidianColors.sage
                  : ObsidianColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
