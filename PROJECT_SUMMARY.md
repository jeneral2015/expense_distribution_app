# Expense Distribution App - Comprehensive Project Reference

## 1. Project Overview

**Expense Distribution App** (برنامج توزيع المصاريف) is a Flutter/Dart application for managing expenses, meal/drink distributions, miscellaneous expenses, and monthly closing operations for military/organizational mess halls. Features local SQLite database with optional Firebase sync, responsive Material 3 UI, and role-based access control.

**Version**: 6.1.0+10  
**Platforms**: Android, iOS, Web, Windows, macOS, Linux  
**Language**: Arabic (RTL)

---

## 2. Tech Stack

| Layer | Technology |
|-------|------------|
| **Framework** | Flutter 3.x (Dart SDK >=3.0.0 <4.0.0) |
| **State Management** | ChangeNotifier + ListenableBuilder (no external state lib) |
| **Routing** | go_router 16.2.1 (declarative, shell routes, redirects) |
| **Local DB** | sqflite 2.3.3+1 (with sqflite_common_ffi for desktop, sqflite_common_ffi_web for web) |
| **Cloud Sync** | Firebase Core 3.15.2, Auth 5.7.0, Cloud Firestore 5.6.12 |
| **UI/Theme** | Material 3, Custom Cairo font, AppSemanticColors ThemeExtension |
| **Charts/Export** | syncfusion_flutter_xlsio 29.2.11 (Excel export) |
| **File Ops** | file_picker 10.2.0, path_provider 2.1.4, share_plus 12.0.2 |
| **Window Mgmt** | window_manager 0.3.9 (desktop) |
| **Archiving** | archive 3.6.1 |
| **Logging** | logging 1.2.0 |
| **Date/Format** | intl 0.20.2 |
| **Utils** | path 1.9.0 |

---

## 3. Complete Project Structure

```
Expenses/
├── android/                    # Android native project
├── assets/
│   ├── 1.ttf                   # Cairo font
│   └── app_icon.png
├── build/                      # Build outputs (web, apk)
├── coverage/                   # Test coverage
├── ios/                        # iOS native project (not shown but exists)
├── lib/
│   ├── core/
│   │   ├── constants/
│   │   │   └── app_ranks.dart          # Military ranks & SQL ordering
│   │   ├── navigation/
│   │   │   └── smooth_page_transitions.dart  # Custom page transitions
│   │   ├── utils/
│   │   │   ├── date_validation_utils.dart   # Date parsing, future date warnings
│   │   │   ├── formatters.dart              # Number formatting extensions
│   │   │   └── snackbar_utils.dart          # Centralized snackbar
│   │   └── widgets/
│   │       ├── adaptive_shell.dart      # Responsive nav (mobile/tablet/desktop)
│   │       ├── ambient_background.dart  # Rich animated background
│   │       ├── app_modern_table.dart    # Unified responsive table widget
│   │       ├── column_visibility_button.dart # Column toggle UI
│   │       ├── fintech_components.dart  # HeroBalanceCard, QuickActionTile, etc.
│   │       ├── future_date_field.dart   # Date field with future warning
│   │       ├── glass_surface.dart       # Glassmorphism container
│   │       ├── gold_field.dart          # Gold-bordered input decoration
│   │       ├── meal_details_dialog.dart # Meal item breakdown dialog
│   │       ├── quick_actions_customizer.dart # Quick actions picker dialog
│   │       ├── tactile_press_wrapper.dart # Press scale animation
│   │       └── totals_summary_grid.dart
│   ├── firebase_options.dart          # Firebase config per platform
│   ├── main.dart                      # App entry, DI, GoRouter, Auth bootstrap
│   ├── pages/
│   │   ├── auth/
│   │   │   ├── login_page.dart
│   │   │   └── register_page.dart
│   │   ├── end_month_page/
│   │   │   ├── clear_data.dart          # Selective data clearing
│   │   │   ├── distribute_miscellaneous.dart # Misc distribution + archive
│   │   │   ├── end_month_page.dart      # End month hub
│   │   │   ├── finalize_month.dart      # Full month close workflow
│   │   │   ├── finalize_month_data.dart # Data archiving logic
│   │   │   ├── finalize_month_report.dart
│   │   │   ├── finalize_month_ui.dart
│   │   │   └── miscellaneous_distribution.dart # Core distribution algorithm
│   │   ├── invoices/
│   │   │   ├── invoice_details_page.dart
│   │   │   └── show_invoices.dart       # Invoice list with merge feature
│   │   ├── member_payments/
│   │   │   ├── data/payment_database_service.dart
│   │   │   ├── models/
│   │   │   │   ├── member_payment_record.dart
│   │   │   │   └── mess_financial_balance.dart
│   │   │   ├── pages/
│   │   │   │   └── payments_management_page.dart
│   │   │   │   └── widgets/payment_action_dialogs.dart
│   │   ├── reports_page/
│   │   │   ├── archived_reports/
│   │   │   │   ├── archived_data.dart
│   │   │   │   └── archived_reports.dart
│   │   │   ├── current_reports/
│   │   │   │   └── current_reports.dart
│   │   │   ├── unified_consumption_report.dart
│   │   │   ├── unified_drinks_report.dart
│   │   │   ├── unified_expenses_report.dart
│   │   │   ├── unified_meals_report.dart
│   │   │   ├── unified_member_consumption_report.dart
│   │   │   ├── unified_remaining_report.dart
│   │   │   └── reports_page.dart
│   │   ├── database_page.dart           # DB export/import/cloud sync
│   │   ├── distribute_expenses.dart     # Distribution hub (meal/drink/misc)
│   │   ├── drink_page.dart              # Drink distribution form
│   │   ├── input_page.dart              # Input hub (subscribers/purchases)
│   │   ├── input_purchases.dart         # Purchase/invoice entry
│   │   ├── input_subscribers.dart       # Subscriber management
│   │   ├── main_page.dart               # Dashboard with stats & quick actions
│   │   ├── manage_records.dart          # Record management hub
│   │   ├── meal_page.dart               # Multi-step meal distribution wizard
│   │   ├── settings_page.dart           # Theme, quick actions, sub-accounts
│   │   ├── show_expenses.dart           # Stock/misc inventory table
│   │   ├── show_subscribers.dart        # Subscriber list with deletion
│   │   ├── transfer_to_misc_page.dart   # Move stock to misc
│   │   └── view_page.dart               # View/search hub
│   ├── services/
│   │   ├── auth_service.dart            # Firebase Auth + sub-account permissions
│   │   ├── dashboard_stats_service.dart
│   │   ├── quick_actions_service.dart   # Customizable dashboard shortcuts
│   │   ├── subscriber_deletion_service.dart # Safe deletion with constraints
│   │   └── sync_service.dart            # Firestore ↔ SQLite sync
│   ├── theme/
│   │   ├── app_colors.dart              # Warm hospitality palette + semantic colors
│   │   ├── app_theme.dart               # Light/Dark ThemeData with M3
│   │   └── theme_controller.dart        # Persisted theme mode (SQLite)
│   └── utils/
│       ├── background_scaffold.dart     # Scaffold with ambient bg + app bar
│       ├── button_utils.dart            # createButton helper
│       ├── database.dart                # DatabaseManager (singleton, v5 schema)
│       ├── excel_export.dart            # Syncfusion Excel export
│       ├── file_downloader.dart         # Cross-platform file save/share
│       ├── helpers.dart                 # Reverse operations for undo
│       ├── logger.dart                  # AppLogger wrapper
│       ├── platform_database.dart       # Platform-specific DB factory init
│       ├── platform_database_io.dart
│       ├── platform_database_web.dart
│       ├── platform_utils.dart
│       ├── platform_utils_io.dart
│       ├── platform_utils_stub.dart
│       ├── platform_utils_web.dart
│       └── undo_manager.dart            # In-memory undo stack (5min TTL)
├── test/                                 # Widget/integration tests
├── web/                                  # Web entry (index.html, manifest, SW)
├── windows/                              # Windows runner (CMake)
├── .cbmignore
├── .firebaserc / .firebaserc.example
├── .flutter-plugins-dependencies
├── .gitignore
├── .metadata
├── analysis_options.yaml                # Lint rules (relaxed)
├── deploy.bat                           # Build & deploy script
├── firebase.json                        # Firestore rules + hosting config
├── firestore.rules / firestore.rules.example
├── pubspec.lock
├── pubspec.yaml
├── README.md
├── rename_apk.bat
└── expense_distribution_app.iml
```

---

## 4. Key Components

### 4.1 Entry Point & Bootstrap (`main.dart`)
- Initializes platform database factory (sqflite_ffi for desktop, ffi_web for web)
- Conditionally initializes Firebase (only if `DefaultFirebaseOptions.isConfigured`)
- Sets up logging, AuthService, DatabaseManager, SyncService
- Bootstraps user-specific database per auth UID
- Builds GoRouter with:
  - Auth redirects (login/register when Firebase configured)
  - ShellRoute with AdaptiveShell for authenticated routes
  - Smooth page transitions (fade + subtle slide)
- ThemeController and QuickActionsService loaded at startup

### 4.2 Routing & Navigation (`go_router`)
- **Public routes**: `/login`, `/register` (when Firebase configured)
- **Authenticated shell**: All other routes wrapped in `AdaptiveShell`
- **Routes** (35+): `/main`, `/input`, `/view`, `/distribute_expenses`, `/payments`, `/reports`, `/end_month`, `/database`, `/settings`, `/manage_records`, `/input_subscribers`, `/input_purchases`, `/show_subscribers`, `/show_invoices`, `/show_expenses` (with extra), `/drink`, `/meal`, `/add_misc`
- **Responsive navigation**: AdaptiveShell switches between:
  - Mobile (<600): Bottom NavigationBar (3 primary tabs + "المزيد" sheet)
  - Tablet (600-1023): NavigationRail (6 items)
  - Desktop (≥1024): Persistent RTL Sidebar with grouped sections

### 4.3 State Management
- **ChangeNotifier** pattern throughout (no Riverpod/Bloc/Provider)
- **Services** as singletons/listenables: AuthService, SyncService, QuickActionsService, ThemeController
- **ListenableBuilder** / **Listenable.merge** for reactive UI
- **Local widget state** for complex forms (MealPage, DrinkPage, etc.)

### 4.4 Database Layer (`DatabaseManager` - Singleton)
- **Schema version 5** with comprehensive migrations (v1→v5)
- **30+ tables**: expenses, members, meals, meal_items, meal_records, drink_records, miscellaneous_expenses, miscellaneous_contributions, archive_keys, monthly_closures, closure_summary, member_payments, app_settings, purchase_invoices, purchase_invoice_items, plus _archive variants
- **Sync metadata table** with triggers on all tables for revision tracking
- **Foreign keys** with CASCADE deletes where appropriate
- **Indexes** for performance on member_id, archive_key_id, etc.
- **Per-user database files**: `expenses_{uid}.db` (or `expenses.db` when unauthenticated)
- **Core operations**: transaction(), fetchAll/One(), export/import bytes, schema migrations

### 4.5 Authentication & Authorization (`AuthService`)
- **Firebase Email/Password** auth with persistence control (LOCAL/SESSION)
- **Sub-account system**: Master account creates sub-accounts with:
  - Roles: "مساعد" (Assistant) or "مراقب" (Observer)
  - Permissions: page-level (page_input, page_view, page_distribute, page_payments, page_reports, page_end_month, page_database) + canAdd/canEdit/canDelete
  - Stored in Firestore: `users/{masterUid}/sub_accounts/{subUid}` + pointer `sub_account_parents/{subUid}`
- **Access control**: `canAccessPage(pageKey)` checked in AdaptiveShell, QuickActionsService, and page-level buttons
- **Real-time auth state listener** with permission fetching

### 4.6 Cloud Sync (`SyncService`)
- **Tables synced**: 32 tables (all operational + archive tables)
- **Operations**: 
  - `uploadLocal()` - Batch write all tables to Firestore under `users/{uid}/tables/{table}`
  - `downloadToLocal()` - Transactional replace local DB from Firestore
  - `checkCloudSyncStatus()` - Compares timestamps (60s threshold) + empty state detection
- **Meta doc**: `users/{uid}/meta/sync` with `updatedAt`, `hasData`
- **Conflict resolution**: Last-write-wins (manual upload/download)

### 4.7 UI Components & Design System

#### Theme (`app_theme.dart`, `app_colors.dart`)
- **Warm hospitality palette**: Deep Teal primary (#0F766E), Warm Terracotta accent (#EA580C), Sky Blue (#0284C7)
- **Light mode**: Cream backgrounds (#FAF8F5), warm gradients
- **Dark mode**: Espresso (#141210), warm charcoal cards
- **AppSemanticColors** ThemeExtension for semantic tokens (surfaceCard, border, success/warning/danger, tableHeaderBg, edit/delete highlights)
- **Cairo font** throughout
- **Material 3** with custom PageTransitionsTheme (SmoothPageTransitionsBuilder)

#### Core Widgets
| Widget | Purpose |
|--------|---------|
| `AdaptiveShell` | Responsive navigation shell (mobile/tablet/desktop) |
| `AmbientBackground` | Rich CustomPaint background (glows, waves, glass panels, geometric accents) |
| `BackgroundScaffold` | Scaffold + AmbientBackground + AppBar |
| `GlassSurface` | Glassmorphism container with gold border, sheen, shadow |
| `GoldFieldShell` / `goldFieldDecoration` | Gold-bordered input fields (unified style) |
| `AppModernTable` | Unified responsive table (sticky header, horiz/vert scroll, column visibility, zebra striping, content-width columns) |
| `HeroBalanceCard` | Dashboard hero card with 4-color stacked breakdown bar |
| `QuickActionTile` / `HubActionCard` | Dashboard/Hub action cards |
| `StatusBadge` | Pill badges for sync status |
| `TactilePressWrapper` | Press scale animation (0.96x) |
| `FutureDateField` | Date field with future date confirmation dialog |
| `ColumnVisibilityButton` | Column toggle dropdown with persist |
| `QuickActionsCustomizer` | Dialog to reorder/select quick actions |

### 4.8 Business Logic Pages

| Page | Key Features |
|------|--------------|
| **MainPage** | Dashboard with HeroBalanceCard, sync notifications, customizable quick actions grid, real-time stats via DashboardStatsService |
| **InputSubscribersPage** | Add/edit subscribers with rank (military), name, contribution; duplicate detection |
| **InputPurchasesPage** | Purchase entry with auto-invoice grouping (30min window), item search, misc/drink flags, weighted avg price calc |
| **MealPage** | 3-step wizard: date/meal type → item selection (quantities, stock validation) → member selection (meal count per member) → cost distribution + misc allocation |
| **DrinkPage** | Drink distribution with automatic sugar cost calculation (20g/cup), stock validation |
| **DistributeExpensesPage** | Hub for drink/meal/misc distribution |
| **ShowExpensesPage** | Inventory table (stock/misc) with inline edit, multi-delete, misc summary card |
| **ShowSubscribersPage** | Subscriber list with safe deletion (SubscriberDeletionService checks for active records + carried_over) |
| **PaymentsManagementPage** | Member payment management with local optimistic updates, full/partial payment, carried_over edit, payment history, opening cash |
| **Reports** | 6 unified reports (consumption, expenses, remaining, meals, drinks, member) with filters, Excel export, archive support |
| **EndMonthPage** | Hub for: distribute misc, finalize month, clear data |
| **FinalizeMonth** | Full month close: distributes remaining misc, archives all tables to archive_keys, creates closure_summary, resets month |
| **DatabasePage** | Export/import .db, cloud sync (upload/download), delete/recreate DB |
| **SettingsPage** | Theme toggle, quick actions customizer, sub-account management (master only) |
| **Invoices** | Invoice list with search, merge (multi-invoice → single), details with item move between invoices |

---

## 5. Configuration Files

| File | Purpose |
|------|---------|
| `pubspec.yaml` | Dependencies, assets, fonts, version |
| `analysis_options.yaml` | Lint rules (relaxed: ignores deprecated_member_use, non_constant_identifier_names, etc.) |
| `firebase.json` | Firestore rules path, hosting config (SPA rewrite, caching headers), FlutterFire config |
| `firestore.rules` | Security rules: per-user data isolation, sub-account permissions (page_database, role != 'مراقب' for write) |
| `firestore.rules.example` | Template for rules |
| `.firebaserc.example` | Template for Firebase project ID |
| `deploy.bat` | Windows build & deploy script (clean, pub get, build web, firebase deploy) |
| `rename_apk.bat` | APK renaming with version |

---

## 6. Design Patterns & Conventions

### Naming
- **Files**: snake_case (`meal_page.dart`, `payment_database_service.dart`)
- **Classes**: PascalCase (`MealPage`, `PaymentDatabaseService`)
- **Variables/Methods**: camelCase (`_selectedMealIds`, `_fetchMealsData()`)
- **Constants**: SCREAMING_SNAKE_CASE (`kGoldFieldColor`, `appDateFormat`)
- **Private members**: Leading underscore (`_db`, `_fetchExpensesData()`)

### Code Organization
- **Feature-based directories** under `lib/pages/` (auth, end_month_page, invoices, member_payments, reports_page)
- **Shared core** under `lib/core/` (constants, navigation, utils, widgets)
- **Services** under `lib/services/` (business logic, external integrations)
- **Theme** under `lib/theme/` (colors, theme, controller)
- **Utils** under `lib/utils/` (database, helpers, platform-specific)

### Database Patterns
- **Singleton DatabaseManager** with per-user DB files
- **Schema migrations** in `onUpgrade` + explicit `ensureSchemaVersionX()` methods
- **Triggers** for sync metadata auto-update
- **Raw SQL** with parameterized queries (no ORM)
- **Archive tables** with composite PK `(id, archive_key_id)` + FK to `archive_keys`

### UI Patterns
- **BackgroundScaffold** as base for all pages (ambient bg + app bar + RTL)
- **PopScope** with custom back handling (confirmation dialogs)
- **GoldFieldShell** + `goldFieldDecoration` for consistent inputs
- **AppModernTable** for all tabular data (column visibility, responsive)
- **HeroBalanceCard** for financial summaries (stacked bar + legend)
- **Three-step wizards** for complex forms (MealPage)

### Error Handling
- **try/catch** with `AppLogger.logError()` + user-facing `showAppSnackBar()`
- **Graceful degradation**: Sync failures don't block local operations
- **Database readiness checks** before operations

---

## 7. Running, Building, Testing, Deploying

### Prerequisites
- Flutter SDK 3.x
- Firebase CLI (`dart pub global activate flutterfire_cli`)
- Android Studio / Xcode / Visual Studio (for native builds)

### Local Development
```bash
flutter pub get
flutter run -d chrome          # Web
flutter run -d windows         # Windows desktop
flutter run -d android         # Android
flutter run -d ios             # iOS (macOS only)
```

### Firebase Setup
```bash
# 1. Create Firebase project
# 2. Enable Auth (Email/Password) + Firestore
# 3. Copy firestore.rules.example → firestore.rules and deploy
# 4. flutterfire configure (generates lib/firebase_options.dart)
# 5. Copy .firebaserc.example → .firebaserc with projectId
```

### Build Commands
```bash
# Web (for Firebase Hosting)
flutter build web --release

# Android APK (per ABI)
flutter build apk --release --split-per-abi
# Then run rename_apk.bat

# Android App Bundle
flutter build appbundle --release

# Windows
flutter build windows --release

# iOS
flutter build ios --release
```

### Deploy
```bash
# Web to Firebase Hosting
flutter build web --release
firebase login
firebase deploy --only hosting

# Or use deploy.bat (Windows)
deploy.bat
```

### Testing
```bash
flutter test                              # All tests
flutter test test/adaptive_ui_theme_test.dart  # Specific test file
flutter test --coverage                   # With coverage
genhtml coverage/lcov.info -o coverage/html  # View coverage
```

**Test Coverage**: Widget tests for AdaptiveShell responsiveness (mobile/tablet/desktop), ThemeController persistence, QuickActionsService filtering, MainPage rendering.

---

## 8. Interesting / Unusual Implementations

### 8.1 Ambient Background System
Custom `CustomPaint` with 5 visual layers:
1. Base gradient (warm cream/apricot/mint or espresso)
2. Soft radial glows in brand colors
3. Frosted glass panels with blur mask filter
4. Geometric accents (gold rings, rotated squares, diamonds, dot grids)
5. Flowing bottom waves + hairline gold top wave
All painted once in `RepaintBoundary` - zero frame overhead during scroll/typing.

### 8.2 AppModernTable - Content-Width Columns
Columns sized to **exactly fit content** (TextPainter measurement with Arabic font multiplier 1.45) + padding. Table width = sum of column widths. Horizontal scroll activates only when needed. No stretching.

### 8.3 Per-User Database Files
Each authenticated user gets isolated SQLite file: `expenses_{uid}.db`. Switching users closes old DB, opens new one. Works seamlessly with Firebase sync.

### 8.4 Sub-Account Permission System
Two-tier Firestore structure:
- `users/{masterUid}/sub_accounts/{subUid}` - permissions + role
- `sub_account_parents/{subUid}` - pointer to master for login resolution
Permissions checked at **navigation level** (AdaptiveShell filters destinations), **quick actions level**, and **button level** (AuthService.instance.canEdit/canDelete).

### 8.5 Optimistic Local Updates (PaymentsManagementPage)
Payment actions (full/partial payment, carried_over edit, revert) apply **immediately to local state** with visual highlight (1.4s teal flash), then sync to DB. No loading spinners for UX.

### 8.6 Safe Subscriber Deletion
`SubscriberDeletionService` checks 5 block conditions before deletion:
- Meal records count
- Drink records count  
- Miscellaneous expenses count
- Miscellaneous contributions count
- Carried over balance ≠ 0
Returns detailed `SubscriberBatchDeletionResult` with deleted/blocked lists.

### 8.7 Invoice Auto-Grouping & Merge
Purchases within configurable window (default 30min) auto-group into same invoice. Manual **merge** feature: select multiple invoices → pick target or create new → re-sequence items → delete sources.

### 8.8 Month Finalization Pipeline
Atomic transaction that:
1. Distributes remaining miscellaneous to members (proportional to meals)
2. Archives ALL operational tables to `_archive` variants with `archive_key_id`
3. Creates `closure_summary` per member (consumption, carried_over, remaining_cash)
4. Creates `monthly_totals_archive` with financial snapshot
5. Resets operational tables for new month

### 8.9 Platform-Aware Database Initialization
```dart
// platform_database.dart (conditional import)
import 'platform_database_stub.dart'
    if (dart.library.io) 'platform_database_io.dart'
    if (dart.library.html) 'platform_database_web.dart';
```
- Desktop: `sqfliteFfiInit()` + `databaseFactoryFfi`
- Web: `databaseFactoryFfiWeb` (IndexedDB-backed)
- Mobile: Native sqflite (no init needed)

### 8.10 Gold Field Interaction Design
Empty fields show **gold border** (brand color). Once filled, border reverts to theme default. Focus always gold. Visual cue for required fields without red error state.

### 8.11 Future Date Protection
`FutureDateField` + `confirmFutureDateDialog()` prevents accidental future-date entries in meal/drink/purchase forms with explicit confirmation dialog.

### 8.12 Weighted Average Price Calculation (Purchases)
For stock items: `newUnitPrice = (oldRemaining * oldPrice + addQty * addUnitPrice) / (oldRemaining + addQty)` with safety clamp to ensure inventory book value never exceeds actual value.

### 8.13 Excel Export with Syncfusion
All reports export to `.xlsx` with:
- RTL sheet direction
- Title + extra info (period, archive) + headers + data + totals rows
- Auto-fit columns
- Cross-platform: Web (share), Windows (file picker save), Android/iOS (share sheet)

---

## 9. Database Schema Summary (Key Tables)

| Table | Purpose | Key Columns |
|-------|---------|-------------|
| `expenses` | Stock items + misc + drinks | expense_id, item_name, unit, quantity, price, total_price, consumption, remaining, is_miscellaneous, is_drink, date |
| `members` | Subscribers | member_id, name, rank, contribution, total_due, carried_over, date |
| `meals` | Meal definitions | meal_id, meal_type, date, total_cost, misc_total |
| `meal_items` | Items consumed per meal | meal_item_id, meal_id, item_name, quantity_used, price_at_time |
| `meal_records` | Per-member meal cost | meal_record_id, meal_type, date, member_id, final_cost, meal_id, is_legacy |
| `drink_records` | Per-member drink cost | drink_record_id, date, drink_name, member_id, quantity, total_cost |
| `miscellaneous_expenses` | Misc allocated to member/meal | misc_expense_id, date, amount, meal_type, meal_record_id, member_id |
| `miscellaneous_contributions` | Member misc share | misc_contribution_id, member_id, misc_amount, meal_count, distribution_date |
| `archive_keys` | Archive periods | archive_key_id, archive_name, start_date, end_date, archived_at |
| `monthly_closures` | Month close records | closure_id, closure_date, year, month, archive_key_id |
| `closure_summary` | Per-member month summary | summary_id, closure_id, member_id, totals..., carried_over, remaining_cash |
| `member_payments` | Payment history | payment_id, member_id, amount, payment_type, notes, payment_date |
| `purchase_invoices` | Purchase invoices | invoice_id, invoice_number, invoice_date, total_amount, items_count, notes |
| `purchase_invoice_items` | Invoice line items | invoice_item_id, invoice_id, expense_id, item_name, unit, quantity, unit_price, total_price, is_miscellaneous, is_drink |
| `app_settings` | Persisted UI settings | key, value |
| `sync_metadata` | Sync revision tracking | id (CHECK=1), updated_at, last_synced_remote_at |

_All tables have `_archive` variants with composite PK `(id, archive_key_id)`_

---

## 10. Key Algorithms

### Meal Cost Distribution
```
totalCost = sum(itemQty * itemPrice) + miscTotal
costPerMeal = totalCost / totalMealsAcrossAllMembers
memberCost = memberMeals * costPerMeal
memberMisc = memberMeals * (miscTotal / totalMeals)
```

### Drink Cost with Sugar
```
sugarCostPerCup = sugarPricePerKg * 0.02  // 20g = 0.02kg
finalUnitPrice = drinkUnitPrice + sugarCostPerCup
totalCost = quantity * finalUnitPrice
// Validates sugar stock: totalSugarConsumedKg <= sugarOriginalQuantity
```

### Miscellaneous Distribution (End Month)
```
availableMisc = totalMiscPurchases - totalMealMisc
distributionPerMeal = availableMisc / totalMealsInMonth
memberMisc = memberMealCount * distributionPerMeal
```

### Invoice Auto-Grouping
```sql
-- 30-minute window (configurable)
WHERE newItem.created_at - lastItem.created_at <= 30 minutes
AND same user session
```

---

This document serves as a permanent reference for the Expense Distribution App codebase. Update when significant architectural changes occur.