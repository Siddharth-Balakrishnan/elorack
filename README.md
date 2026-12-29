# EloRack

**Offline-first electronic hardware inventory and project allocation manager built with Flutter.**

EloRack helps hardware engineers, makers, labs, and prototyping teams track physical electronic components, bin locations, technical specifications, and stock checkouts/returns across active builds — all stored locally on-device with zero backend setup required.

---

## Table of Contents

- [Product Overview](#product-overview)
  - [Why EloRack](#why-elorack)
  - [Key Features](#key-features)
  - [User Workflows](#user-workflows)
  - [Seeded Demo Data](#seeded-demo-data)
  - [Design Language](#design-language)
- [Technical Overview](#technical-overview)
  - [Tech Stack & Dependencies](#tech-stack--dependencies)
  - [Architecture](#architecture)
  - [Project Structure](#project-structure)
  - [Routing Map](#routing-map)
  - [Data Models](#data-models)
  - [State Management & Business Rules](#state-management--business-rules)
  - [Local Persistence & Data Export](#local-persistence--data-export)
  - [Platform & Permissions](#platform--permissions)
- [Getting Started](#getting-started)
  - [Prerequisites](#prerequisites)
  - [Installation & Run](#installation--run)
  - [Quality Checks & Testing](#quality-checks--testing)
- [Current Scope & Notes](#current-scope--notes)

---

## Product Overview

### Why EloRack

When managing benches full of microcontrollers, sensors, actuators, and power modules across multiple prototypes, spreadsheets quickly fall out of sync with physical bins. EloRack provides a fast, visual, offline-first inventory vault that ties every checked-out unit directly to the project using it and maintains an audit trail of every stock movement.

### Key Features

- **Hardware Vault Explorer**
  - Browse, search, and filter components by name, SKU, subtitle, physical location (bin/shelf), or tags.
  - Filter by 8 hardware categories: *Microcontrollers*, *Sensors*, *Actuators*, *Communication*, *Power*, *Displays*, *Passives*, and *Misc*.
  - Toggle *In Stock Only* and inspect low-stock / out-of-stock alerts in a modal bottom sheet.
  - View asset metrics (total stock units and units currently allocated to projects).
- **Component Intake, Details & Lifecycle**
  - Create and edit components with SKU, category, total quantity, low-stock threshold, bin location, tags, optional procurement metadata (vendor and unit price), custom key-value technical specifications, and external datasheet/pinout URLs.
  - Open external datasheet and pinout links directly from component details via `url_launcher`.
  - Perform **Quick Restock** and **Physical Audit Adjustment** actions with optional notes.
  - Inspect per-component chronological **Stock Transaction History** (intake, checkout, check-in/return, restock, and audit).
- **Projects Hub & BOM Allocations**
  - Manage hardware prototypes and builds with status (*Planning*, *In Progress*, *Completed*, *Archived*), priority (*Low*, *Medium*, *High*), completion percentage, health score, target date, team members, and category icon presets (*IoT*, *Drone*, *Gaming*, *Robotics*, *Automation*, *Wearable*, *Audio*).
  - Check out available inventory directly to a project with stock validation.
  - Return parts (partial or full quantity) back into the vault via the `ReturnPartSheet` modal.
  - Deleting a project automatically returns all of its allocated components back to inventory.
- **Barcode & QR Scanner**
  - Scan component barcodes or QR codes with the device camera using `mobile_scanner`, including a torch toggle and optional haptic feedback on detection.
  - If a scanned SKU does not exist, EloRack prompts to create a new component pre-filled with that SKU.
  - Includes a **Manual SKU Lookup** field and **Quick-Test Seed SKU** chips for emulator and desktop environments without a camera.
- **Settings, Export & Reset**
  - Edit local user profile (name, email, and auto-generated initials avatar — no photo uploads).
  - Toggle *Low Stock Alerts*, *Auto-sync Database* (local writes), and *Barcode Scanner Vibration*.
  - Preview and copy full inventory exports in **CSV** or **JSON** format directly to the clipboard.
  - One-tap **Reset Demo Data** to restore the initial seeded workspace.

### User Workflows

1. **Discover & Filter**: Open the **Vault** tab, search by SKU/location/tag, or filter by category and stock status.
2. **Intake New Hardware**: Tap the center **`+`** button in the bottom navigation bar to catalog a new component and record an initial `intake` transaction.
3. **Scan to Lookup**: Switch to the **Scan** tab to scan a bin/part barcode or type a SKU; jump straight to component details or create a missing SKU.
4. **Allocate to a Build**: From a component or project page, open **Checkout** to assign units to a project. Available stock updates immediately and a `checkout` transaction is logged.
5. **Return / Restock / Audit**: Return parts from a **Project Profile**, restock incoming deliveries, or log physical count audits from **Component Details**.
6. **Export Inventory**: Open **Settings → Data Management** to generate a CSV or JSON snapshot and copy it to the clipboard.

### Seeded Demo Data

On first launch, `LocalStorageService` seeds the workspace once (guarded by the `elorack_seeded_v1` preference flag) with:

- **8 Components** (72 total units, 15 in use, 57 available):
  - `MCU-ESP32-32D` — ESP32-WROOM-32D (12 total / 3 in use)
  - `MCU-NANO-R3` — Arduino Nano R3 (8 total / 2 in use)
  - `SEN-DHT22-AM` — DHT22 / AM2302 (15 total / 4 in use)
  - `SEN-HC-SR04` — HC-SR04 Ultrasonic (10 total / 1 in use)
  - `ACT-SG90-9G` — SG90 Micro Servo (14 total / 2 in use)
  - `PWR-RLY-4CH` — 4-Channel Relay Board (6 total / 2 in use)
  - `COM-W5500-SPI` — W5500 Ethernet Module (4 total / 1 in use)
  - `COM-PN532-V3` — PN532 NFC Reader (3 total / 0 in use)
- **3 Projects**: *Smart Garden IoT* (In Progress), *Drone Prototype* (Planning), and *Retro Handheld* (Completed).
- **9 Stock Transactions**: Historical checkouts, a restock, and an audit adjustment.

### Design Language

EloRack uses a **light frosted glassmorphism** theme defined in `lib/core/constants/app_colors.dart` and `lib/app/theme.dart`:

- **Canvas**: `#F3F7FC` with soft radial ambient gradient orbs (`GlassBackground`).
- **Surfaces**: Translucent white glass cards (`BackdropFilter` blur) with subtle borders (`GlassCard`, `GlassBottomNav`).
- **Primary Accent**: Electric Cobalt (`#1472E6`) paired with semantic status colors (Emerald `#10B981`, Amber `#F59E0B`, Crimson `#EF4444`).
- **Typography**: `Poppins` via `google_fonts`.

---

## Technical Overview

### Tech Stack & Dependencies

| Package | Version Constraint | Purpose |
| --- | --- | --- |
| Dart SDK | `^3.13.0` | Language & runtime |
| `flutter` | SDK | Cross-platform UI toolkit (Material 3) |
| `provider` | `^6.1.5+1` | State management (`ChangeNotifierProvider`) |
| `go_router` | `^18.1.4` | Declarative routing with `StatefulShellRoute.indexedStack` |
| `google_fonts` | `^6.2.1` | `Poppins` typography |
| `shared_preferences` | `^2.5.6` | On-device JSON key-value persistence |
| `mobile_scanner` | `^7.5.0` | Camera barcode & QR scanning |
| `url_launcher` | `^6.3.3` | Opening external datasheet and pinout URLs |
| `intl` | `^0.20.3` | Currency and date formatting |
| `uuid` | `^4.6.0` | Unique ID generation for components, projects, and transactions |
| `cupertino_icons` | `^1.0.8` | iOS-style icon set |
| `flutter_lints` | `^6.0.0` | Recommended static analysis lint rules (dev) |

### Architecture

EloRack follows a clean, layered Flutter architecture with `Provider` state management and a single local storage service:

```mermaid
flowchart TD
    UI["Screens & Glass Widgets (lib/screens, lib/widgets)"]
    Router["AppRouter (go_router Shell + Full-Screen Routes)"]
    Inv["InventoryProvider"]
    Proj["ProjectProvider"]
    Set["SettingsProvider"]
    Exp["ExportService (CSV / JSON)"]
    Store["LocalStorageService (SharedPreferences JSON)"]
    Seed["SeedData (Initial Demo Fixtures)"]

    Router --> UI
    UI --> Inv
    UI --> Proj
    UI --> Set
    UI --> Exp
    Proj --> Inv
    Inv --> Store
    Proj --> Store
    Set --> Store
    Store --> Seed
```

- **`lib/app/`**: App-wide router and Material 3 theme configuration.
- **`lib/core/`**: Design tokens (`AppColors`) and formatting helpers (`CurrencyFormatter`).
- **`lib/models/`**: Immutable domain models with `copyWith`, `toJson`, and `fromJson`.
- **`lib/providers/`**: `ChangeNotifier` stores coordinating UI state, filters, validation rules, and persistence.
- **`lib/services/`**: Local storage wrapper, initial seed fixtures, and CSV/JSON exporter.
- **`lib/screens/`**: Feature-grouped screens (`vault`, `projects`, `checkout`, `scan`, `settings`).
- **`lib/widgets/`**: Reusable frosted-glass UI components and modal sheets.

### Project Structure

```text
elorack/
├── lib/
│   ├── main.dart                                # App entry point, MultiProvider & EloRackApp
│   ├── app/
│   │   ├── router.dart                          # GoRouter configuration & bottom-nav shell
│   │   └── theme.dart                           # Light Material 3 + Poppins theme
│   ├── core/
│   │   ├── constants/app_colors.dart            # Palette, glass tokens, category colors
│   │   └── utils/currency_formatter.dart        # Currency & compact integer formatting
│   ├── models/
│   │   ├── hardware_component.dart              # HardwareComponent & ComponentCategory
│   │   ├── hardware_project.dart                # HardwareProject, ProjectAllocation, status/priority
│   │   └── stock_transaction.dart               # StockTransaction & TransactionType
│   ├── providers/
│   │   ├── inventory_provider.dart              # Catalog CRUD, filtering, checkout/return/audit/restock
│   │   ├── project_provider.dart                # Project CRUD, progress, part allocation workflows
│   │   └── settings_provider.dart               # Preferences, profile, demo data reset
│   ├── services/
│   │   ├── local_storage_service.dart           # SharedPreferences JSON persistence & seeding
│   │   ├── export_service.dart                  # CSV (RFC-style escaping) & JSON export
│   │   └── seed_data.dart                       # Pre-seeded components, projects, transactions
│   ├── screens/
│   │   ├── vault/
│   │   │   ├── vault_explorer_screen.dart       # Main Vault tab, alerts, quick actions
│   │   │   ├── component_details_screen.dart    # Specs, links, restock/audit, ledger history
│   │   │   ├── intake_component_screen.dart     # Create & edit hardware component form
│   │   │   └── search_results_screen.dart       # Dedicated search & filter view
│   │   ├── projects/
│   │   │   ├── projects_hub_screen.dart         # Projects tab with search & status filters
│   │   │   ├── project_profile_screen.dart      # Project metrics, allocations, return sheet
│   │   │   └── create_project_screen.dart       # Create & edit project form
│   │   ├── checkout/
│   │   │   └── checkout_component_screen.dart   # Component-to-project allocation flow
│   │   ├── scan/
│   │   │   └── scan_screen.dart                 # Camera scanner, manual SKU lookup, seed chips
│   │   └── settings/
│   │       └── settings_screen.dart             # Profile, toggles, CSV/JSON export, reset, about
│   └── widgets/
│       ├── glass_background.dart                # Ambient gradient orb backdrop
│       ├── glass_bottom_nav.dart                # Floating glass nav bar with center '+' FAB
│       ├── glass_card.dart                      # Blurred GlassCard (.tile, .pill variants)
│       ├── return_part_sheet.dart               # Bottom sheet for returning allocated units
│       └── status_badge.dart                    # Stock & status badge pills
├── test/
│   └── widget_test.dart                         # Unit tests for inventory/project business rules & export
├── android/                                     # Android runner (CAMERA permission configured)
├── ios/                                         # iOS runner (NSCameraUsageDescription configured)
├── linux/ macos/ windows/ web/                  # Additional Flutter platform runners
├── analysis_options.yaml                        # flutter_lints configuration
└── pubspec.yaml                                 # Dependencies & metadata (v1.0.0+1)
```

### Routing Map

| Path | Screen | Layout | Query / Path Params |
| --- | --- | --- | --- |
| `/` | `VaultExplorerScreen` | Shell (Bottom Nav) | — |
| `/projects` | `ProjectsHubScreen` | Shell (Bottom Nav) | — |
| `/scan` | `ScanScreen` | Shell (Bottom Nav) | — |
| `/settings` | `SettingsScreen` | Shell (Bottom Nav) | — |
| `/search` | `SearchResultsScreen` | Full-screen | `?q=<query>` |
| `/component/new` | `IntakeComponentScreen` | Full-screen | `?sku=<prefilled>` |
| `/component/:id` | `ComponentDetailsScreen` | Full-screen | `:id` |
| `/component/:id/edit` | `IntakeComponentScreen` | Full-screen | `:id` |
| `/project/new` | `CreateProjectScreen` | Full-screen | — |
| `/project/:id` | `ProjectProfileScreen` | Full-screen | `:id` |
| `/project/:id/edit` | `CreateProjectScreen` | Full-screen | `:id` |
| `/checkout` | `CheckoutComponentScreen` | Full-screen | `?componentId=&projectId=` |

The floating center `+` button in `GlassBottomNav` pushes `/component/new`.

### Data Models

- **`HardwareComponent`**: `id`, `name`, `sku`, `subtitle`, `category` (`ComponentCategory`), `totalQuantity`, `inUseQuantity`, `lowStockThreshold`, `physicalLocation`, `isProcurementTracked`, `vendor?`, `unitPrice?`, `specs` (`Map<String, String>`), `datasheetUrl?`, `pinoutUrl?`, `tags` (`List<String>`), `createdAt`, `updatedAt`.
  - Computed getters: `availableQuantity` (`totalQuantity - inUseQuantity`), `isOutOfStock`, `isLowStock`, `stockStatusLabel`, `stockStatusColor`.
- **`HardwareProject`**: `id`, `name`, `description`, `categoryIconKey`, `status` (`ProjectStatus`), `priority` (`ProjectPriority`), `completionPercent`, `healthScore`, `targetDate?`, `teamMembers`, `allocations` (`List<ProjectAllocation>`), `createdAt`, `updatedAt`.
  - Computed getter: `totalAllocatedQuantity`.
- **`ProjectAllocation`**: `componentId`, `quantity`.
- **`StockTransaction`**: `id`, `componentId`, `projectId?`, `projectName?`, `type` (`checkout`, `checkin`, `restock`, `audit`, `intake`), `quantityDelta`, `note?`, `timestamp`.

### State Management & Business Rules

Key invariants enforced in `InventoryProvider` and `ProjectProvider`:

- **No over-allocation**: Checking out more units than `availableQuantity` throws an exception.
- **Return bounds**: Returning more units than allocated to a project throws an exception; returning all units removes the allocation entry.
- **Safe deletion**: A component cannot be deleted while `inUseQuantity > 0`.
- **Automatic restock on project deletion**: Deleting a project calls `applyReturn` for every active allocation before removing the project.
- **Edit & audit lower bounds**: Updating `totalQuantity` or logging an audit count below `inUseQuantity` is rejected.
- **Audit trail**: Every intake, checkout, return, restock, and audit prepends a `StockTransaction` record and persists both collections to `SharedPreferences`.

### Local Persistence & Data Export

All data is serialized as JSON strings inside `SharedPreferences` via `LocalStorageService`:

| Storage Key | Contents |
| --- | --- |
| `elorack_components` | JSON array of `HardwareComponent` records |
| `elorack_projects` | JSON array of `HardwareProject` records |
| `elorack_transactions` | JSON array of `StockTransaction` records |
| `elorack_settings` | JSON object of user preferences and profile fields |
| `elorack_seeded_v1` | Boolean guard preventing re-seeding after first launch |

**Export Service (`ExportService`)**:
- `exportAsCsv(components)`: Escapes commas, quotes, and newlines; outputs columns `ID, Name, SKU, Category, Total Quantity, In Use, Available, Low Stock Threshold, Location, Procurement Tracked, Vendor, Unit Price (INR), Datasheet URL, Pinout URL, Tags, Specs`.
- `exportAsJson(components)`: Outputs pretty-printed JSON with `app: "EloRack"`, `exportedAt`, `totalComponents`, and serialized `components`.

### Platform & Permissions

Flutter platform folders exist for `android`, `ios`, `linux`, `macos`, `web`, and `windows`. Camera scanner permissions are explicitly configured for mobile:

- **Android** (`android/app/src/main/AndroidManifest.xml`): `android.permission.CAMERA`
- **iOS** (`ios/Runner/Info.plist`): `NSCameraUsageDescription`

On platforms or emulators where `mobile_scanner` cannot access a camera, `ScanScreen` falls back cleanly to a placeholder viewfinder while keeping manual SKU lookup and quick-test seed chips active.

---

## Getting Started

### Prerequisites

- Flutter SDK (with Dart `^3.13.0`)
- A connected Android/iOS device, emulator, or supported desktop/web target
- Optional for live scanning: a physical device with a camera

### Installation & Run

```bash
# Clone the repository
git clone git@github.com:Siddharth-Balakrishnan/elorack.git
cd elorack

# Install dependencies
flutter pub get

# Run the app on your connected device or emulator
flutter run
```

### Quality Checks & Testing

```bash
# Static analysis (flutter_lints)
flutter analyze

# Run unit tests covering inventory/project business rules & export
flutter test
```

Latest verified test suite in `test/widget_test.dart`:
- Initial seeded data loading
- Computed stock quantity getters
- Checkout stock decrement & project allocation increment
- Over-checkout guard exception
- Part return restoring available inventory
- Active-checkout component deletion guard
- CSV and JSON export generation

---

## Current Scope & Notes

- **Offline-first local storage**: All records live in `SharedPreferences` on the device; there is no remote backend, authentication, or cross-device cloud sync in this version. The *Auto-sync Database* toggle in Settings reflects immediate persistence to local storage.
- **Clipboard-based exports**: CSV and JSON exports open in a preview dialog with a *Copy to Clipboard* action rather than writing files to disk.
- **Default currency**: Displays INR (`₹`) by default (stored in `SettingsProvider.currencySymbol`).
- **Profile avatar**: Uses auto-generated initials rather than image uploads.
