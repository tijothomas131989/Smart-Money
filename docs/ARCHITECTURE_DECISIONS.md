# Smart Money — Architecture Decision Records (ADR)

**Status:** Locked baseline (Phase 0)

## ADR-001: Feature-First Clean Architecture
- **Decision:** Organize `lib/` into `app/`, `core/`, and `features/<feature>/{domain,data,presentation}`.
- **Dependency Direction:** `presentation -> domain <- data`. Domain imports **only pure Dart** (zero Flutter, zero `sqflite`, zero `http`, zero platform plugins).
- **Enforcement:** Automated architecture test (`test/architecture/clean_architecture_test.dart`) verifies no `domain/` file imports Flutter, UI, DB, HTTP, or `data/`/`presentation/`, and no `presentation/` file imports `sqflite` directly.

## ADR-002: State Management & DI — Riverpod (`flutter_riverpod`)
- **Decision:** Use manual, strongly-typed `flutter_riverpod` (`Provider`, `NotifierProvider`, `AsyncNotifierProvider`, `FutureProvider`) without fragile build_runner codegen.
- **Rationale:** Zero codegen mismatch risk on Dart 3.14, compile-safe DI, easy overrides in unit/widget/integration tests, clean immutable state. One consistent state management approach across the entire app.

## ADR-003: Navigation — `go_router` with `StatefulShellRoute.indexedStack`
- **Decision:** Use `go_router` with a `StatefulShellRoute.indexedStack` hosting the 6 primary destination tabs in exact fixed slots around the central FAB:
  - Slot 1: `/home`
  - Slot 2: `/transactions`
  - Slot 3: `/accounts`
  - Slot 4: Central FAB (modal bottom sheet action launcher — **not a route**)
  - Slot 5: `/wealth`
  - Slot 6: `/analysis`
  - Slot 7: `/settings`
- Secondary destinations (People, Households, Categories, Reports, Audit, Notifications, Account Details, Investment Details, Loan Details, Shared Period Details, Shared Batch Details, Settlement Details, Converter Detail, Backup & Restore, Diagnostics, plus all 8 Add/Edit Form Routes) live inside typed routes with deterministic back paths and an explicit recovery `errorBuilder` screen for unknown routes.

## ADR-004: Authoritative Money & Financial Arithmetic
- **Decision:** Pure Dart `BigInt`-backed `Money` (`minorUnits`, `currencyCode`, `precision`) and `ScaledDecimal` (exact fixed-point decimal with scale 12 for rates, quantities, percentages, and interest accruals).
- **Rounding Policy:** Centralized `RoundingMode` (default `halfUp` for currency display/settlements). Shared expense remainder cents are distributed deterministically (explicit `roundingAdjustmentMinor` tracked per allocation so `sum(allocations) == allocatedTotal` exactly).
- **Prohibition:** Never use binary `double` for stored balances, ledger replay, loan splits, shared splits, or totals. Convert to `double` only at the final `fl_chart` rendering boundary.

## ADR-005: Relational Database — SQLite (`sqflite` + `sqflite_common_ffi`)
- **Decision:** Real relational SQLite database with `PRAGMA foreign_keys = ON`, `PRAGMA journal_mode = WAL`, normalized tables, explicit indexes, versioned schema migrations (`MigrationRunner`), and atomic `txn` transactions for every multi-record write.
- **Tests:** Every database repository, migration, rollback, and reconciliation invariant is tested against a real in-memory/temp SQLite database via `sqflite_common_ffi` — zero fake mock repositories in production!
- **Encryption honesty:** Backup files are **genuinely encrypted** with AES-256-GCM using a key derived via PBKDF2-HMAC-SHA256 (100,000 iterations) from the user's backup passphrase, with SHA-256 integrity verification before restore. Platform secrets (app lock PIN hash/salt, keystore values) are stored in `flutter_secure_storage` (Android Keystore / EncryptedSharedPreferences). Local SQLite file uses Android app-private sandboxed storage (mode `0600`, `allowBackup="false"`) and OS file-based encryption; if a platform lacks transparent SQLCipher integration, Diagnostics reports this truthfully.

## ADR-006: Single Authoritative Financial Calculation Engine
- **Decision:** `lib/core/finance/financial_engine.dart` (pure Dart, zero UI/DB imports) is the **only** source of truth for:
  - Account balance calculation by account type (Cash/Bank/Wallet, Credit Card liability & available credit, Investment cash vs valuation, Loan principal vs total outstanding)
  - Transaction classification (transfers excluded from income/expense)
  - Net worth (`Assets - Liabilities` within explicit currency/conversion basis)
  - Investment ROI (`((currentValue - investedAmount) / investedAmount) * 100`)
  - Loan schedules & repayment allocation (`Reducing Balance`, `Flat Rate`, `Bullet Loan`; `Outstanding = Remaining Principal + Outstanding Interest + Outstanding Penalties + Outstanding Fees`)
  - Shared purchase item-level allocations (equal, custom amount, quantity-based, item-specific with explicit rounding residual)
  - Settlement status (`UNPAID`, `PARTIALLY_SETTLED`, `SETTLED`) and receivable/payable netting
  - Currency conversion with provenance retention
  - All 12 read-only Financial Audit checks

## ADR-007: Global Theme Engine (10 Families × 2 Modes = 20 Appearances)
- **Decision:** Centralized `SmartMoneyThemeEngine` exposing `ThemeExtension<SmartMoneyTokens>` with:
  - 10 distinct theme families: Pure Violet, Ivory Indigo, Emerald Forest, Royal Sapphire, Imperial Gold, Crimson Ruby, Arctic Cyan, Volcanic Sunset, Orchid Magenta, Botanical Citrus.
  - Separate Light and Dark modes (20 total appearances). Light modes are genuinely light and family-tinted; dark modes retain their family hue (never flat black/grey).
  - Single consistent 3-stop gradient direction (`Alignment.topLeft` → `Alignment.bottomRight`) for major surfaces, app bar, bottom navigation, FAB, and selected highlight surfaces.
  - Non-gradient dense surfaces for inputs, data rows, and tables.
  - Semantic status tokens paired with icon/text/shape (never color alone).

## ADR-008: Live Exchange Rate Provenance
- **Decision:** HTTPS-only `ExchangeRateRemoteDataSource` querying `https://open.er-api.com/v6/latest/{base}` (fallback `https://api.frankfurter.dev/v1/latest?base={base}`), cached in SQLite `exchange_rates`.
- **Freshness Policy:**
  - `< 12 hours` from successful remote fetch → `LIVE` (only right after remote fetch/fresh window)
  - `12 hours – 7 days` cached in DB → `CACHED`
  - `> 7 days` cached in DB → `STALE`
  - No rate stored and fetch failed/offline → `UNAVAILABLE` (UI never invents a rate!)
- Converter is strictly read-only informational utility and never mutates accounts, transactions, or historical reports.

## ADR-009: Logging & Diagnostics Redaction
- **Decision:** `AppLogger` automatically redacts sensitive patterns (passwords, PINs, tokens, passphrases, keys, raw account numbers) before storing bounded diagnostic incidents in SQLite `incident_logs`. No personal financial amounts are emitted to exported diagnostic bundles.

## ADR-010: Play Store Release Configuration
- **Decision:** Release builds read signing config from `android/key.properties` or CI environment variables (`KEYSTORE_PATH`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`). Never commit keystores or passwords. R8 code shrinking + ProGuard rules enabled for release builds, `android:allowBackup="false"`, `android:usesCleartextTraffic="false"`, strict `network_security_config.xml`, minimal permissions (`INTERNET`, `USE_BIOMETRIC`).
