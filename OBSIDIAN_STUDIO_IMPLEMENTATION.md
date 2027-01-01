# EloRack — Obsidian Studio Implementation Record

## Summary

EloRack has been redesigned from its legacy light glassmorphism theme to the approved **Obsidian Studio** visual identity while retaining and improving offline-first inventory, allocation, scanning, and project management workflows.

## Architecture & Design System

- **Centralised tokens**:
  - `lib/core/theme/obsidian_colors.dart` — warm charcoal/obsidian palette sampled from the six approved reference images (`#151211` canvas, `#201C19` primary surface, `#26221F` secondary surface, `#3E3832` hairline border, `#F2ECE1` soft cream text, `#A6C49D` / `#64785D` botanical sage, `#DFBB8D` warm sand, `#E9B46F` amber, `#ED9279` coral, `#EECA79` sticky note yellow).
  - `lib/core/theme/obsidian_tokens.dart` — spacing scale, radii, dock clearance metrics.
  - `lib/core/theme/obsidian_typography.dart` — locally bundled **Inter**, **JetBrains Mono** (with sans fallback so currency symbols such as `₹`, `€`, `£` render cleanly), and **Caveat** (SIL OFL 1.1). `google_fonts` runtime dependency removed.
  - `lib/core/theme/obsidian_theme.dart` — Material 3 dark theme, inputs, buttons, switches, dialogs, bottom sheets, sliders, menus, and date pickers.
  - Legacy `AppColors`, `AppTypography`, and `AppTheme` delegate directly to Obsidian Studio so no legacy light UI remains reachable.
- **Shared shell & organic chrome**:
  - `StudioBackground`, `StudioHeader` / `StudioSubHeader`, `StudioNavigationDock` (warm-sand active pill on Vault/Projects; muted-sage active pill on Scan/Settings), `OrganicSurface`, `TapedPaperCard`, `StudioCard`, `SegmentedStockBar`, `WarningStickerBadge`, `TestLedPill`, and lightweight vector maker doodles (`EloRackLogoMark`, `HeaderHatchStrokes`, `SmilingChipDoodle`, `SparkStrokes`, `CoffeeRingMark`, `MakerEasterEggText`, `MiniSchematicDoodle`, `DotGridPainter`).

## Infinite Vault Workbench

- Genuine world-coordinate spatial canvas (`InteractiveViewer` + `TransformationController`, dynamic world bounds computed from actual racks, project nodes, and annotations).
- Racks group components by actual physical storage location (`effectiveRackId`, explicit `rackId` or derived bin prefix — never fabricated from category alone).
- Live Bézier splines (`WorkbenchConnectionPainter`) derived exclusively from active `project.allocations` plus curved attachment lines for editable workbench annotations.
- Browse vs Arrange modes: tap opens details/projects/editors; long-press on components opens contextual actions; Arrange mode enables dragging racks, project nodes, and annotations with local persistence.
- Fixed screen-space interactive `WorkbenchMinimap` (tap/drag to pan, fit-to-view button) and floating vertical `CanvasToolbar` (mode toggle, connection visibility toggle, zoom in/out, fit-to-view).
- Semantic zoom (`overview` / `normal` / `detailed`) with hysteresis.
- Live Vault search matching name, SKU, subtitle, category, bin/shelf/rack, tags, and allocated project names, with smooth pan-to-component and temporary highlight.

## Data Integrity & Persistence Fixes

- **SeedData phantom allocations fixed**: `inUseQuantity` now equals the exact sum of active project allocations for every seeded component (8 components, 72 total units, 4 projects, 11 units allocated, 1 low-stock W5500 Ethernet Module).
- **Nullable `copyWith` clearing fixed**: sentinel `_unset` pattern allows clearing `vendor`, `unitPrice`, `datasheetUrl`, `pinoutUrl`, `notes`, `rackId`, `assetId`, `targetDate`, and `heroAssetId`.
- **Safe JSON persistence**: `LocalStorageService` catches corrupt JSON, stores the raw payload under `*_corrupt_backup`, and surfaces `lastLoadWarning` instead of silently overwriting data. New keys persist racks, project node layouts, workbench annotations, and scan history with automatic migration for existing installs.
- **Strict JSON backup validation**: `ExportService.parseAndValidateJson` rejects invalid syntax, duplicate IDs, negative quantities, dangling component IDs, and over-allocations before replacing local records.
- **Configured currency respected** across `IntakeComponentScreen`, `ComponentDetailsScreen`, and `ExportService.exportAsCsv`.
- **Android external URL intents**: added `https` and `http` `<queries>` entries in `android/app/src/main/AndroidManifest.xml`.
- **Camera lifecycle**: `ScanScreen` receives `isTabActive` from `AppRouter` and observes `WidgetsBindingObserver` so the camera stops when the tab is hidden or app backgrounds, with duplicate-frame suppression and real persisted `ScanHistoryEntry` records.

## Hardware Asset Registry & Provenance

- Local catalogue: `assets/catalogue/hardware_catalogue.json` + `HardwareAssetRegistry` + strict variant-safe `HardwareAssetResolver`.
- Bundled transparent WebP illustrations (256 KB total in `assets/hardware/`, original EloRack studio artwork):
  - `esp32_wroom_32d.webp`
  - `arduino_nano_r3.webp`
  - `dht22_sensor.webp`
  - `hc_sr04.webp`
  - `sg90_servo.webp`
  - `w5500_ethernet.webp`
  - `relay_4ch.webp`
  - `dip8_ic.webp` (family/package representation)
- Bundled OFL 1.1 fonts & licenses in `assets/fonts/` and `assets/licenses/`.

## Known Limitations & Honest Gaps

- **PN532 NFC Reader raster illustration**: deferred due to image generation quota cap; currently rendered honestly via Tier 3 procedural red spiral-antenna PCB footprint (`HardwareIllustration`).
- **Asset Credits photographic hero banner**: deferred due to image generation quota cap; currently rendered with an original vector workbench banner labeled `"Original vector art"` (not cropped from the reference screenshot).
- **Local gallery image scanning**: not bundled because no image-picker plugin is installed; tapping the gallery button displays an honest notice directing users to live camera or Manual Entry.
- **Device camera testing**: no physical Android/iOS device or emulator was connected in this Linux environment, so live camera scanning and haptic feedback were verified statically and via widget tests rather than on-device hardware.
- **Exports / imports**: JSON/CSV export uses preview & copy to clipboard; JSON import accepts pasted backup payloads with strict validation (no OS file-picker plugin added).
- **App version**: read directly as `1.0.0` (matching `pubspec.yaml`); `package_info_plus` not added.

## Verification Artifacts

Rendered Flutter screenshots (852×1846, 2× DPR) and side-by-side reference comparisons:

- `artifacts/obsidian-studio/vault.png` · `comparisons/vault-compare.png`
- `artifacts/obsidian-studio/projects.png` · `comparisons/projects-compare.png`
- `artifacts/obsidian-studio/scan.png` · `comparisons/scan-compare.png`
- `artifacts/obsidian-studio/settings.png` · `comparisons/settings-compare.png`
- `artifacts/obsidian-studio/component-details.png` · `comparisons/component-details-compare.png`
- `artifacts/obsidian-studio/asset-credits.png` · `comparisons/asset-credits-compare.png`
