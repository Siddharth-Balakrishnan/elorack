# EloRack — Obsidian Studio R03 Implementation Report

This report documents the R03 implementation built on top of the approved Obsidian Studio design system and R02 changes. `OBSIDIAN_STUDIO_IMPLEMENTATION.md`, `OBSIDIAN_STUDIO_R02_IMPLEMENTATION.md`, all approved `reference-images/`, and R01/R02 screenshot artifacts remain untouched. No R03 changes have been committed or pushed.

---

## 1. Critical Defect Fix — Stale Inventory Quantities Inside Vault (R03.1)

### Exact Root Cause
In R02, `ResolvedWorkbenchLayout` (`lib/features/vault/canvas/workbench_layout_engine.dart`) stored `Map<String, List<HardwareComponent>> byRack` containing snapshot copies of `HardwareComponent` objects. Inside `VaultScreen._resolveLayout(...)`, the memoization key hashed only `c.id` and `c.effectiveRackId`. When a user edited `Arduino R3` total quantity from `10` to `7` (without changing its ID or rack), the cache key stayed identical and returned the **stale `byRack` list still holding `totalQuantity: 10`**. Meanwhile, `ComponentDetailsScreen` and checkout read directly from `InventoryProvider` (`7 of 7 available`).

### Geometry / State Separation Fix
- Removed `HardwareComponent` snapshots from `ResolvedWorkbenchLayout`. It now caches **pure geometry and stable IDs only**: `componentIdsByRack` (`Map<String, List<String>>`), `rackRects`, `componentRects`, `projectRects`, `pinnedProjectIds`, `pinnedRackIds`, `annotations`, `procurementStickies`, `edges`, `worldOrigin`, and `worldSize`.
- `VaultScreen` resolves live `HardwareComponent` records directly from `inventory.getComponentById(id)` and live `HardwareProject` records from `projectProvider` on every build.
- Quantity, SKU, name, threshold, stock status, note, and allocation edits update Vault nodes immediately without forcing unnecessary layout recomputation.
- Verified end-to-end in `test/r03_test.dart` using the exact regression sequence: **10/10 → edit to 7/7 → checkout 2 (5/7) → return 1 (6/7) → receive 3 (9/10)**.

---

## 2. Relationship-Aware Layout, Negative Coordinates & Pinning (R03.2)

- **Negative world coordinates via `worldOrigin` rebasing**:
  - Previously `_resolveNearestFreeRect` disallowed `left < 12` / `top < 12`, preventing nodes from sitting left of Rack A (`x: 20`).
  - `ResolvedWorkbenchLayout` now computes `worldOrigin = Offset(minX, minY)` and maps all canvas Stack/CustomPaint positions through `toLocalRect` / `toLocalOffset`. When `worldOrigin` shifts during dragging, `_txController` translation is adjusted seamlessly so the viewport does not jump.
  - Default `SeedData.defaultProjectNodes` now places **Retro Handheld** cleanly to the left of **Rack A (Microcontrollers)** at `(-224, 196)`.
- **Relationship-aware scoring**:
  - Unpinned project nodes evaluate candidates around all four sides (left, right, above, below, corners) of every associated rack plus the geometric centroid of connected components.
  - Tuned placement weights in `WorkbenchLayoutEngine`:
    - `wDistance = 1.0`
    - `wUnrelatedRackCross = 4200.0`
    - `wEdgeCross = 680.0`
    - `wDisplacement = 0.55`
    - `wWorkspaceExpansion = 0.14`
    - `wCongestion = 260.0`
- **Explicit pinning**:
  - Added `isPinned` (default `false`, backwards-compatible JSON) to `RackLayout` and `ProjectNodeLayout`.
  - Manually dragging a node in Arrange Mode pins its position (shows subtle pin badge). Long-pressing a project node offers **Unpin (Auto Position)**.
  - **Auto Arrange** checks `workbench.hasPinnedNodes` and prompts **Keep Pinned** vs **Reset All**.
- **Obstacle-aware spline routing** (`lib/features/vault/canvas/connection_painter.dart`):
  - Picks left/right/top/bottom anchor pairs dynamically from relative geometry.
  - Detours smoothly around unrelated rack rectangles via corridor quadratic Bézier waypoints when a direct segment would cross an unrelated rack.
- **Legacy demo note cleanup** (R03 §13.1):
  - Added a one-time scoped migration in `LocalStorageService` (`elorack_mig_r03_legacy_order_note`) removing **only** the known legacy R01 hardcoded demo annotation ID `'note-w5500-order'`. User-created manual annotations (even with text like `"Ordered 10 capacitors"`) are preserved untouched.

---

## 3. Compact Headers, Search/Filters, Minimap & Inventory List (R03.3)

- **Global header simplification**: Removed the repeated `EloRack | Obsidian Studio` strip and promotional subtitles from Vault, Projects, Scan, Project Profile, Component Details, Orders, Order Details, Create Order, Inventory List, Asset Library, and Asset Credits. Retained the full `StudioHeader` exclusively on the main **Settings** screen (without promotional subtitle).
- **Compact Vault controls**: Single row `[ Search components... Filter ] [Minimap] [List]`:
  - `lib/features/vault/widgets/vault_filter_sheet.dart`: multi-criteria filters (category, rack, tags, available/low/out-of-stock, allocated, incoming orders) with active badge count, Apply Filters, and Clear All.
  - Persisted `showMinimap` toggle (`SettingsProvider`); hiding removes the minimap overlay completely.
  - Dedicated lazy-rendered **`/vault/inventory`** (`lib/screens/vault/inventory_list_screen.dart`) with counts, search, filters, 6 sort modes (Name, Category, Available Qty, Total Qty, Recently Updated, Location), incoming indicator, tap to open Component Details, and **Locate on Vault**.
- **Collapsible canvas toolbar** (`lib/features/vault/canvas/canvas_toolbar.dart`): Collapses to a single tune button (expanding to Browse/Arrange, Connections, Zoom In, Zoom Out, Collapse) plus an **independent Focus / Fit-to-view button** always visible when collapsed.

---

## 4. Technical Specification Dictionary, Inline Autocomplete & Direct Procurement (R03.4)

- **Reproducible pipeline**: `tools/component_catalogue/build_spec_dictionary.py` generated:
  - `assets/catalogue/spec_dictionary.json` (`39,952` bytes)
  - `tools/component_catalogue/reports/spec_dictionary_report.json`
- **Actual dictionary statistics**:
  - Canonical specification keys: **108**
  - Aliases: **207**
  - Enumerated categorical values: **207** (separating hardware host interfaces from application-layer network protocols)
  - Supported units: **67**
  - Sources: **2** (IEC/IEEE electronics parameter taxonomy + KiCad 8.0.8 observed metadata keys)
- **Offline loader & editors**:
  - `lib/models/spec_field.dart` & `lib/services/spec_dictionary_service.dart` (loaded in `lib/main.dart`, 100% offline, lossless compatibility with legacy `Map<String, String>` specs and custom keys).
  - `lib/widgets/spec_picker_sheet.dart` (multi-select key picker with category `Rec` badges, search, checkboxes, `Add N Specifications`, `+ Add custom specification`).
  - `lib/widgets/spec_value_editor.dart` (typed editors for `text`, `integer`, `decimal`, `numberUnit`, `rangeUnit`, `singleSelect`, `multiSelect` with custom option chip, `boolean`).
- **Inline component autocomplete**: Typing ≥ 2 characters into `Component Name` on `IntakeComponentScreen` displays compact fuzzy suggestions and `+ Add "<typed>" as custom component` inline without stealing focus or opening a modal. Preserves user-edited subtitle/links/tags/specs.
- **Direct component procurement**: `ComponentDetailsScreen` now displays a prominent **Order More** button below `Checkout Part` / `Restock` plus an amber **Incoming** card (`units · orders · Expected date [View]`) whenever pending orders exist.

---

## 5. Batch Checkout, Compact Graph & Edit Profile Redesign (R03.5)

- **Atomic batch checkout**: Added `BatchCheckoutItem` and `ProjectProvider.checkoutBatchParts(...)` merging duplicate component IDs and validating **every** line against live authoritative stock before mutating anything. Tags ledger entries with a common `[Batch <id>]` marker.
- **Checkout chooser**: `lib/widgets/checkout_mode_sheet.dart` (`Single Component` vs `Multiple Components` vs `Cancel`).
- **Batch Checkout screen** (`/checkout/batch`, `lib/screens/checkout/batch_checkout_screen.dart`): expandable/collapsible component cards, duplicate merging, bottom count summary, and **Review Checkout** confirmation sheet with predicted remaining availability per part.
- **Compact allocation graph**: `_ProjectAllocationGraph` in `ProjectProfileScreen` adapts height to content (`104dp` for 1 part, `124dp` for 2 parts, `210dp` for 3+ parts).
- **Edit Profile bottom sheet** (`lib/widgets/edit_profile_sheet.dart`): scrollable rounded Obsidian Studio sheet with live avatar & display preview, 6 bundled geometric avatar choices, Personal Information, Workbench, and Contact (with email format validation).

---

## 6. Real File Exports, v4 Backup & Attribution Polish (R03.6)

- **Zero-permission Android SAF integration**:
  - Added `MethodChannel('app.elorack/files')` inside `android/app/src/main/kotlin/com/example/elorack/MainActivity.kt` implementing `saveFile` (`Intent.ACTION_CREATE_DOCUMENT`) and `openJsonFile` (`Intent.ACTION_OPEN_DOCUMENT`). Zero new pub.dev dependencies and zero unrestricted storage permissions added.
  - Desktop fallback in `lib/services/file_export_helper.dart` writes collision-safe copies to `~/Downloads`.
- **Timestamped filenames & CSV safety**:
  - `ExportService.timestampedFilename(...)` emits filesystem-safe `elorack_backup_YYYY-MM-DD_HH-mm-ss.{json,csv}` (no colons).
  - CSV export neutralizes leading formula-injection characters (`=`, `+`, `-`, `@`, `\t`, `\r`) with a leading `'`, and is clearly labeled as a spreadsheet inventory export.
- **Full restorable JSON backup (`schemaVersion: 4`)**: Includes `components`, `projects`, `transactions`, `orders`, `racks`, `projectNodes`, `annotations`, `customCatalogue`, and `settings` (backwards-compatible with v1–v3 imports).
- **Export/Import dialogs**: Show filename, timestamp, byte size, record counts, collapsible preview toggle, `Copy`, `Close`, and primary `Download` button; Import dialog adds **Pick JSON File** alongside paste-based import. Fixed missing `Material` wrapper on `_showExportSheet` `ListTile`s.
- **Asset Credits clarity**: Removed description truncation (`maxLines: 3`) and added an explicit **Component Catalogue & Specification Dictionary** card accurately attributing **KiCad 8.0.8 Official Symbol Libraries (Metadata Only)** while noting KiCad 3D renders remain planned.

---

## 7. Dependencies Added
- **None** — R03 uses zero new third-party Dart/pub packages (uses native Android SAF `MethodChannel` and stdlib/existing packages only).

---

## 8. Verification Results
- `flutter analyze`: **No issues found!**
- `flutter test test/widget_test.dart test/r02_test.dart test/r03_test.dart`: **32/32 passed**
- `flutter test --update-goldens test/r03_screenshots_test.dart`: **15/15 passed**
- Screenshots generated under `artifacts/obsidian-studio/r03/`:
  - `vault-compact-minimap-on.png`
  - `vault-minimap-off-toolbar-expanded.png`
  - `vault-relationship-fit.png`
  - `inventory-list.png`
  - `filter-sheet.png`
  - `details-incoming-order-more.png`
  - `inline-autocomplete.png`
  - `spec-picker.png`
  - `spec-value-multiselect.png`
  - `edit-profile.png`
  - `checkout-mode-sheet.png`
  - `batch-checkout.png`
  - `compact-allocation-graph.png`
  - `settings.png`
  - `export-json-dialog.png`

---

## 9. Known Limitations & Remaining Physical-Device Checks
- **No physical Android/iOS device is attached in this Linux environment.** Please verify manually on-device:
  1. Android SAF **Save-As** document creation (`Download`) for both `.json` and `.csv` and **Pick JSON File** import.
  2. Live touch drag of `Retro Handheld` to the left of Rack A in Arrange Mode and persistence across full app kill/relaunch.
  3. Live Vault stock updates immediately after editing quantity, checking out (single & batch), returning, and receiving an order.
  4. Inline autocomplete & spec picker usability while the Android soft keyboard is open.
  5. `mobile_scanner` camera lifecycle across tab switches and app backgrounding.
- **Persistence atomicity**: Multiple `SharedPreferences` keys (`components`, `projects`, `transactions`, `orders`) are still written sequentially rather than in an ACID SQLite transaction. Batch checkout validates all lines strictly prior to mutating any record, and receipt idempotency prevents duplicate stock application.
- **Minor visual polish note**: On ultra-narrow 360dp phones, `Alex Vardhan` slightly ellipsizes beside the `Edit Profile` pill on the Settings profile card (no overflow exception).
- **Non-Android mobile targets**: `FileExportHelper` implements Android SAF + desktop `~/Downloads`; iOS/web file saving is not yet wired.
