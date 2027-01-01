# EloRack — Obsidian Studio R02 Implementation Report

This report documents the R02 implementation delivered on top of the approved Obsidian Studio design system (R01 checkpoint commit `5a16204fe79749e3dd399bdef226b92ec67cdceb`). `OBSIDIAN_STUDIO_IMPLEMENTATION.md` has been preserved untouched.

---

## 1. Summary of Changes

R02 resolves the defects discovered during physical Android device testing (`Dev_SS/Rev_3/`), adds a complete offline-first procurement & order-management subsystem with live Vault sticky notes, introduces a reproducible offline Hardware Component Catalogue (1,242 verified unique parts), adds a persisted global `Show illustration credits` toggle, and fixes compact 360dp layout issues.

### 1.1 Critical Bug Fix — Project Nodes in Vault Cannot Be Opened
- **Root causes found**:
  - `VaultProjectNode` used `InkWell` inside `InteractiveViewer`, where gesture-arena arbitration competed with parent drag/tap recognisers.
  - Background tap-to-deselect `GestureDetector` wrapped `InteractiveViewer`, intercepting node taps.
- **Fixes**:
  - Replaced `InkWell` in `lib/features/vault/widgets/vault_nodes.dart` with `GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, onLongPress: onLongPress)`.
  - Moved the background tap-to-deselect `GestureDetector` inside the world `Stack` behind interactive layers in `lib/features/vault/vault_screen.dart` with `HitTestBehavior.translucent`.
  - Marked `WorkbenchConnectionPainter` with `IgnorePointer`.
  - Verified in `test/r02_test.dart` that tapping `Smart Garden IoT` (both initially and after inserting `Arduino Uno R3` and fitting view) pushes `ProjectProfileScreen`, and popping back restores the exact `TransformationController` matrix unchanged.

### 1.2 Critical Bug Fix — Reactive Spatial Layout & Collision Avoidance
- Added `lib/features/vault/canvas/workbench_layout_engine.dart` (`WorkbenchLayoutEngine.compute` and `autoArrange`, returning `ResolvedWorkbenchLayout` and `ProcurementStickySpec`).
- **Deterministic invariants**:
  - Rack bounding rects grow/shrink dynamically with member component count.
  - Downstream racks shift downward cleanly when an upper rack expands (e.g., adding `Arduino Uno R3` to Rack A expands Rack A and pushes Rack D down with zero overlap).
  - Project nodes, user annotations, and auto-derived procurement sticky notes resolve collisions via deterministic minimal-displacement search (`_resolveNearestFreeRect`).
  - Existing preferred positions are preserved when unobstructed.
  - Explicit **Auto** arrange button added to the Arrange Mode bar (`WorkbenchProvider.applyAutoArrange`).
  - Live layout calculation is memoized in `_VaultScreenState._resolveLayout` against a lightweight data signature so pan/zoom frames do **not** recompute collision resolution.
- **Performance**: Verified in `test/r02_test.dart` that 10 racks × 100 components computes cleanly with zero overlaps in `< 250 ms`.

### 1.3 Procurement & Order Management Subsystem
- **Models**: `lib/models/purchase_order.dart` (`OrderStatus`, `PurchaseOrderItem`, `PurchaseOrder` with `appliedReceiptIds` idempotency guard and `isOfflinePurchase`).
- **State & Persistence**: `lib/providers/procurement_provider.dart` persisted under `elorack_orders_v1` in `LocalStorageService` and included in `measurePersistedBytes()`.
- **Strict stock accounting**:
  - `totalQuantity` = physically received inventory
  - `inUseQuantity` = active project allocations
  - `availableQuantity` = `totalQuantity - inUseQuantity`
  - `incomingQuantity` = outstanding units across pending orders (never inflates physical stock)
- **Workflows & Screens**:
  - `/orders` (`lib/screens/orders/orders_screen.dart`) — secondary screen accessible from the Vault `Orders (N)` header pill, Settings, and Quick Add (keeps 4 primary bottom-nav tabs). Supports search, `All / Pending / Received / Cancelled` filters, summary strip, and functional `Order received` checkbox triggering confirmation.
  - `/orders/:id` (`lib/screens/orders/order_details_screen.dart`) — metadata, external tracking URL (`url_launcher`), shipping/discount/cost breakdown, ordered/received/pending rows, `Receive Items` CTA, and safe `Cancel Order` confirmation.
  - `/orders/new` (`lib/screens/orders/create_order_screen.dart`) — multi-item order creation with shared `CataloguePickerSheet` and `Purchased offline / Already received` checkbox (hides delivery/ETA/tracking fields and records immediate stock receipt without generating a pending sticky note).
  - `lib/widgets/receive_order_sheet.dart` — partial/full confirmation sheet with destination bin/shelf confirmation and per-submission UUID `receiptId` preventing duplicate application.
  - Unchecking an already-received order on `/orders` never silently removes stock; it prompts the user to use Audit in Component Details.
- **Automatic Procurement Sticky Notes**:
  - Removed the hardcoded fake `"Ordered 5 more!"` demo annotation from `SeedData`.
  - Pending orders automatically derive `ProcurementStickySpec` yellow sticky notes attached via warm-sand Bézier splines in `WorkbenchConnectionPainter`.
  - Multiple pending orders targeting the same component aggregate into one sticky note (`"<qty> incoming\n<n> orders"`).
  - Tapping a sticky note opens `/orders/:id` (single order) or `/orders?componentId=...` (multiple orders).
  - Partial receipts update the count immediately; full receipt or cancellation removes the sticky note automatically.
- **Entry points**: Vault header `Orders` pill, Vault component long-press menu (`Order More / Record Purchase`), Quick Add (`New Order / Purchase`), Low Stock Alerts (`Order more` truck icon), Component Details overflow menu & incoming badge, and Settings.

### 1.4 Offline Hardware Component Catalogue
- Kept cleanly decoupled from `HardwareAssetRegistry` (visual renders) so any part is searchable even without a dedicated studio WebP illustration.
- **Reproducible pipeline** under `tools/component_catalogue/`:
  - `sources.json` — pinned official **KiCad 8.0.8** `.kicad_sym` libraries (`CC-BY-SA-4.0 WITH KiCad-libraries-exception`) + EloRack curated maker entries.
  - `build_catalogue.py` — downloads/caches upstream symbols (raw cache kept under `tools/component_catalogue/cache/`, **not** bundled in the app), normalises, deduplicates, validates schema/provenance, and emits:
    - `assets/catalogue/component_catalogue.json` (`754,219` bytes)
    - `assets/catalogue/catalogue_sources.json`
    - `tools/component_catalogue/reports/quality_report.json`
  - `README.md` — pipeline usage & licensing documentation.
- **Actual catalogue statistics** (from `quality_report.json`):
  - Collected: **1,247**
  - Rejected sub-symbols: **0**
  - Merged duplicates: **5**
  - Accepted unique entries: **1,242**
  - By category:
    - `sensors`: **312**
    - `power`: **261**
    - `communication`: **215**
    - `actuators`: **165**
    - `displays`: **99**
    - `passives`: **83**
    - `microcontrollers`: **65**
    - `misc`: **42**
- **Flutter integration**:
  - `lib/models/catalogue_entry.dart` & `lib/providers/catalogue_provider.dart` (bundled read-only JSON + separate persisted `elorack_custom_catalogue_v1` user extension).
  - Exact, prefix, alias, MPN, tag, and Levenshtein fuzzy search (e.g., `"Ardiuno R3"` returns `Arduino Nano R3`, `Arduino UNO R2`, `Arduino Uno R3`, `Arduino Mega 2560 R3` distinctly).
  - Bare `ESP32-WROOM-32D` and `ESP32 DevKit V1` remain distinct identities.
  - Shared `lib/widgets/catalogue_picker_sheet.dart` used in both **New Component** and **New Order / Offline Purchase**.
  - Selecting a catalogue entry in `IntakeComponentScreen` prefills name, category, description, specifications, package/footprint specs, tags, datasheet/pinout URLs, verified asset ID, and generates a collision-free SKU; detects existing Vault entries and offers `Open Existing` vs `Add in Another Bin`.
  - Unknown entries offer `+ Add "<typed>"` custom registration saved in the separate local custom catalogue.

### 1.5 Global Illustration Credits Preference
- Added persisted `showIllustrationCredits` (default `true`) in `LocalStorageService` and `SettingsProvider`.
- Added `Show illustration credits` toggle in `SettingsScreen`.
- When disabled, `ComponentDetailsScreen` immediately removes the taped `Illustration credits` card and its vertical space.
- The dedicated Asset Credits & Licenses screen (`/settings/credits`) and all catalogue attribution metadata remain intact and accessible.

### 1.6 Real-Device Android UI Corrections (360dp Verified)
- **Component Details tabs**: Horizontally scrollable pill tabs prevent `Overview` from truncating to `Overvi...`; `titleFontSize: 22` prevents `Component Details` header clipping on 360dp phones.
- **Projects cards**: Fixed the compact-width branch that hid status, target date, and priority on 360dp devices; all metadata (status, target date, priority, distinct part types, allocated units, progress bar, percentage) now displays cleanly.
- **Project Profile**: Removed the arbitrary hardcoded `HEALTH` score from the hero card and progress dialog; increased bottom scroll padding to clear the `Checkout Part` FAB.
- **Studio Header**: Made `Obsidian Studio` expand/ellipsize cleanly on 360dp widths and hid right-side hatch strokes below 400dp so header actions never overflow.
- **Vault default viewport & summary**: Improved initial browsing zoom (`(width / 540).clamp(0.68, 0.90)`) so rack contents read comfortably on launch; tightened summary spacing so `units | racks | low stock | incoming` fit on one line.
- **Create Order screen**: Wrapped `CheckboxListTile` in `Material(type: MaterialType.transparency)` to fix the `ListTile` splash assertion and made empty-items button text `Flexible`.
- **Scan & Settings**: Increased bottom scroll padding so bottom rows fully clear the floating navigation dock.

---

## 2. Export / Import & Migration Notes
- `ExportService.exportAsJson` upgraded to `schemaVersion: 3` including `orders`.
- `ExportService.parseAndValidateJson` remains backwards-compatible with v1/v2 exports that omit `orders` (preserving `currentOrders`).
- New `SharedPreferences` keys (`elorack_orders_v1`, `elorack_custom_catalogue_v1`, and `showIllustrationCredits` inside settings) default safely when absent — existing user inventory, projects, allocations, and annotations are untouched without reset.

---

## 3. Verification Results

- **`flutter analyze`**: `No issues found!`
- **`flutter test test/widget_test.dart test/r02_test.dart`**: **24/24 passed**
  - All 13 R01 business-rule & asset tests pass.
  - 11 new R02 tests pass:
    - Reactive layout: Arduino Uno R3 added to Rack A (expands, zero overlaps, deletes cleanly), brand new Rack F, procurement sticky create/aggregate/partial/clear, 10×100 scalability benchmark (`< 250 ms`).
    - Procurement: place without stock change, partial receive, duplicate `receiptId` idempotency guard, over-receive rejection, full receive, cancel, offline purchase, persistence reload, v3 JSON round-trip & v2 backwards compatibility.
    - Catalogue: `>= 1,000` verified entries, exact lookup, fuzzy `"Ardiuno R3"`, distinct `ESP32-WROOM-32D` vs `ESP32 DevKit V1`, persistent custom entry.
    - Widgets: Vault `Smart Garden IoT` tap -> `ProjectProfileScreen` -> exact `TransformationController` matrix preserved on pop; displaced project node tappable after adding Uno R3 + Fit-to-View; `HEALTH` absent; `showIllustrationCredits` toggle hides taped card & persists; 360dp `ProjectsHubScreen` & `LowStockSheet` zero overflow.
- **`flutter test --update-goldens test/r02_screenshots_test.dart`**: **13/13 passed**
- **R02 screenshots generated** under `artifacts/obsidian-studio/r02/`:
  - `vault-before.png`
  - `vault-after-uno.png`
  - `vault-procurement-sticky.png`
  - `vault-fit-uno-and-sticky.png`
  - `orders.png`
  - `order-details.png`
  - `receipt-confirmation.png`
  - `offline-purchase.png`
  - `catalogue-search.png`
  - `custom-component.png`
  - `details-credits-on.png`
  - `details-credits-off.png`
  - `projects-360dp.png`

---

## 4. Known Limitations & Remaining Real-Device Checks
- **No physical Android/iOS device is attached in this Linux environment.** Please verify on your physical device:
  1. Touch panning/pinch-zoom smoothness and project-node tapping feel on real touchscreens.
  2. Data persistence across full app kill & relaunch (components, orders, custom catalogue entries, `showIllustrationCredits` toggle, canvas layout).
  3. Live `mobile_scanner` camera lifecycle when switching tabs and backgrounding the app.
  4. External tracking URL launch (`url_launcher`) on Android 11+ devices.
  5. Soft keyboard insets inside `CreateOrderScreen`, `ReceiveOrderSheet`, and `CataloguePickerSheet`.
- **Single-key `shared_preferences` writes**: Inventory stock updates and order receipts write separate JSON keys sequentially rather than an ACID SQLite transaction. Idempotent `receiptId` tracking prevents duplicate receipt application, and the JSON corruption recovery backup remains active.
- **Asset coverage**: Only 8 bundled studio WebP renders exist (`assets/hardware/*.webp`); `PN532 NFC Reader` uses the procedural Tier 3 PCB footprint, and catalogue parts without dedicated renders fall back cleanly to category vector icons.
- **Raw pipeline cache**: `tools/component_catalogue/cache/` stores raw downloaded KiCad `.kicad_sym` files for reproducible rebuilds; they are not included in `pubspec.yaml` assets and do not increase app binary size.
- **Commit status**: Per instructions, R02 changes have not been committed or pushed to git.
