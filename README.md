<div align="center">

# EloRack

**Offline-first electronic hardware inventory and spatial workbench manager built with Flutter.**

Track physical components, storage racks, technical specifications, project allocations, and incoming orders — all stored locally on-device with zero backend setup required.

![Flutter](https://img.shields.io/badge/Flutter-Material%203-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-%5E3.13.0-0175C2?logo=dart&logoColor=white)
![Storage](https://img.shields.io/badge/Storage-Offline--First-64785D)
![Design](https://img.shields.io/badge/UI-Obsidian%20Studio-201C19)
![Version](https://img.shields.io/badge/Version-1.0.0%2B1-DFBB8D)

</div>

> **Status note:** EloRack is under active development (Obsidian Studio dark UI). Automated checks pass with one minor golden-image variance, and physical-device testing identified issues that are scheduled for **R03.1**. It is **not** yet considered bug-free or production-ready.

---

## Table of Contents

- [Overview](#overview)
  - [Purpose & Intended Users](#purpose--intended-users)
  - [Screenshots](#screenshots)
- [Core Features](#core-features)
  - [Interactive Vault Canvas](#interactive-vault-canvas)
  - [Inventory, Racks & Storage Locations](#inventory-racks--storage-locations)
  - [Offline Component Catalogue & Specifications](#offline-component-catalogue--specifications)
  - [Projects & Hardware Allocations](#projects--hardware-allocations)
  - [Single & Batch Checkout](#single--batch-checkout)
  - [Procurement & Order Tracking](#procurement--order-tracking)
  - [Barcode & QR Scanning](#barcode--qr-scanning)
  - [Backups, JSON & CSV Export](#backups-json--csv-export)
- [Obsidian Studio Design Philosophy](#obsidian-studio-design-philosophy)
- [Architecture](#architecture)
  - [Layered System Diagram](#layered-system-diagram)
  - [Offline Data & Procurement Flow](#offline-data--procurement-flow)
  - [Technology Stack](#technology-stack)
  - [Routing Map](#routing-map)
  - [Local Persistence Keys](#local-persistence-keys)
- [Repository Structure](#repository-structure)
- [Getting Started](#getting-started)
  - [Prerequisites](#prerequisites)
  - [Local Development](#local-development)
  - [Android Build Instructions](#android-build-instructions)
  - [Platform Notes & Permissions](#platform-notes--permissions)
- [Testing & Verification](#testing--verification)
- [Current Status & Known Limitations](#current-status--known-limitations)
- [Attribution & Licensing](#attribution--licensing)

---

## Overview

### Purpose & Intended Users

Managing benches filled with microcontrollers, sensors, actuators, relays, and networking modules across multiple prototypes quickly outgrows spreadsheets. **EloRack** turns your inventory into an interactive, offline-first hardware workbench where every physical unit, storage bin, project allocation, and incoming purchase order stays connected inside a single local app.

EloRack is built for:

- **Makers & hobbyists** organizing personal parts drawers and side projects.
- **Electronics engineers & lab technicians** tracking prototyping stock, physical audits, and low-stock reorders.
- **University teams & small hardware groups** who need fast, zero-account inventory tracking without deploying a server.

### Screenshots

All screenshots below are rendered directly from EloRack's widget screenshot suites under [`artifacts/obsidian-studio/`](artifacts/obsidian-studio/).

| Vault Workbench | Relationship-Aware Fit View | Inventory List | Component Details |
| :---: | :---: | :---: | :---: |
| ![Vault workbench with compact header and minimap](artifacts/obsidian-studio/r03/vault-compact-minimap-on.png) | ![Relationship-aware Vault fit view](artifacts/obsidian-studio/r03/vault-relationship-fit.png) | ![Dedicated Inventory List screen](artifacts/obsidian-studio/r03/inventory-list.png) | ![Component Details with incoming stock and Order More](artifacts/obsidian-studio/r03/details-incoming-order-more.png) |

| Projects Hub | Orders & Procurement | Barcode / QR Scanner | Settings |
| :---: | :---: | :---: | :---: |
| ![Projects Hub on a compact 360dp viewport](artifacts/obsidian-studio/r02/projects-360dp.png) | ![Orders and procurement list](artifacts/obsidian-studio/r02/orders.png) | ![Barcode and QR scanner screen](artifacts/obsidian-studio/scan.png) | ![Settings screen with Obsidian Studio header](artifacts/obsidian-studio/r03/settings.png) |

---

## Core Features

### Interactive Vault Canvas

- **World-coordinate spatial workbench** powered by `InteractiveViewer` and a custom `TransformationController`, supporting pan, pinch-zoom, semantic zoom thresholds, and negative world coordinates via automatic `worldOrigin` rebasing.
- **Live inventory binding**: Layout geometry (`ResolvedWorkbenchLayout`) is cached separately from live `HardwareComponent` and `HardwareProject` records, so stock edits, checkouts, returns, and order receipts update Vault cards immediately without stale snapshots.
- **Relationship-aware layout engine** (`lib/features/vault/canvas/workbench_layout_engine.dart`) dynamically resizes racks to fit their components, prevents rack/node overlaps, and evaluates candidate placements around related racks.
- **Obstacle-aware spline routing**: `WorkbenchConnectionPainter` draws curved Bézier connections directly from active `project.allocations` and automatically routes around unrelated rack rectangles.
- **Browse & Arrange modes** with a collapsible floating canvas toolbar (mode toggle, connection visibility, zoom controls, independent fit-to-view button), node pinning with *Keep Pinned* / *Reset All* auto-arrange options, and editable sticky-note annotations.
- **Interactive minimap**: Toggleable screen-space minimap (`SettingsProvider.showMinimap`) supporting tap/drag panning and fit-to-view.

### Inventory, Racks & Storage Locations

- Physical racks group components by actual storage location (`effectiveRackId` — explicit rack assignment or derived bin/shelf prefix).
- Dedicated lazy-rendered **Inventory List** (`/vault/inventory`) with multi-criteria filtering (category, rack, tags, stock status, allocated, incoming orders), 6 sort modes (name, category, available quantity, total quantity, recently updated, location), and a **Locate on Vault** action.
- **Vault search** matches names, SKUs, subtitles, categories, bins/shelves/racks, tags, and allocated project names.
- **Component lifecycle**: Intake/edit forms, external datasheet and pinout URL launch (`url_launcher`), quick restock, physical count audit adjustments (bounded by active checkouts), low-stock alerts sheet, and a chronological per-component **Stock Transaction Ledger** (`intake`, `checkout`, `checkin`, `restock`, `audit`).

### Offline Component Catalogue & Specifications

- Bundled read-only **component catalogue** (`assets/catalogue/component_catalogue.json`, **1,242 unique entries** across 8 categories) decoupled from studio illustrations so parts are searchable even without a custom raster render.
- **Inline fuzzy autocomplete** in the New Component form (exact, prefix, alias, MPN, tag, and Levenshtein matching) without stealing focus, plus a shared `CataloguePickerSheet` for orders and custom user catalogue registration (`elorack_custom_catalogue_v1`).
- **Typed technical specification dictionary** (`assets/catalogue/spec_dictionary.json`): **108 canonical specification keys**, **207 aliases**, **207 enumerated values**, and **67 supported units**, enabling category-recommended multi-select spec picking and typed value editors (text, integer, decimal, number + unit, range + unit, single-select, multi-select, boolean) while remaining compatible with arbitrary legacy `Map<String, String>` keys.
- Reproducible development-time Python ingestion scripts live under [`tools/component_catalogue/`](tools/component_catalogue/README.md).

### Projects & Hardware Allocations

- **Projects Hub** (`/projects`) with search, status filters (*Planning*, *In Progress*, *Completed*, *Archived*), priority badges (*Low*, *Medium*, *High*), target dates, distinct part counts, allocated unit totals, and progress bars tuned for compact 360dp viewports.
- **Project Profile** (`/project/:id`) with a height-adaptive allocation breakdown graph, team metadata, active part allocations, partial/full **Return Part** modal sheet, and safe project deletion that automatically returns all allocated stock to inventory.

### Single & Batch Checkout

- Unified checkout chooser offering **Single Component** (`/checkout`) and **Multiple Components** (`/checkout/batch`) flows.
- **Atomic batch checkout** (`ProjectProvider.checkoutBatchParts`) merges duplicate component IDs and validates every line item against live authoritative stock before mutating any record, tagging resulting ledger entries with a shared batch marker.
- Strict invariants prevent checking out more than `availableQuantity`, returning more than allocated, deleting components with active checkouts, or lowering total/audit stock below `inUseQuantity`.

### Procurement & Order Tracking

- Offline-first order management accessible via `/orders`, `/orders/new`, and `/orders/:id` from the Vault `Orders` pill, Quick Add, Low Stock Alerts, Component Details (**Order More**), and Settings.
- Strict stock separation: `totalQuantity` reflects physically received inventory, `inUseQuantity` reflects active allocations, `availableQuantity = totalQuantity - inUseQuantity`, and `incomingQuantity` tracks pending deliveries without inflating physical stock.
- Supports **partial and full receipts** via `ReceiveOrderSheet` with destination bin confirmation and idempotent `receiptId` tracking to prevent duplicate stock updates.
- Supports **offline / already-received purchases** (immediate stock receipt without creating a pending order) and safe cancellation.
- Pending orders automatically generate aggregated **Vault procurement sticky notes** linked to their target components; receipts and cancellations update or clear them automatically.

### Barcode & QR Scanning

- Camera scanning powered by `mobile_scanner` with torch toggle, optional haptic feedback, duplicate-frame suppression, and lifecycle management tied to active tab visibility and `WidgetsBindingObserver`.
- Scanning an unknown SKU offers to create a new component pre-filled with that SKU.
- Includes **Manual SKU Lookup**, persisted **Scan History**, and quick-test SKU chips for emulators or devices without cameras.

### Backups, JSON & CSV Export

- **Restorable JSON backup (`schemaVersion: 4`)** containing `components`, `projects`, `transactions`, `orders`, `racks`, `projectNodes`, `annotations`, `customCatalogue`, and `settings` — backwards-compatible with v1–v3 backups.
- **Strict import validation** (`ExportService.parseAndValidateJson`) rejects malformed JSON, duplicate IDs, negative quantities, dangling references, and over-allocations before replacing local state.
- **Structured CSV inventory export** with RFC-style quoting, configured currency code, and spreadsheet formula-injection neutralization (prefixing leading `=`, `+`, `-`, `@`, `\t`, `\r` with `'`).
- **Timestamped, filesystem-safe filenames**: `elorack_backup_YYYY-MM-DD_HH-mm-ss.{json,csv}`.
- **Zero-permission Android SAF integration** via native `MethodChannel('app.elorack/files')` (`ACTION_CREATE_DOCUMENT` for saving, `ACTION_OPEN_DOCUMENT` for picking JSON backups) in [`MainActivity.kt`](android/app/src/main/kotlin/com/example/elorack/MainActivity.kt), plus a desktop fallback writing collision-safe files to `~/Downloads`. Export dialogs also include preview toggle and clipboard copy.

---

## Obsidian Studio Design Philosophy

EloRack uses the **Obsidian Studio** visual language defined in `lib/core/theme/`:

- **Warm dark workbench palette**: Obsidian charcoal surfaces (`#151211` canvas, `#201C19` primary surface, `#26221F` secondary surface, `#3E3832` hairline borders) and soft cream typography (`#F2ECE1`) rather than pure black/white.
- **Semantic maker accents**: Botanical sage (`#A6C49D` / `#64785D`) for availability and primary actions, warm sand (`#DFBB8D`) for brand and active Vault/Projects navigation, amber (`#E9B46F`) for low stock and incoming deliveries, coral (`#ED9279`) for warnings, and sticky-note yellow (`#EECA79`) for canvas notes.
- **Locally bundled typography** (no runtime font downloads):
  - **Inter** (UI & body text)
  - **JetBrains Mono** (SKUs, stock counts, coordinates, currencies, technical specs)
  - **Caveat** (handwritten sticky-note & maker annotation personality)
- **Focused chrome**: Sub-screens use compact headers with generous content area, while Settings retains the full `EloRack | Obsidian Studio` studio header. Subtle vector doodles and dot-grid backgrounds evoke a physical electronics bench without visual clutter.

---

## Architecture

### Layered System Diagram

```mermaid
flowchart TD
    subgraph UI["Presentation Layer (lib/screens, lib/features, lib/widgets)"]
        Vault["Vault Workbench & Canvas"]
        InvList["Inventory List & Details"]
        Projects["Projects & Checkout"]
        Orders["Orders & Procurement"]
        Scan["Scan & Settings"]
    end

    Router["AppRouter (go_router Shell + Full-Screen Routes)"]

    subgraph State["State Layer (Provider / ChangeNotifier)"]
        InvP["InventoryProvider"]
        ProjP["ProjectProvider"]
        ProcP["ProcurementProvider"]
        WbP["WorkbenchProvider"]
        CatP["CatalogueProvider"]
        SetP["SettingsProvider"]
    end

    subgraph Services["Services & Registries (lib/services, lib/core/assets)"]
        Store["LocalStorageService (SharedPreferences JSON)"]
        Export["ExportService & FileExportHelper"]
        Specs["SpecDictionaryService"]
        Assets["HardwareAssetRegistry & Resolver"]
        Seed["SeedData"]
    end

    subgraph Platform["Bundled Assets & Native Channels"]
        JSON["assets/catalogue/*.json & assets/hardware/*.webp"]
        SAF["Android SAF MethodChannel (app.elorack/files)"]
    end

    Router --> UI
    UI --> State
    ProjP --> InvP
    ProcP --> InvP
    InvP --> Store
    ProjP --> Store
    ProcP --> Store
    WbP --> Store
    CatP --> Store
    SetP --> Store
    Store --> Seed
    UI --> Export
    Export --> SAF
    UI --> Specs
    UI --> Assets
    CatP --> JSON
    Specs --> JSON
    Assets --> JSON
```

### Offline Data & Procurement Flow

```mermaid
sequenceDiagram
    participant U as User
    participant O as ProcurementProvider
    participant I as InventoryProvider
    participant W as WorkbenchLayoutEngine
    participant S as LocalStorageService

    U->>O: Place pending purchase order
    O->>S: Persist order (elorack_orders_v1)
    Note over I: physical totalQuantity unchanged
    W-->>U: Derive yellow procurement sticky note on Vault

    U->>O: Confirm partial/full receipt (unique receiptId)
    O->>O: Verify receiptId not yet applied
    O->>I: Add received units to component + log restock
    I->>S: Persist components & transactions
    O->>S: Persist updated order & receiptId
    W-->>U: Update sticky count (or remove when complete)
```

### Technology Stack

| Layer / Package | Constraint | Role |
| --- | --- | --- |
| Dart / Flutter | `^3.13.0` / Material 3 | Cross-platform application framework |
| `provider` | `^6.1.5+1` | Reactive state management (`ChangeNotifier`) |
| `go_router` | `^18.1.4` | Declarative routing with `StatefulShellRoute.indexedStack` |
| `shared_preferences` | `^2.5.6` | On-device JSON key-value persistence |
| `mobile_scanner` | `^7.5.0` | Camera barcode and QR scanning |
| `url_launcher` | `^6.3.3` | External datasheet, pinout, and tracking URLs |
| `intl` | `^0.20.3` | Date, timestamp, and currency formatting |
| `uuid` | `^4.6.0` | Unique IDs for entities, batches, and receipts |
| `cupertino_icons` | `^1.0.8` | Supplementary icon assets |
| `flutter_lints` | `^6.0.0` (dev) | Recommended static analysis lint rules |
| Android `MethodChannel` | Native Kotlin | Zero-permission SAF save/open dialogs |

### Routing Map

| Route | Screen | Presentation |
| --- | --- | --- |
| `/` | `VaultExplorerScreen` (`VaultScreen`) | Bottom-dock shell |
| `/projects` | `ProjectsHubScreen` | Bottom-dock shell |
| `/scan` | `ScanScreen` | Bottom-dock shell |
| `/settings` | `SettingsScreen` | Bottom-dock shell |
| `/vault/inventory` | `InventoryListScreen` | Full-screen |
| `/search?q=` | `SearchResultsScreen` | Full-screen |
| `/component/new?sku=` | `IntakeComponentScreen` | Full-screen |
| `/component/:id` | `ComponentDetailsScreen` | Full-screen |
| `/component/:id/edit` | `IntakeComponentScreen` | Full-screen |
| `/project/new` | `CreateProjectScreen` | Full-screen |
| `/project/:id` | `ProjectProfileScreen` | Full-screen |
| `/project/:id/edit` | `CreateProjectScreen` | Full-screen |
| `/checkout?componentId=&projectId=` | `CheckoutComponentScreen` | Full-screen |
| `/checkout/batch?projectId=` | `BatchCheckoutScreen` | Full-screen |
| `/orders?componentId=` | `OrdersScreen` | Full-screen |
| `/orders/new?componentId=&offline=` | `CreateOrderScreen` | Full-screen |
| `/orders/:id` | `OrderDetailsScreen` | Full-screen |
| `/settings/credits` | `AssetCreditsScreen` | Full-screen |
| `/settings/assets` | `AssetLibraryScreen` | Full-screen |

### Local Persistence Keys

`LocalStorageService` stores JSON payloads locally under these `SharedPreferences` keys, with corrupt-JSON recovery backups (`*_corrupt_backup`) and measured storage reporting:

| Key | Contents |
| --- | --- |
| `elorack_components` | Hardware component inventory records |
| `elorack_projects` | Projects and active component allocations |
| `elorack_transactions` | Chronological stock movement ledger |
| `elorack_orders_v1` | Purchase orders, offline purchases, and `appliedReceiptIds` |
| `elorack_racks_v1` | Rack layout positions and pin states |
| `elorack_project_nodes_v1` | Project node canvas positions and pin states |
| `elorack_annotations_v1` | User-created sticky notes and workbench annotations |
| `elorack_custom_catalogue_v1` | User-added custom catalogue entries |
| `elorack_scan_history_v1` | Recent barcode/QR scan entries |
| `elorack_settings` | User profile, currency, credits toggle, minimap toggle, preferences |
| `elorack_seeded_v1` | Guard flag ensuring initial demo seed runs once |

**First-launch demo dataset** (`SeedData`): 8 components (72 total units, 11 in use, 61 available, 1 low-stock *W5500 Ethernet Module*), 4 racks (*Microcontrollers*, *Sensors*, *Actuators & Power*, *Networking*), and 4 projects (*Smart Garden IoT*, *Drone Prototype*, *Retro Handheld*, *Network Lab Gateway*).

---

## Repository Structure

```text
elorack/
├── lib/
│   ├── main.dart                                # Entry point, parallel asset/storage bootstrap, MultiProvider
│   ├── app/                                     # GoRouter & Material 3 Obsidian Studio theme
│   ├── core/
│   │   ├── assets/                              # HardwareAssetRegistry, resolver & procedural renderer
│   │   ├── constants/                           # Compatibility color & typography delegates
│   │   ├── theme/                               # ObsidianColors, ObsidianTokens, typography & theme
│   │   ├── utils/                               # Currency & formatting utilities
│   │   └── widgets/                             # Studio shell, nav dock, doodles, organic cards, indicators
│   ├── features/
│   │   └── vault/
│   │       ├── vault_screen.dart                # Spatial canvas, search, controls & gesture handling
│   │       ├── canvas/                          # Layout engine, geometry, minimap, toolbar & spline painter
│   │       └── widgets/                         # Vault nodes, filter sheet & annotation editor
│   ├── models/                                  # Component, project, transaction, order, spec, catalogue, layout
│   ├── providers/                               # Inventory, project, procurement, workbench, catalogue, settings
│   ├── screens/                                 # Feature screens (vault, projects, checkout, orders, scan, settings)
│   ├── services/                                # LocalStorageService, ExportService, FileExportHelper, specs, seed
│   └── widgets/                                 # Shared sheets & editors (catalogue, specs, checkout, profile, orders)
├── assets/
│   ├── catalogue/                               # component_catalogue.json, spec_dictionary.json, sources, asset map
│   ├── fonts/                                   # Bundled Inter, JetBrains Mono & Caveat TTFs
│   ├── hardware/                                # 8 transparent studio WebP renders (~260 KB)
│   └── licenses/                                # SIL OFL 1.1 license texts
├── tools/component_catalogue/                   # Reproducible Python scripts & quality reports (KiCad 8.0.8)
├── test/                                        # Unit, widget & screenshot regression suites
├── artifacts/obsidian-studio/                   # Rendered screenshots used for verification & documentation
├── android/ ios/ linux/ macos/ web/ windows/    # Flutter platform runners (Android SAF in MainActivity.kt)
├── OBSIDIAN_STUDIO_IMPLEMENTATION.md            # Obsidian Studio design & R01 report
├── OBSIDIAN_STUDIO_R02_IMPLEMENTATION.md        # R02 procurement, catalogue & layout report
├── OBSIDIAN_STUDIO_R03_IMPLEMENTATION.md        # R03 sync, specs, batch checkout & SAF export report
└── pubspec.yaml                                 # Package manifest (v1.0.0+1)
```

---

## Getting Started

### Prerequisites

- Flutter SDK supporting **Dart `^3.13.0`**
- Android SDK / JDK 17 (for Android builds; `android/app/build.gradle.kts` targets `JavaVersion.VERSION_17` and Kotlin `JVM_17`)
- A physical device (recommended for live camera scanning and SAF file dialogs) or emulator/desktop target
- Optional: Python 3 (only if rebuilding the offline catalogue or specification dictionary from source)

### Local Development

```bash
# Clone the repository
git clone git@github.com:Siddharth-Balakrishnan/elorack.git
cd elorack

# Fetch Dart & Flutter dependencies
flutter pub get

# Check static analysis
flutter analyze

# Launch on a connected device or emulator
flutter run
```

### Android Build Instructions

```bash
# Build a debug APK
flutter build apk --debug

# Build a release APK (currently signed with debug keys for local sideloading)
flutter build apk --release

# Install directly to a connected Android device
flutter install
```

> **Release signing note:** `android/app/build.gradle.kts` currently uses `signingConfigs.getByName("debug")` and the template `applicationId = "com.example.elorack"`. Configure a dedicated `applicationId` and release keystore before distributing outside local testing.

### Platform Notes & Permissions

- **Android** (`android/app/src/main/AndroidManifest.xml`): Declares `android.permission.CAMERA` and `<queries>` intents for `https`/`http` links (`url_launcher`). File save/import uses Android Storage Access Framework (`ACTION_CREATE_DOCUMENT` / `ACTION_OPEN_DOCUMENT`), requiring **no** broad storage permissions.
- **iOS** (`ios/Runner/Info.plist`): Declares `NSCameraUsageDescription` for barcode and QR scanning.
- **Desktop (Linux/macOS/Windows)**: Supported for browsing, inventory management, and exporting JSON/CSV backups to `~/Downloads`. Camera scanning falls back gracefully to manual SKU lookup when no camera is available.

---

## Testing & Verification

```bash
# Static analysis (flutter_lints)
flutter analyze

# Run unit & widget regression suites (32 tests)
flutter test test/widget_test.dart test/r02_test.dart test/r03_test.dart

# Run R03 screenshot verification suite (15 tests)
flutter test test/r03_screenshots_test.dart

# Optional: rebuild offline catalogue & spec dictionary reports
python3 tools/component_catalogue/build_catalogue.py
python3 tools/component_catalogue/build_spec_dictionary.py
```

Latest verification checkpoint (commit `c15eb96`):

| Check | Result | Notes |
| --- | --- | --- |
| `flutter analyze` | Passed | No issues found |
| Unit & widget regression tests | **32 / 32 passed** | Covers `widget_test.dart` (13), `r02_test.dart` (11), `r03_test.dart` (8) |
| R03 screenshot tests | **14 / 15 passed** | `inline-autocomplete.png` showed a 0.06% (166 px) diff on auto-generated random SKU digits |
| Physical-device checklist | **129 / 137 passed** | Remaining items deferred to R03.1 |

---

## Current Status & Known Limitations

EloRack is actively iterating toward stability. Physical-device testing identified several defects scheduled for **R03.1**, including:

- Rack creation edge cases and incorrect automatic rack assignments.
- Canvas reset, filtering, and arrangement inconsistencies.
- Missing project visibility toggle and order deletion workflow.
- Duplicate component registration paths and generic hardware illustration fallbacks.
- Custom specification editor lifecycle assertion.
- Stale quantity controls in Component Details and minor allocation discrepancies.
- Detached dropdown menus and inconsistent selection styling.
- Missing gallery image scanning and visible debug SKU controls.
- Generic notification/license screens and minor narrow-screen layout polish (e.g., profile name ellipsizing beside `Edit Profile` on 360dp widths).
- Incomplete node pinning metadata in backups.

Architectural limitations to be aware of:

- **No backend or cloud sync**: All data lives strictly on-device in `SharedPreferences`.
- **Sequential key writes**: Inventory, project, transaction, and order keys are written sequentially rather than inside an ACID SQLite transaction. Batch checkout validates all lines before mutating records, and order receipts use idempotent `receiptId` guards.
- **File export targets**: Native file save/pick dialogs are wired for Android SAF and desktop `~/Downloads`; iOS and web file saving are not yet implemented.
- **Illustration coverage**: 8 bundled studio WebP renders cover the core demo parts; `PN532 NFC Reader` uses a procedural PCB footprint, and other catalogue parts fall back to category vector icons.

---

## Attribution & Licensing

- **Hardware illustrations** (`assets/hardware/*.webp`, ~260 KB total): Original EloRack studio artwork bundled locally. View attribution details in-app via **Settings → Asset Credits & Licenses** (`/settings/credits`).
- **Offline component catalogue** (`assets/catalogue/component_catalogue.json`): Metadata derived from pinned **KiCad Official Symbol Libraries (`8.0.8`)** under [`CC-BY-SA-4.0 WITH KiCad-libraries-exception`](https://www.kicad.org/libraries/license/), combined with EloRack curated maker entries. Only metadata is bundled — raw `.kicad_sym` caches are excluded from app assets and git.
- **Specification dictionary** (`assets/catalogue/spec_dictionary.json`): Curated IEC/IEEE-style electronics parameter taxonomy and observed KiCad 8.0.8 metadata keys.
- **Typography** (`assets/fonts/`):
  - **Inter** — SIL Open Font License 1.1 ([`assets/licenses/OFL-Inter.txt`](assets/licenses/OFL-Inter.txt))
  - **JetBrains Mono** — SIL Open Font License 1.1 ([`assets/licenses/OFL-JetBrainsMono.txt`](assets/licenses/OFL-JetBrainsMono.txt))
  - **Caveat** — SIL Open Font License 1.1 ([`assets/licenses/OFL-Caveat.txt`](assets/licenses/OFL-Caveat.txt))
- **Icons & third-party packages**: Material Icons / `cupertino_icons` and Flutter pub dependencies listed in [`pubspec.yaml`](pubspec.yaml) remain under their respective upstream licenses.
