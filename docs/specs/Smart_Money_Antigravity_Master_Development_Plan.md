# Smart Money
## Antigravity Master Development Plan
### Flutter Cross-Platform Application | Clean Architecture | End-to-End Delivery

**Purpose:** This document is the execution plan for building Smart Money from a sound foundation into a complete, connected and verified application. It is written as an implementation contract for Antigravity.

**Product concept authority:** `Smart_Money_App_Concept_and_Vision.md`  
**Permanent engineering rules:** `Smart_Money_Permanent_Constitution.md`

**Non-negotiable outcome:** A working application for ordinary people. No dummy pages, placeholder data, decorative-only controls, fake states, disconnected routes, temporary mock repositories in production paths, or unfinished feature shells.

---

# 1. Mission and Execution Contract

Build Smart Money using Flutter and Dart with genuine Clean Architecture and cross-platform design.

The product must be understandable to common people, not designed around developer terminology. The interface must be compact, clear, consistent and fully connected to real domain logic and persistent data.

Antigravity must not begin by drawing a collection of screens. It must first establish the architecture, financial rules, data model, navigation, persistence, security boundaries and testing strategy. Then build each feature end to end.

## 1.1 Absolute prohibitions

Never:
- Create dummy pages, empty feature destinations or “coming soon” sections and call them complete.
- Add buttons that do nothing.
- Add forms that do not save to persistent storage.
- Display hardcoded balances, sample transactions, fake charts or invented exchange rates in production.
- Use fake loading, success, failure or audit results.
- Add a route without a real destination and defined back behaviour.
- Create a second calculation engine to work around a defect in the first.
- Put database access or financial business rules inside widgets.
- Use screen-specific patches to hide a shared architecture or design-system defect.
- silently change or delete existing user data during migrations.
- mark a phase complete because the app compiles.
- use temporary in-memory data as the final implementation of a persistent feature.

For automated tests, test fixtures and seeded demo data are permitted only in isolated test/demo environments, clearly separated from a user's real data. They must never leak into normal production use.

## 1.2 Required execution behaviour

Before changing an existing project:
1. Inspect the full repository, current branch, working tree, existing modules, dependencies, build configuration, routes, database, tests and assets.
2. Identify existing working functionality and preserve it.
3. Produce a concise architecture and implementation inventory.
4. Identify defects and unresolved decisions.
5. Make a dependency map and a phased implementation sequence.
6. Do not replace an existing foundation until its role and migration path are understood.

If no project exists, create the foundation cleanly. If a project already exists, adapt it without destructive rewrites.

---

# 2. Product Structure and Navigation Contract

## 2.1 Primary mobile shell

Implement one shared application shell with:
- Fixed app bar.
- Scrollable page body.
- Fixed bottom navigation.
- Central FAB as the fourth position.

Exact bottom order:

| Slot | Item | Behaviour |
|---|---|---|
| 1 | Home | Opens the financial overview |
| 2 | Transactions | Opens the transaction register |
| 3 | Accounts | Opens all account types and shared-expense section |
| 4 | FAB | Opens the global Add action sheet; not a route |
| 5 | Wealth | Opens investments, assets and loans |
| 6 | Analysis | Opens financial analysis |
| 7 | Settings | Opens app preferences, security, backup and diagnostics |

The FAB must not be implemented as a navigation destination. It is a central action control.

## 2.2 App bar

Build one reusable app-bar component:
- Fixed while content scrolls.
- Displays the current destination title once.
- Supports contextual actions only where relevant.
- Uses the global theme.
- Handles safe areas and platform insets.
- Does not duplicate the title in the page body.
- Must not create a different app-bar implementation for every feature.

## 2.3 Bottom navigation

- Use stable slots and predictable geometry.
- Prevent label collisions, FAB overlap and shifting.
- On narrow screens or long translations, use measured compact labels or icon-only mode with accessible names.
- Keep navigation destinations in the same order.
- Keep the bar fixed while page content scrolls.
- Preserve selected destination and navigation state through ordinary rebuilds.
- Adapt wider layouts without breaking the information architecture.
- Ensure modal sheets, keyboard and system insets do not cover critical actions.

## 2.4 Secondary destinations

Create real destinations and route definitions for:
- People.
- Households.
- Categories.
- Reports.
- Financial Audit.
- Notifications.
- Account details.
- Investment details.
- Loan details.
- Shared expense period details.
- Shared purchase details.
- Settlement details.
- Currency converter detail if needed.
- Backup and restore.
- Diagnostics.

Place secondary destinations contextually from the relevant primary pages or Settings. Do not create a disconnected miscellaneous page solely to house unfinished features.

## 2.5 Route quality

For every route, define:
- Route identifier and typed parameters.
- Entry points.
- Back behaviour.
- Required access/scope.
- Loading, empty, error and unavailable states based on actual repository outcomes.
- Deep-link behaviour where supported.
- State restoration expectations.

No route may resolve to a blank page or generic placeholder. Unknown routes must show a genuine, concise not-found/recovery screen with a working return action.

---

# 3. Foundation Decisions Before Feature Work

Antigravity must inspect and document decisions before implementation.

## 3.1 Flutter baseline

- Use a supported stable Flutter SDK and compatible Dart version available in the build environment.
- Record exact versions in project documentation and lockfiles.
- Configure Android, iOS, web and desktop targets that the selected Flutter version and dependencies genuinely support.
- Do not claim a platform is supported until it builds and its key flows are verified.
- Keep platform-specific code behind adapters.

## 3.2 Clean Architecture

Enforce dependency direction:

`Presentation -> Domain <- Data implementations`

The domain must not import Flutter, UI libraries, database packages, networking clients or platform APIs.

### Presentation
- Pages and widgets.
- State management.
- Form presentation and field-level feedback.
- Navigation and UI effects.
- Mapping domain results into human-readable states.

### Domain
- Entities and value objects.
- Repository interfaces.
- Use cases.
- Validation and financial policies.
- Financial calculations.
- Domain errors and business outcomes.

### Data
- Repository implementations.
- Local persistence.
- Remote exchange-rate providers where configured.
- Mappers and serializers.
- Database migrations.
- Backup, import and export data handling.

### Core
- Design system.
- Navigation foundations.
- Secure storage interfaces/adapters.
- Logging and diagnostics.
- Date, currency and number formatting.
- Common result and error types.

Do not allow circular dependencies. Add automated architecture checks or tests where feasible.

## 3.3 State management

Select one maintained state-management approach after inspecting the project and compatibility requirements. Record the decision and use it consistently. Do not mix several approaches without a documented reason.

Every screen state must represent real application conditions, not arbitrary demonstration states.

## 3.4 Database decision

Select a maintained relational local database suitable for Flutter, transactions, migrations, indexes and cross-platform support. Record:
- Package and version.
- Supported platforms.
- Transaction support.
- Migration mechanism.
- Encryption capability and limitations.
- Backup and restore strategy.
- Query and indexing strategy.

Do not claim database encryption unless the chosen implementation actually encrypts the database and its key lifecycle is correctly implemented. If platform support differs, document the real protection model per platform.

## 3.5 Financial numeric representation

Use decimal-safe calculations or integer minor units with explicit currency precision. Never use binary floating-point as the authoritative representation for money.

Create central types and services for:
- Money amount.
- Currency code.
- Currency precision.
- Rounding policy.
- Exchange rate.
- Converted money.
- Date/time and timezone handling.

Persist sufficient precision and the exact conversion basis used for financial reporting.

---

# 4. Repository and Module Blueprint

Use a feature-first structure with clear layer boundaries. Adapt names to the existing repository, but preserve responsibilities.

Suggested structure:

```text
lib/
  app/
    app.dart
    bootstrap/
    routing/
    shell/
  core/
    architecture/
    database/
    errors/
    logging/
    security/
    diagnostics/
    formatting/
    currency/
    design_system/
      theme/
      tokens/
      components/
  features/
    home/
      presentation/
      domain/
      data/
    transactions/
      presentation/
      domain/
      data/
    accounts/
      presentation/
      domain/
      data/
    shared_expenses/
      presentation/
      domain/
      data/
    people/
      presentation/
      domain/
      data/
    households/
      presentation/
      domain/
      data/
    wealth/
      presentation/
      domain/
      data/
    investments/
      presentation/
      domain/
      data/
    loans/
      presentation/
      domain/
      data/
    analysis/
      presentation/
      domain/
      data/
    categories/
      presentation/
      domain/
      data/
    reports/
      presentation/
      domain/
      data/
    audit/
      presentation/
      domain/
      data/
    settings/
      presentation/
      domain/
      data/
    backup/
      presentation/
      domain/
      data/
  l10n/
test/
  unit/
  integration/
  widget/
  golden/
  architecture/
integration_test/
docs/
```

This is a responsibility map, not a demand to create empty folders. Create feature files when implementing the real feature. Do not create empty modules to make the repository look complete.

---

# 5. Domain Model and Data Foundation

Design the data model before building dependent UI. Produce an entity relationship diagram and data dictionary. Use stable IDs, foreign keys, constraints, indexes, created/updated timestamps and explicit soft-delete/archive policy where appropriate.

## 5.1 Core entities

At minimum, assess and implement the following real domain entities:

- Person
- Household
- HouseholdMembership
- Account
- AccountOwner / ownership relationship
- Currency
- Category
- Transaction
- TransactionSplit or allocation where required
- Product
- Purchase
- PurchaseItem
- Investment
- InvestmentValuation
- Loan
- LoanRepayment
- SharedExpensePeriod
- SharedPurchaseBatch
- SharedPurchaseItem
- SharedItemParticipant
- SharedAllocation
- Settlement
- ExchangeRate
- Attachment/Receipt metadata if supported
- AuditRun
- AuditFinding
- AppPreference
- BackupRecord

Do not flatten different concepts into one overloaded table. Do not create entities that have no implemented use. Finalise the model based on actual feature rules and document the decision.

## 5.2 Relationship and ownership rules

- Person and household membership are separate.
- Account ownership is explicit.
- A household can have multiple people.
- A shared purchase can include different participants for different items.
- A transaction can link to purchase details without duplicating the financial outflow.
- A loan repayment links to the loan and its payment transaction.
- An investment valuation is distinct from cash held in an account.
- An exchange rate is distinct from an account balance.
- A settlement payment clears an amount owed; it is not new income.

## 5.3 Persistence requirements

Every create/update/delete/archive action must:
- Validate domain rules.
- Persist through a repository.
- Use database transactions for multi-record operations.
- Return a typed success or failure.
- Refresh affected views through the state-management layer.
- Preserve an audit/change history where required.
- Avoid partial saves.

For multi-step records, either the complete operation commits or none of it commits.

## 5.4 Migrations

- Use versioned migrations.
- Test upgrades from every supported prior schema version.
- Preserve existing user data.
- Test interrupted migration recovery.
- Never silently drop or rewrite financial history.
- Include a verified backup/recovery path before risky migrations.

---

# 6. Financial Rules Engine

Implement one authoritative domain service layer used by Home, Accounts, Wealth, Analysis, Reports and Audit.

## 6.1 Transaction classification

Income:
- Increases the relevant account balance.
- Counts as income in analysis.

Expense:
- Decreases the relevant account balance.
- Counts as expense in analysis.

Transfer:
- Decreases one owned account and increases another owned account.
- Does not count as income or expense.
- Must reconcile across source and destination accounts.
- Fees, if any, are recorded separately with explicit classification.

## 6.2 Money and currency

- Every amount has a currency.
- Never sum different currencies without an explicit conversion.
- Store source amount and currency.
- Store target/reporting currency when conversion occurs.
- Store rate, timestamp, source/provider and conversion direction.
- Do not silently apply today's rate to historical transactions.
- Distinguish live, cached, stale and unavailable exchange rates.
- Use central rounding rules.
- Show rounding residuals in shared allocations.

## 6.3 Balance calculation

Define account-specific balance rules. Do not use one generic formula for cash, credit cards, investments and loans.

- Cash/bank/wallet accounts: opening balance plus posted inflows minus posted outflows, including transfers.
- Credit accounts: represent credit liability and available credit separately where the product supports both.
- Investment accounts: distinguish cash balance, contributed/invested amount and current valuation.
- Loan accounts: show principal and total outstanding liability separately.
- Archived accounts retain historical records and remain available in historical reports.

All balance summaries must be derived from authoritative records or a reconciled cached result with a clear invalidation strategy.

---

# 7. Primary App Shell and Compact Design System

## 7.1 Compact UI requirements

- Use compact rows, restrained spacing and information-dense layouts.
- Avoid oversized cards, large blank areas and oversized typography.
- Use cards only for meaningful grouping.
- Keep secondary details in detail pages or expandable areas.
- Avoid repeated titles and labels.
- Use concise everyday language.
- Use consistent component geometry.
- Use lazy lists for long records.
- Avoid decorative charts without decision value.

## 7.2 Theme system

Implement one central theme engine with 10 families and Light/Dark modes, yielding 20 appearances:
1. Pure Violet
2. Ivory Indigo
3. Emerald Forest
4. Royal Sapphire
5. Imperial Gold
6. Crimson Ruby
7. Arctic Cyan
8. Volcanic Sunset
9. Orchid Magenta
10. Botanical Citrus

Rules:
- Theme family and Light/Dark mode are separate settings.
- Dark appearances retain their family hue and are not all black.
- Light appearances are genuinely light and tinted.
- Major surfaces, app bar, navigation and FAB use central three-stop gradient tokens.
- Do not force gradients onto dense inputs or data tables.
- All components consume semantic tokens.
- No screen-specific raw colour palette.
- Status is communicated by colour plus text/icon/shape.
- Verify all 20 appearances.

## 7.3 Reusable components

Implement and test reusable components for:
- Fixed app bar.
- Fixed bottom navigation.
- Central FAB and action sheet.
- Compact section header.
- Financial amount display.
- Currency badge.
- Summary metric.
- Account row.
- Transaction row.
- Status indicator.
- Filter control and filter sheet.
- Date-range selector.
- Person selector.
- Household selector.
- Empty state.
- Error state.
- Offline/stale-data indicator.
- Confirmation dialog.
- Form field and validation message.
- Compact chart frame with accessible data details.

A component is not complete until it uses theme tokens, has accessibility semantics and is exercised by tests.

---

# 8. Feature Implementation Sequence

Implement every feature vertically: domain rules, persistence, repository, use cases, UI, navigation, tests and documentation. Do not build a full set of mock screens first.

## Phase 0 — Repository Audit and Requirements Lock

Tasks:
1. Inspect repository and working tree.
2. Record Flutter/Dart versions and supported targets.
3. Inspect existing app, database, routes, state management, packages, tests and assets.
4. Identify existing features and their actual completion state.
5. Record architecture violations and financial logic already present.
6. Produce `docs/PROJECT_INVENTORY.md`.
7. Produce `docs/ARCHITECTURE_DECISIONS.md`.
8. Produce `docs/FEATURE_ACCEPTANCE_MATRIX.md`.
9. Produce initial ERD and domain glossary.
10. Resolve conflicts with this master plan before implementation.

Gate:
- No feature implementation begins until the existing state and migration risks are understood.
- Do not report an existing feature as complete without verifying its real data flow.

## Phase 1 — Build, Architecture and App Bootstrap

Tasks:
1. Configure Flutter targets and build flavours/environments.
2. Establish Clean Architecture boundaries.
3. Establish dependency injection.
4. Establish selected state management.
5. Establish typed errors/results.
6. Establish logging with sensitive-data redaction.
7. Establish route configuration and navigation state.
8. Establish app bootstrap and asynchronous startup.
9. Establish database interface and migration runner.
10. Establish CI/static analysis/formatting/test commands.
11. Add architecture tests.
12. Add a real app-level failure/recovery strategy.

Gate:
- App launches on each claimed target.
- Dependency direction is verified.
- No blocking database or file work occurs on the UI thread.
- A test feature can execute a real repository round trip using the chosen database, not a production mock.

## Phase 2 — Domain, Database and Financial Foundation

Tasks:
1. Finalise entities and relationships.
2. Create schema, constraints and indexes.
3. Implement migrations.
4. Implement money/currency value objects.
5. Implement decimal-safe arithmetic and rounding.
6. Implement transaction classification rules.
7. Implement account-specific balance rules.
8. Implement exchange-rate model and cache policy.
9. Implement audit/change history requirements.
10. Implement repository contracts and real database repositories.
11. Test atomic multi-record operations and rollback.

Gate:
- Unit tests prove arithmetic and classification.
- Database tests prove constraints, migrations, relationships and rollback.
- No feature UI is allowed to calculate authoritative balances independently.

## Phase 3 — Design System and App Shell

Tasks:
1. Implement semantic theme tokens.
2. Implement all 10 families and Light/Dark appearances.
3. Implement central three-stop gradients for applicable surfaces.
4. Implement typography, spacing, shapes, borders and status tokens.
5. Implement fixed app bar.
6. Implement fixed seven-position bottom navigation.
7. Implement central FAB shell and compact action sheet.
8. Implement safe-area and keyboard handling.
9. Implement responsive layouts for supported widths.
10. Implement accessibility labels, focus and reduced-motion behaviour.
11. Create screenshot/golden tests for key shell components across theme appearances.

Gate:
- All navigation slots are correctly ordered.
- FAB does not become a route.
- No collisions at narrow widths or long labels.
- App bar and navigation remain fixed while content scrolls.
- All 20 appearances are inspected.

## Phase 4 — People, Households and Categories

Tasks:
1. Implement create/edit/archive/view People.
2. Implement create/edit/archive/view Households.
3. Implement household membership history.
4. Implement explicit account ownership relationships.
5. Implement category management for income, expenses, investments and loans.
6. Implement search and selection controls.
7. Implement repository persistence and validation.
8. Implement access and privacy boundaries.
9. Implement real empty states based on database results.

Gate:
- Saved people are reusable in shared-purchase forms.
- Household membership never silently changes asset/account ownership.
- All CRUD actions persist and reload correctly.

## Phase 5 — Accounts

Accounts is the complete account register, not a bank-only page.

Implement account types:
- Cash and physical wallet.
- Bank and savings.
- Digital wallet/payment platform.
- Credit card/credit account.
- Personal account.
- Professional/business account.
- Investment-platform account.
- Loan/liability account.
- Other supported account type.

Tasks:
1. Implement account create/edit/archive/reactivate.
2. Implement owner and household association.
3. Implement currency selection.
4. Implement opening balance and account-specific balance calculation.
5. Implement account list and account details.
6. Implement account ledger.
7. Implement account transfers.
8. Implement account status and history.
9. Implement filtering and search.
10. Implement the **Shared Expenses & Settlements** section within Accounts as specified in Phase 8.

Gate:
- Each account type displays the correct financial meaning.
- Account balances reconcile with transaction history.
- Transfers reconcile between accounts and are not income/expense.
- Archived accounts retain historical visibility.

## Phase 6 — Transactions

Tasks:
1. Implement income creation and editing.
2. Implement expense creation and editing.
3. Implement transfer creation and editing.
4. Implement transaction validation.
5. Implement transaction list, details and filters.
6. Implement search, sort and date range.
7. Implement safe reversal/deletion policy and history.
8. Link purchase/product records without duplicate financial counting.
9. Implement export-ready query interfaces.
10. Implement complete UI state mapping from real repository results.

Gate:
- Every form saves and reloads from persistent storage.
- Balance and analysis update correctly.
- Transfers are excluded from income and expenses.
- Duplicate submission is prevented.

## Phase 7 — FAB and Add Workflows

The FAB must launch real workflows, not a list of placeholder actions.

Required actions:
- Add Expense.
- Add Income.
- Transfer.
- Add Purchase/Items.
- Add Shared Purchase.
- Add Investment.
- Add Loan.
- Record Loan Repayment.

Tasks:
1. Build compact action sheet.
2. Wire each action to a real typed route/form.
3. Add correct defaults and validation.
4. Prevent double submission.
5. Support cancellation without accidental data loss.
6. Return to the correct prior context after save/cancel.
7. Ensure menu state is transient and safely reset on recreation.

Gate:
- Every visible FAB action has a completed end-to-end workflow.
- No action opens an empty page or dummy form.

## Phase 8 — Shared Expenses & Settlements

This feature is a section inside Accounts. Do not rename or replace the Accounts page.

### 8.1 Data and domain

Implement:
- SharedExpensePeriod.
- SharedPurchaseBatch.
- SharedPurchaseItem.
- Item participant relationship.
- Allocation method.
- Participant allocation.
- Settlement.
- Linked payer transaction.
- Change/adjustment history.

Use stable IDs and foreign keys. Multi-item batch creation and allocations must commit atomically.

### 8.2 Add shared purchase workflow

1. FAB -> Add Shared Purchase.
2. Select date/time.
3. Select payer from saved People.
4. Select payment account and currency.
5. Enter description if needed.
6. Add one or more items.
7. For each item enter item name, quantity, unit price and total.
8. Select the saved people sharing that particular item.
9. Choose equal, custom-amount or quantity-based allocation.
10. Show allocation preview.
11. Validate all totals and rounding.
12. Save batch, items, allocations and linked financial transaction atomically.

### 8.3 Period grouping

- Create or select a sharing period such as a week, month or custom date range.
- A period contains multiple purchase batches.
- Each batch contains multiple items.
- Different items can have different participants.
- Show period totals, each participant's share, paid-back amount and outstanding amount.
- Closing a period freezes its normal editing state but retains history. Reopening or adjusting must be explicit and audited.

### 8.4 Settlement logic

For each participant calculate:
- Allocated share.
- Amount repaid.
- Outstanding amount.
- Settlement status.

Allow partial and full settlements. Link repayment to a settlement record and the actual cash/account movement.

### 8.5 Non-negotiable accounting invariants

- Original payer purchase is one actual expense/outflow.
- Participant allocations are receivables/claims, not repeated copies of the purchase expense.
- Total item values reconcile with batch total.
- Allocation totals reconcile with allocated amount.
- Paid plus outstanding equals the participant obligation, allowing only an explicit rounding adjustment.
- Repayment clears the amount receivable and is not new income.
- A participant who pays the merchant is represented as the payer.
- Different items may have different participant sets.
- No participant is assumed to share every item.
- No household membership automatically creates an allocation.
- Preserve historical allocations when a person leaves a group.

### 8.6 UI

Inside Accounts:
- Compact Shared Expenses & Settlements summary.
- Period list.
- Period details.
- Purchase batch list.
- Batch item/participant details.
- Settlement list and settlement entry.
- Participant balance view.

Do not place all item-level detail on the main Accounts page.

### 8.7 Tests

Test:
- One item / two people.
- Multiple items / different participant groups.
- Unequal custom split.
- Quantity split.
- Partial settlement.
- Full settlement.
- Rounding remainder.
- Payer is also a participant.
- Different payer per batch.
- Participant leaves household.
- Batch save failure rolls back all related records.
- Settlement does not count as income.
- Purchase is not duplicated in expense totals.

Gate:
- Every invariant is covered by domain tests.
- Integration tests prove the full purchase-to-settlement workflow.
- UI is connected to the actual database repositories.

## Phase 9 — Wealth: Investments and Loans

### Investments

Implement:
- Investment categories.
- Investment record.
- Contributions/invested amount.
- Valuations with valuation date and source.
- Current value.
- Gain/loss and ROI.
- Allocation and history.
- Link to funding account/transaction where applicable.

ROI:
`((Current Value - Invested Amount) / Invested Amount) * 100`

Rules:
- Current valuation is not available cash.
- Manual/imported/verified-source values are distinguished.
- Stale values are labelled.
- Investment account cash and asset valuation are not double-counted.

### Loans

Implement:
- Personal, business, car, house and gold loan types.
- Institution, owner, household scope and currency.
- Principal and terms.
- Rate basis and interest method.
- Accrual frequency and compounding where applicable.
- Start/end dates.
- Payment frequency and EMI.
- Loan status.
- Repayment schedule.
- Repayment register.
- Principal/interest/fee/penalty allocation.
- Outstanding balance and next due date.

Methods:
- Reducing balance.
- Flat rate.
- Bullet loan.

Outstanding:
`Remaining Principal + Outstanding Interest + Outstanding Penalties + Outstanding Fees`

Gate:
- Loan calculations have independent test cases.
- Payments allocate correctly.
- Investment and loan records persist and appear in relevant summaries.
- No unverified estimate is presented as a confirmed value.

## Phase 10 — Home and Currency Converter

Build Home only after underlying accounts, transactions, wealth and currency services are functional.

Home must show:
- Current person/household scope.
- Reporting currency.
- Net worth summary.
- Cash flow.
- Account snapshot.
- Investment snapshot.
- Loan/liability snapshot.
- Recent transactions.
- Real-data insights.
- Compact current-value currency converter.

### Currency converter

Implement:
- Source and target currency selection.
- Amount entry.
- Swap.
- Converted amount.
- Rate, source and timestamp.
- Live/cached/stale/unavailable state.
- Last-known valid rate cache.
- Retry/refresh action where provider supports it.
- Offline behaviour.

Support at least EUR, USD, INR, GBP, AED, SAR, SGD, AUD, CAD, JPY, ZAR, MYR and BRL, with extensible ISO currency support.

Do not invent rates. If no valid rate exists, show unavailable. Do not mutate stored transactions or account balances through the converter.

Gate:
- Home figures reconcile with the underlying domain services.
- Converter rate provenance is visible.
- Cached rates are never labelled live.
- Offline behaviour is tested.

## Phase 11 — Analysis

Analysis is a primary bottom-navigation destination.

Implement real calculations and visualisations for:
1. Overview: income, expenses, net flow and net worth trend.
2. Cash flow over time.
3. Spending by category and period comparison.
4. Account balance movement.
5. Product spending, quantity and purchase frequency.
6. Shared expenses, participant shares, receivables and settlements.
7. Investment allocation and performance.
8. Loan outstanding and repayment progress.
9. Person and household scope comparison.
10. Currency exposure where conversion data is reliable.

Requirements:
- All charts use repository-backed domain results.
- Every chart has a period, scope and currency.
- Exact values are accessible.
- Filters are consistent.
- No unlike-currency aggregation without explicit conversion.
- Label projections and estimates.
- Avoid chart decoration that has no analytical purpose.

Gate:
- Reconcile analysis totals against transaction and account records.
- Test filters and date boundaries.
- Test empty data and mixed-currency cases.

## Phase 12 — Reports

Implement:
- Transaction History.
- Category Report.
- Product Purchase Intelligence.
- Shared Expense and Settlement Report.
- Investment Report.
- Loan Report.
- Complete Financial Statement.
- Individual Financial Profile.
- Household Financial Profile.
- Custom Report.

Every report must use the same domain calculation services as Home and Analysis.

Include period, scope, currency, conversion basis, filters, generated timestamp, report identifier and data limitations.

Implement real PDF/export generation and verify the actual output. Do not add export buttons until the export works.

Gate:
- Compare report totals with source data and Analysis.
- Validate multi-currency disclosures.
- Verify PDF layout and file output on supported platforms.

## Phase 13 — Audit and Diagnostics

Implement financial audit checks:
1. Principal equation.
2. Outstanding balance.
3. Next due date.
4. Negative balance.
5. Interest sanity.
6. Ledger integrity.
7. Database versus transaction replay.
8. Currency integrity.
9. Shared allocation integrity.
10. Settlement integrity.
11. Duplicate transaction detection.
12. Transfer classification integrity.

Statuses:
- PASS
- WARNING
- FAIL
- UNAVAILABLE

Diagnostics under Settings must show actual measurements only:
- App/build version.
- Database access/integrity.
- Migration status.
- Storage.
- Backup status.
- Background job failures.
- Currency provider/cache status.
- Financial audit status.
- Recent errors.

Separate current health from incident history. Audit is read-only. Missing history is unverified, not a pass.

Gate:
- Each check has a test and traceable evidence.
- One failing check does not crash the audit screen.
- No fabricated health score or successful audit.
- Sensitive data is redacted from exported diagnostics.

## Phase 14 — Settings, Security and Backup

Implement real settings:
- Personal profile preferences.
- Language, region, timezone and date format.
- Default/reporting currency.
- Theme family and Light/Dark mode.
- Number formatting.
- Security/app lock where supported.
- Backup and restore.
- Data management.
- Notifications.
- Diagnostics.
- App and engine version/about.

Security:
- Choose a maintained database encryption strategy appropriate to each target.
- Protect encryption keys with platform secure storage.
- Do not store secrets in source, logs or plain preferences.
- Restrict personal/household data access.
- Validate imports.
- Encrypt backups and verify integrity.
- Validate backup before restore.
- Confirm destructive actions.
- Redact sensitive logs.

Gate:
- Test lock/unlock.
- Test backup, corruption detection and restore.
- Test access separation.
- Test logs and diagnostic exports for sensitive leakage.

## Phase 15 — Cross-Platform and Accessibility Verification

For every claimed platform:
- Build release and debug configurations.
- Verify navigation, forms, keyboard behaviour, safe areas and scrolling.
- Verify local persistence.
- Verify backup/export capability.
- Verify responsive layout.
- Verify app lifecycle and interruption recovery.
- Verify accessibility labels, focus order and text scaling.
- Verify theme consistency.

Do not claim unsupported features on a platform. Use explicit capability reporting rather than dead controls.

## Phase 16 — Final Hardening and Release

Tasks:
1. Run all unit, widget, integration and architecture tests.
2. Run static analysis and formatting.
3. Run database migration tests.
4. Run financial reconciliation tests.
5. Run security checks.
6. Run all 20 theme appearance reviews.
7. Run supported platform builds.
8. Test on real devices.
9. Review logs for sensitive data.
10. Verify backups and restores.
11. Verify every visible action and route.
12. Verify no dummy or disconnected UI remains.
13. Update user-facing help and project documentation.
14. Produce a release-readiness report with evidence.

Release gate:
- No known critical or high-severity defects.
- No financial invariant failures.
- No data-loss defects.
- No dead controls or placeholder feature destinations.
- No unsupported platform claims.
- All required acceptance tests pass.

---

# 9. Required Feature Completion Contract

For each feature, Antigravity must demonstrate this complete chain:

`User action -> UI validation -> Use case -> Domain rules -> Repository contract -> Real data source -> Persistent result -> Updated UI -> Test evidence`

A feature is not complete if any link is missing.

For each screen, document:
- What the user can do.
- Which records it reads.
- Which records it creates or changes.
- Which use cases it calls.
- Which routes it opens.
- Which states it can genuinely encounter.
- How errors are handled.
- Which tests prove it works.

Do not create a state merely because a design mockup expects it. States must correspond to real repository/domain outcomes.

# 10. Test Strategy

## Unit tests
- Money arithmetic.
- Currency precision and rounding.
- Income/expense/transfer classification.
- Account balance rules.
- Investment ROI and valuation rules.
- Loan interest and repayment allocation.
- Shared item allocation.
- Settlement balances.
- Date-range boundaries.
- Report aggregation.
- Audit checks.

## Data tests
- CRUD.
- Constraints and foreign keys.
- Transactions and rollback.
- Migrations.
- Index/query correctness.
- Backup and restore.
- Corruption and invalid import handling.

## Widget tests
- Fixed app bar.
- Bottom navigation.
- FAB and each action.
- Forms and validation.
- Filters.
- Empty/error/offline states.
- Theme changes.
- Accessibility semantics.
- Keyboard and small-screen layout.

## Integration tests
- Create account -> record income -> record expense -> verify balance.
- Transfer between accounts -> verify both balances and no income/expense duplication.
- Add shared purchase -> allocate items -> record partial repayment -> verify outstanding balance.
- Create loan -> record repayment -> verify principal/interest/outstanding.
- Create investment -> add valuation -> verify performance.
- Change currency display -> verify source records remain unchanged.
- Generate report -> reconcile totals.
- Backup -> restore -> verify records.

## Golden and visual tests
- All 20 theme appearances.
- Compact phone layout.
- Wider layout.
- Long labels/localised strings.
- High text scale.
- Keyboard-open form layout.
- Navigation geometry and FAB separation.

---

# 11. Antigravity Work Protocol

Antigravity must work in controlled, verifiable stages.

For each phase:
1. State the exact objective.
2. Inspect the relevant existing files.
3. List the implementation changes.
4. Implement the complete vertical slice.
5. Run relevant tests and builds.
6. Inspect runtime behaviour.
7. Fix root causes, not symptoms.
8. Update architecture and feature documentation.
9. Report files changed, commands run, results and remaining verified blockers.
10. Stop at the phase gate if any required check fails.

Do not begin the next phase while a failed gate remains unresolved.

When a dependency or technical choice is uncertain:
- Inspect current compatibility and platform support.
- Compare realistic alternatives.
- Choose one.
- Record the reason and trade-offs.
- Do not leave multiple competing implementations in the codebase.

When a requirement cannot be delivered on a target platform:
- Explain the exact limitation.
- Implement a truthful supported alternative where possible.
- Do not show a fake working control.
- Do not claim the platform is fully supported.

# 12. Final Acceptance Checklist

## Product
- [ ] Everyday language and user-friendly workflows.
- [ ] Compact, non-bulky interface.
- [ ] Fixed app bar.
- [ ] Fixed seven-position bottom navigation.
- [ ] Central FAB is an action, not a page.
- [ ] Analysis is a primary destination.
- [ ] Home currency converter shows truthful rate provenance.

## Accounts and sharing
- [ ] Accounts includes personal, professional, cash, bank, wallet, credit, investment and loan-related account types as appropriate.
- [ ] Shared Expenses & Settlements is a section inside Accounts.
- [ ] People can be selected per individual item.
- [ ] Multiple purchases can be grouped into periods.
- [ ] Custom/equal/quantity allocation works.
- [ ] Settlements and partial repayments work.
- [ ] No duplicate expense or income counting.

## Architecture and data
- [ ] Flutter/Dart cross-platform foundation.
- [ ] Clean Architecture boundaries.
- [ ] Real persistent database.
- [ ] Versioned migrations.
- [ ] One authoritative financial calculation layer.
- [ ] No production mock repositories or hardcoded financial data.
- [ ] Atomic multi-record operations.

## Functionality
- [ ] Every visible action works.
- [ ] Every route has a real destination.
- [ ] Every form persists data.
- [ ] Every chart uses real calculations.
- [ ] Every report exports real data.
- [ ] Real error/offline/unavailable states.

## Quality
- [ ] Unit, data, widget, integration and architecture tests pass.
- [ ] All 20 theme appearances reviewed.
- [ ] Responsive and accessibility checks pass.
- [ ] Security and backup checks pass.
- [ ] Claimed platforms build and key flows are verified.
- [ ] No critical/high defects or financial invariant failures.

**Final instruction:** Build Smart Money as a complete financial product from its foundations. Never simulate completion. Never disguise missing functionality. Every visible feature must be real, connected, persistent, testable and understandable to an ordinary person.
