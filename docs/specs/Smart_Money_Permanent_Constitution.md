# Smart Money
## Permanent Product, Engineering, Compact UI, Security & Verification Constitution

**Document type:** Permanent non-negotiable project rulebook  
**Product:** Smart Money | Premium Personal Wealth Management  
**Slogan:** Take control of your money, secure your future.  
**Technology:** Flutter + Dart, Clean Architecture, cross-platform  
**Status:** Permanent baseline for every feature, screen, refactor, build and release

---

# 1. Supreme Rules

These rules apply to the entire Smart Money application and all future development.

1. **One source of truth.** Financial calculations, balances, transaction records, currency conversion rules, theme tokens, navigation state and repositories must have one authoritative implementation. Never create parallel calculation engines or shadow databases.
2. **Correctness before features.** If a financial calculation, data-integrity check, security check, build or critical navigation flow fails, stop adding features. Fix the root cause, verify it and rerun the relevant checks.
3. **No cosmetic patches over foundation defects.** Fix shared layout defects in shared components, theme defects in the theme system, and financial defects in the domain/use-case layer. Do not patch every screen separately.
4. **A successful compilation is not completion.** A feature is complete only after relevant tests, static analysis, accessibility checks, responsive-layout checks, data-integrity checks and real-device runtime verification pass.
5. **Preserve existing working functionality.** Before changing code, inspect the existing implementation and dependencies. Do not delete, replace or rewrite working modules merely to make a new feature easier.
6. **No fabricated financial information.** Never invent balances, exchange rates, transaction history, audit results, payment status or investment performance. Clearly label estimates, cached data and unavailable values.
7. **Compact by default.** Every screen must show the most useful information with the least visual bulk. Avoid oversized cards, oversized headings, unnecessary illustrations, excessive spacing, decorative panels and repeated labels.
8. **Clear financial meaning.** Every amount must have an identifiable currency and financial meaning. Distinguish cash, assets, liabilities, income, expenses, transfers, amounts owed and amounts receivable.

# 2. Flutter and Clean Architecture

## 2.1 Required technology direction

- Build the application with **Flutter and Dart**.
- Use a genuine **Clean Architecture** structure with clear dependency direction.
- Keep the core business rules independent of Flutter widgets and platform-specific UI code.
- Design for cross-platform use from the beginning, including Android, iOS, web and desktop where supported.
- Use platform capabilities through isolated adapters, not direct platform calls scattered throughout features.
- Prefer stable, maintained packages. Record why a dependency is needed and avoid unnecessary package duplication.

## 2.2 Architecture layers

Use the following logical layers. Exact folder names may vary, but responsibilities must not be mixed.

### Presentation
- Flutter pages, reusable widgets and navigation.
- State management and UI state.
- Form validation for presentation-level feedback.
- Loading, empty, error, success and offline states.
- No direct database queries or financial calculation logic in widgets.

### Domain
- Entities, value objects and business rules.
- Repository contracts.
- Use cases for transactions, accounts, transfers, investments, loans, analysis, shared purchases and settlements.
- Financial calculation and validation rules.
- No dependency on Flutter, database implementations or external services.

### Data
- Repository implementations.
- Local database models, mapping and migrations.
- Remote data sources where required.
- Currency-rate data sources and cache.
- Serialization, import/export and backup implementation.
- Data-source error handling.

### Core / Shared
- Design system and theme tokens.
- Navigation foundations.
- Database and security foundations.
- Common error/result types, logging and diagnostics.
- Date, number and currency formatting utilities.
- Reusable UI components.

## 2.3 Feature organisation

Organise by business feature, with presentation/domain/data responsibilities inside each feature where practical. Avoid a giant folder containing unrelated files. Avoid circular dependencies.

Suggested feature boundaries:
- dashboard
- transactions
- accounts
- wealth
- analysis
- people
- households
- shared_purchases
- categories
- currency
- reports
- audit
- notifications
- settings
- backup_restore

## 2.4 State and asynchronous work

- Select one consistent state-management approach and use it across the project.
- Keep widgets small and focused.
- Use immutable UI state where practical.
- Do not perform database, file, network or heavy calculation work synchronously during widget build.
- Cancel or safely ignore obsolete asynchronous requests.
- Preserve form state and navigation state through ordinary rebuilds and supported window resizing.
- Represent loading, empty, error, offline and stale-data states explicitly.

# 3. Compact UI Constitution

## 3.1 Compact visual language

The app must feel premium, precise and calm, not bulky.

- Prefer compact rows, dense lists, small summary tiles and clear section headers.
- Use cards only when they provide meaningful grouping or hierarchy.
- Do not wrap every row or number in its own card.
- Avoid large empty spaces and oversized top padding.
- Use consistent, restrained spacing tokens.
- Use concise labels and familiar icons with accessible tooltips/semantics.
- Show secondary information on demand through details, expansion or a bottom sheet.
- Avoid repeated page titles: the app-bar title is the page title.
- Avoid unnecessary animation. Motion must be short, purposeful and respect reduced-motion settings.
- Keep primary actions easy to reach without covering content.

## 3.2 Compact component rules

- Summary metrics: compact horizontal or grid layouts, with clear labels and values.
- Lists: one-line or two-line rows where possible; show the key amount and status without visual clutter.
- Filters: compact chips or a single filter control that opens a bottom sheet.
- Forms: grouped fields, sensible defaults, progressive disclosure for advanced fields.
- Tables: use responsive tables or aligned key-value rows; never force horizontal overflow on phones.
- Charts: show only when they communicate a useful trend. Provide the exact figures and period in an accessible detail view.
- Empty states: short explanation and one relevant action, not a large illustration.
- Dialogs: short, focused and appropriately sized.
- Do not make every section permanently expanded. Use progressive disclosure for less-used details.

## 3.3 Alignment and accessibility

- Use consistent alignment within a component and across sibling components.
- Center-align concise page headings, key summary figures and compact metric groups where this improves scanning.
- Use start alignment for paragraphs, forms, transaction descriptions and data-heavy rows where reading and comparison require it.
- Respect right-to-left languages using directional start/end alignment.
- Meet accessible contrast requirements. Never communicate financial status using colour alone; include text, icon or shape.
- Support system text scaling without clipping or hiding financial values.
- Touch targets must remain usable even when the visual control is compact.

# 4. Global Theme Engine

## 4.1 Centralised theme authority

Create one global theme system. Every page, dialog, sheet, navigation item, chart, FAB and reusable component must use its semantic tokens.

- No screen-local colour palettes.
- No scattered hard-coded colours.
- Theme changes must not change financial data or business logic.
- Theme selection must persist across app restarts.
- Theme switching must not reset navigation, forms or scroll positions unnecessarily.

## 4.2 Theme families and modes

Use **10 distinct theme families**, each with **Light and Dark** modes, producing **20 appearances**:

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

Light mode must be genuinely light and family-tinted. Dark mode must retain the identity of its family and must not collapse into generic black or grey. Provide one Light/Dark mode control, not multiple competing dark-mode systems.

## 4.3 Gradients and semantic tokens

- Major backgrounds, app bar, navigation panel, primary action/FAB and selected highlight surfaces use a visible three-stop gradient.
- Use one consistent gradient direction throughout the app.
- Do not force gradients onto small inputs, dense tables, tiny badges or controls where they reduce clarity.
- Centralise tokens for background, surface, cards, text, icons, navigation, FAB, controls, borders, dividers, charts and semantic status colours.
- Ensure readable text and icons on all 20 appearances.
- Financial chart colours must remain distinguishable and must not conflict with income/expense/status meanings.
- Do not use a theme accent as the only indicator of profit, loss, warning or error.

## 4.4 Theme verification

Before a major release, inspect all 20 appearances. Verify family distinction, light/dark identity, contrast, gradient visibility, charts, navigation, FAB, dialogs, forms and data tables.

# 5. Permanent Navigation and App Chrome

## 5.1 Fixed app bar

Provide one shared, fixed app bar across the main application.

- It remains in place while page content scrolls.
- It displays the current page title exactly once.
- It may include contextual actions such as search, notifications, profile/scope selection or overflow, depending on the page.
- Keep its height and contents compact and consistent.
- Do not place a second duplicate page title immediately below it.
- Use theme tokens for its surface, icons, text and selected states.

## 5.2 Fixed bottom navigation

The primary mobile navigation has these seven fixed positions:

| Position | Destination / action |
|---|---|
| 1 | Home |
| 2 | Transactions |
| 3 | Accounts |
| 4 | **Central FAB** |
| 5 | Wealth |
| 6 | Analysis |
| 7 | Settings |

The FAB is the central primary action, not a page destination.

- Keep the bottom navigation fixed and visible on the primary app pages.
- The app bar and bottom navigation must not scroll away with page content.
- Use fixed, predictable navigation slots. Labels must not collide or shift the FAB.
- On narrow screens or long translations, use measured compact labels or icon-only presentation with accessible labels/tooltips. Never allow overlapping navigation items.
- Respect device safe areas and system insets.
- On wider screens, preserve the same destinations and information architecture. The layout may adapt, but the persistent navigation model must remain recognisable and usable.
- Secondary pages open within the same app shell and retain a clear back path.
- Do not hide the bottom navigation behind ordinary content or modal states where it should remain available. A full-screen task flow may temporarily suppress it only when this is necessary and documented.

## 5.3 Central FAB behaviour

The central FAB is the universal **Add** action. Tapping it opens a compact, clearly labelled action menu or bottom sheet.

Required actions:
1. Add Expense
2. Add Income
3. Transfer Between Accounts
4. Add Purchase / Items
5. Add Shared Purchase
6. Add Investment
7. Add Loan
8. Record Loan Repayment

Rules:
- Show the most common actions first.
- Do not show a huge full-screen menu.
- Use clear icons and text labels.
- Close the menu safely after selection, outside tap or back action.
- Do not persist an expanded FAB/menu state across app recreation.
- Opening an add form must preserve the user's existing navigation context.
- Form submission must prevent accidental duplicate records.
- Ask for only the fields required for the selected action, with advanced fields available when needed.

# 6. Home Page

The Home page is a concise financial overview, not a page containing every feature.

## 6.1 Header and scope

- Show the current profile/person or household scope.
- Allow changing scope without losing the current reporting context unexpectedly.
- Display the reporting currency clearly.
- Show notifications or other small contextual actions in the fixed app bar.

## 6.2 Current-value currency converter

The Home page must include a compact currency converter showing current conversion values.

Required behaviour:
- Choose a source currency and target currency.
- Enter an amount and show the converted value.
- Provide a quick swap-currencies action.
- Display the rate, rate timestamp, source/provider and whether the rate is live, cached or unavailable.
- Support the currencies used by the app, including EUR, USD, INR, GBP, AED, SAR, SGD, AUD, CAD, JPY, ZAR, MYR and BRL, with extensibility for additional ISO currencies.
- Cache the most recent valid rate for offline viewing, but label it as cached and show its timestamp.
- Never describe a cached rate as live.
- If no usable rate is available, show a clear unavailable state rather than inventing a value.
- The converter is an informational utility. It must not silently rewrite account balances, transaction values, investment values or historical reports.
- Financial reports that convert amounts must store or identify the rate, date/time, source and reporting currency used.

## 6.3 Home overview sections

Keep these sections compact and prioritise the most useful:
- Net worth summary: assets, liabilities and net worth.
- Cash flow: income, expenses and net flow for the selected period.
- Account balance snapshot.
- Investment snapshot.
- Loan/liability snapshot.
- Spending/category snapshot.
- Recent transactions.
- Short financial insights based on verified data.

Budgets, savings goals and recurring-payment summaries may be added as optional modules, but must not be presented as historically established features unless implemented and verified.

# 7. Transactions

Provide a unified transaction register with compact filters.

Transaction types:
- Income
- Expense
- Transfer

Core fields:
- Transaction ID
- Date and time
- Type
- Amount and currency
- Category
- Source/destination account as applicable
- Person and household scope
- Description/notes
- Related product or shared-purchase reference where applicable
- Creation/update metadata

Required functions:
- Search, filter, sort and date-range selection.
- Filter by type, account, category, person, household and currency.
- View transaction details and related records.
- Edit, reverse or delete only with appropriate safeguards and audit history.
- Export filtered transaction data.
- Prevent transfers between owned accounts from being counted as income or expenses.
- Prevent the same purchase from being counted twice when it is linked to product details or a shared-purchase batch.

# 8. Accounts

The Accounts page manages money locations and account ledgers.

## 8.1 Account types

Support cash, bank, digital wallet, payment platform, credit card, investment platform and other clearly defined account types.

Account details should include:
- Name and account type
- Institution/platform where relevant
- Owner/person and household association
- Currency
- Opening balance and current calculated balance
- Status
- Transaction ledger
- Transfer history
- Reconciliation information where supported

## 8.2 Shared Expenses & Settlements

Add a dedicated section in Accounts named **Shared Expenses & Settlements**.

Purpose: record purchases paid by one person but shared by two or more saved people, such as groceries, household supplies, food, utilities or other group purchases among flatmates/bachelors.

### Workflow

1. The user taps the central FAB and chooses **Add Shared Purchase**.
2. The user enters the purchase date, payer, payment account, currency and optional description.
3. The user adds one or more items. Each item has a name, quantity, unit price and total.
4. For each item, the user selects the people sharing that item from the saved People list.
5. The user may select different participants for different items. Do not assume every person shares every item.
6. The user chooses the allocation method:
   - Equal split among selected participants.
   - Custom amount per participant.
   - Quantity-based allocation where appropriate.
   - Item-specific allocation.
7. The app calculates each participant's share and shows a clear preview before saving.
8. The user confirms the batch. The purchase and its allocation records are saved together as one logical batch.

### Grouping by time period

- Multiple purchases can be added over a chosen period, such as a day, week, month or custom date range.
- Group them into a **Shared Expense Period** or settlement cycle.
- A period may contain many purchase batches and many individual items.
- The user can review the period total, itemised purchases, each participant's share, amounts already paid and remaining amounts owed.
- Allow a period to be closed/settled without deleting its history.
- A new period must not silently merge with an old period.

### Shared purchase record

Each batch should retain:
- Batch ID and period ID
- Purchase date/time
- Payer
- Payment account
- Currency
- Item list
- Participants for each item
- Allocation method and calculated share
- Total paid
- Amount owed by each participant
- Settlement status
- Linked financial transaction
- Notes and change history

### Settlement view

For each person show:
- Their allocated share
- Amount they have paid back
- Remaining amount they owe
- Amount the payer is due to receive
- Settlement status: unpaid, partially settled or settled

Allow recording a settlement payment and linking it to a transaction. Keep a traceable history of adjustments and settlements.

### Accounting integrity rules

- The original payer's purchase is recorded as one actual cash/account outflow.
- Participant shares are claims/settlement balances, not additional copies of the original purchase expense.
- Do not multiply the expense by the number of participants.
- Do not count repayments received from participants as new income. Treat them as settlement of an amount receivable.
- If a participant pays the shop directly, record the actual payer and allocate shares accordingly.
- All calculations must reconcile: item totals = batch total; participant allocations = allocated total; settled + outstanding = amount owed, subject to explicitly recorded rounding adjustments.
- Never assume a household member owns an account or owes a share merely because they belong to the same household.
- Support currency-specific rounding and show any residual cent allocation transparently.

### Compact Accounts presentation

Show a compact summary:
- Total shared spending in selected period
- Total receivable
- Total payable, if applicable
- Unsettled amount
- Number of open periods

Below it, show period rows. Opening a period reveals batches; opening a batch reveals item and participant breakdown. Avoid showing every item on the main Accounts page.

# 9. People and Households

Maintain saved People records so they can be reused in shared purchases and financial scopes.

People:
- Name and optional display image/initials
- Optional contact details
- Active/inactive status
- Associated accounts and transactions where authorised
- Shared-purchase participation and settlement ledger

Households / shared living groups:
- Name
- Associated people
- Relevant shared accounts or expenses
- Historical membership where required

Important:
- Person ownership and household membership are separate relationships.
- A person joining a household does not automatically become owner of another person's account, asset or loan.
- Removing a person from an active group must not erase historical purchase allocations or settlement records.
- Apply access controls to personal financial information.

# 10. Wealth

Wealth is for managing investments, assets and liabilities, not for recording ordinary daily purchases.

## 10.1 Investments

Preserve supported investment groupings:
- Profitable Venture
- Share Market
- Crypto / Bitcoin
- Non-Profitable / Other
- Charity / Donation

Show invested amount, current value, gain/loss, ROI, allocation and valuation date where data is available.

ROI:
`((Current Value - Invested Amount) / Invested Amount) × 100`

Rules:
- Distinguish invested principal from current valuation.
- Do not treat current investment value as available cash.
- Clearly identify manual valuations, imported values and stale valuations.
- Do not imply a valuation is real-time unless a verified source provides it.

## 10.2 Loans and liabilities

Support personal, business, car, house and gold loans, plus extensible loan types.

Store relevant terms including principal, currency, interest rate, rate basis, accrual frequency, compounding, dates, payment frequency, EMI, status and institution.

Support documented methods:
- Reducing balance
- Flat rate
- Bullet loan

Track principal remaining, principal paid, interest, penalties, fees, payments, next due date and estimated closing date.

Outstanding balance:
`Remaining Principal + Outstanding Interest + Outstanding Penalties + Outstanding Fees`

Every repayment must be allocated correctly between principal, interest, penalty and fee. A repayment must not automatically be treated as principal reduction in full.

# 11. Analysis Page

**Analysis is a primary bottom-navigation destination.** It is not merely a report export screen.

Keep the page focused on understanding financial behaviour and trends.

Suggested compact sections:
1. Overview: income, expenses, net cash flow and net worth trend.
2. Cash flow: inflow/outflow over selected periods.
3. Spending: category distribution, largest categories and changes.
4. Accounts: balance movement and account-level comparisons.
5. Products: purchase frequency, quantity, average price and spending trends.
6. Shared expenses: each person's share, receivables, repayments and unsettled totals.
7. Investments: allocation, invested amount, current value and performance.
8. Loans: outstanding principal, interest, repayment progress and payment schedule.
9. People / household: financial summaries by selected scope.
10. Currency: currency exposure and conversions where rates and source data are available.

Analysis rules:
- Every chart must have a clear period, currency and scope.
- Provide exact figures behind charts.
- Do not combine currencies without an explicit conversion basis.
- Show comparison periods consistently.
- Distinguish actual data from estimates and projections.
- Avoid decorative charts that do not answer a financial question.
- Filters for date, person, household, account, category and currency should be consistent.
- Analysis must use the same authoritative domain calculations as Home and Reports.

# 12. Reports and Financial Statements

Support professional reports based on verified records:
- Transaction History
- Category Report
- Product Purchase Intelligence
- Shared Expense and Settlement Report
- Investment Report
- Loan Report
- Complete Financial Statement
- Individual Financial Profile
- Household Financial Profile
- Financial Audit Report
- Custom Report

Reports should identify:
- Report name and ID
- Selected period
- Person/household scope
- Currency and conversion basis
- Generated date/time
- Included filters
- Financial summaries
- Detailed records
- Verification/limitations where relevant

PDF and other exports must be readable, compact and professionally branded. Signature or approval fields must never imply an independent audit occurred when it did not.

# 13. Financial Integrity and Audit

Create one authoritative financial calculation and audit foundation.

Required checks include:
1. Principal equation
2. Outstanding balance
3. Next due date
4. Negative balance
5. Interest sanity
6. Ledger integrity
7. Database versus transaction replay
8. Currency integrity
9. Shared-purchase allocation integrity
10. Settlement integrity
11. Duplicate transaction detection
12. Transfer classification integrity

Statuses:
- PASS
- WARNING
- FAIL
- UNAVAILABLE

Audit rules:
- Reconstruct balances from source transactions where possible and compare with stored balances.
- Keep the evidence and reason for each result.
- Separate current live checks from historical incidents.
- Never display a fabricated health score or fake successful audit.
- A missing record or insufficient history must be reported as unknown/unverified, not silently passed.
- Audit operations must not mutate financial records.
- Run heavy checks asynchronously and do not block the UI.

# 14. Currency and Financial Calculation Rules

- Every monetary amount must carry a currency.
- Never add unlike currencies directly.
- A converted value must retain the source amount, source currency, target currency, rate, rate timestamp and rate source.
- Historical reports must use a defined historical or explicitly selected conversion basis, not silently use today's rate.
- Use decimal-safe financial arithmetic or integer minor units. Do not rely on binary floating-point for authoritative money calculations.
- Define rounding rules centrally and apply them consistently.
- Keep calculation precision separate from display precision.
- Show negative values, zero values and unavailable values distinctly.
- Never silently round away a shared-expense remainder.

# 15. Security, Privacy and Backup

Financial information is sensitive. Security must be designed into the architecture, not added at the end.

- Protect local financial data at rest using an appropriately maintained encrypted database solution.
- Store encryption secrets using platform secure storage/keystore facilities.
- Never store passwords, PINs, API keys or encryption secrets in source code, logs, plain preferences or exported diagnostics.
- Use secure authentication and optional app lock/biometric protection where supported.
- Apply least-privilege access to personal, household and shared records.
- Do not expose one person's private records to another person merely because they share a household.
- Mask sensitive values in logs, crash reports and diagnostic exports.
- Validate imported files and treat imported content as untrusted.
- Backups must be encrypted, versioned and integrity-checked.
- Restore must validate a backup before replacing current data.
- Provide a clear backup/restore history and explain failures.
- Network traffic must use secure transport. Do not permit cleartext communication for sensitive data.
- Ask for explicit confirmation before destructive actions, external sharing or data export.

# 16. Diagnostics and Runtime Stability

Provide a Diagnostics / App Health area under Settings.

It should report real measurements only, including:
- App version and build
- Database access and integrity
- Migration status
- Storage availability
- Backup status
- Failed background jobs
- Currency-rate source/cache status
- Financial audit status
- Recent application errors
- Platform capability status

Separate:
- **Current Health:** latest measured state.
- **Incident History:** verified previous incidents and their resolution status.

Each issue should show severity, what happened, affected area, likely cause when known, current status and how to verify the fix.

Diagnostics must:
- Run expensive checks off the UI thread.
- Isolate failures so one failed check does not crash the diagnostics page.
- Avoid exposing personal financial values or secrets in exported logs.
- Never claim the app is healthy without running the relevant checks.

# 17. Performance and Cross-Platform Behaviour

- Avoid unnecessary rebuilds and expensive work inside widget build methods.
- Use lazy lists for long transaction and purchase histories.
- Paginate or incrementally load large datasets.
- Cache carefully and invalidate cache when source records change.
- Keep charts and animations efficient on lower-powered devices.
- Handle network loss, slow connections and unavailable providers gracefully.
- Support keyboard, pointer, touch and accessibility navigation where the platform requires them.
- Adapt layout to available width without creating a separate, inconsistent app for each platform.
- Test phones, tablets, desktop-sized windows and web layouts where supported.
- Preserve the fixed app bar and recognisable navigation structure while adapting content density.
- Never allow keyboard, system insets, bottom sheets or navigation chrome to hide critical form actions or financial values.

# 18. Mandatory Testing and Release Gates

A build or feature must not be marked complete until applicable checks pass.

## A. Architecture and code quality
- Clean Architecture dependency direction is respected.
- No presentation-to-database shortcuts.
- No circular feature dependencies.
- Static analysis and formatting pass.
- No unexplained warnings or dead code in changed areas.

## B. Financial correctness
- Unit tests cover money arithmetic, rounding, transfers, interest, loan repayment, currency conversion and shared allocations.
- Shared item totals reconcile with batch totals.
- Participant shares reconcile with allocated totals.
- Settlements reconcile with outstanding amounts.
- Transfers are not counted as income or expenses.
- Repayments are correctly allocated.
- Different currencies are never silently combined.

## C. UI and navigation
- Fixed app bar remains stable.
- Seven bottom positions remain correctly ordered.
- Central FAB opens and dismisses correctly.
- No label collision or FAB overlap on narrow screens or long translations.
- Content scrolls independently of fixed chrome.
- Forms remain usable with the keyboard open.
- No clipping at supported text scales.
- All 20 theme appearances are inspected.

## D. Data and security
- Database migration and rollback/recovery paths are tested.
- Backup integrity and restore are tested.
- Sensitive information is absent from logs and diagnostics.
- Access boundaries between people and households are tested.
- Destructive actions require appropriate confirmation.

## E. Runtime
- No startup blocking I/O.
- No crashes, freezes, ANRs or stuck overlays in tested flows.
- Background tasks recover safely from interruption.
- Offline and stale-data states are truthful.
- Test on real supported devices and platform targets, not compilation alone.

---

# 19. Final Permanent Product Rules

1. Smart Money is a financial management application, not a decorative dashboard.
2. The UI must remain compact, clear, consistent and fast.
3. The fixed app bar and seven-position bottom navigation are core app chrome.
4. The central FAB is the universal create/add entry point.
5. Analysis is a first-class bottom-navigation destination.
6. Home includes a current-value currency converter with truthful rate status and timestamp.
7. Shared purchases must support item-level participant selection, saved People records, period grouping and settlement tracking.
8. Shared expenses must reconcile without duplicating the original payer's expense.
9. All financial pages must use one authoritative calculation engine.
10. All features must follow Flutter Clean Architecture and cross-platform design principles.
11. No feature is complete until it is tested, verified and documented.
12. Never trade financial correctness, privacy or data integrity for visual convenience or development speed.

**End of Smart Money Permanent Constitution.**
