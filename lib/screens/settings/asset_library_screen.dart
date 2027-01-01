import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/assets/hardware_asset_registry.dart';
import '../../core/assets/hardware_illustration.dart';
import '../../core/theme/obsidian_colors.dart';
import '../../core/theme/obsidian_tokens.dart';
import '../../core/theme/obsidian_typography.dart';
import '../../core/widgets/studio_background.dart';
import '../../core/widgets/studio_header.dart';

class AssetLibraryScreen extends StatelessWidget {
  const AssetLibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final assets = HardwareAssetRegistry.instance.effectiveAssets;

    return Scaffold(
      backgroundColor: ObsidianColors.canvas,
      body: StudioBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              const StudioHeader(showHatch: true, showActions: false),
              StudioSubHeader(
                title: 'Asset Library',
                subtitle: '${assets.length} locally bundled hardware illustrations',
                onBack: () => context.pop(),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(
                    ObsidianTokens.pagePaddingH,
                    6,
                    ObsidianTokens.pagePaddingH,
                    28,
                  ),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.92,
                  ),
                  itemCount: assets.length,
                  itemBuilder: (_, idx) {
                    final a = assets[idx];
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: ObsidianColors.surfacePrimary,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: ObsidianColors.outlineSubtle),
                      ),
                      child: Column(
                        children: [
                          Expanded(
                            child: Center(
                              child: HardwareIllustration.byAssetId(
                                assetId: a.id,
                                size: 96,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            a.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ObsidianTypography.sans(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: ObsidianColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${a.representationType.name} · ${a.licenseId}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ObsidianTypography.mono(
                              fontSize: 10,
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
}
