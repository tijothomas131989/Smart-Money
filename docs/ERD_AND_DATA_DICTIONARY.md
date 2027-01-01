# Smart Money — Entity Relationship Diagram & Data Dictionary

## 1. Entity Relationship Diagram

```mermaid
erDiagram
    PEOPLE ||--o{ HOUSEHOLD_MEMBERSHIPS : joins
    HOUSEHOLDS ||--o{ HOUSEHOLD_MEMBERSHIPS : contains
    PEOPLE ||--o{ ACCOUNT_OWNERS : owns
    ACCOUNTS ||--o{ ACCOUNT_OWNERS : owned_by
    HOUSEHOLDS ||--o{ ACCOUNTS : associated_with
    CURRENCIES ||--o{ ACCOUNTS : denominated_in
    ACCOUNTS ||--o{ TRANSACTIONS : source_or_dest
    CATEGORIES ||--o{ TRANSACTIONS : classifies
    TRANSACTIONS ||--o{ PURCHASE_ITEMS : details
    PRODUCTS ||--o{ PURCHASE_ITEMS : referenced_by
    SHARED_EXPENSE_PERIODS ||--o{ SHARED_PURCHASE_BATCHES : groups
    SHARED_PURCHASE_BATCHES ||--o{ SHARED_PURCHASE_ITEMS : contains
    SHARED_PURCHASE_ITEMS ||--o{ SHARED_ITEM_PARTICIPANTS : split_among
    PEOPLE ||--o{ SHARED_ITEM_PARTICIPANTS : shares
    SHARED_PURCHASE_BATCHES ||--o{ SHARED_ALLOCATIONS : computes
    PEOPLE ||--o{ SHARED_ALLOCATIONS : owes_or_paid
    SHARED_EXPENSE_PERIODS ||--o{ SETTLEMENTS : settles
    PEOPLE ||--o{ SETTLEMENTS : payer_payee
    INVESTMENTS ||--o{ INVESTMENT_VALUATIONS : valued_by
    LOANS ||--o{ LOAN_REPAYMENTS : repaid_by
    AUDIT_RUNS ||--o{ AUDIT_FINDINGS : records
```

## 2. Core Table Dictionary (Schema v1)

All monetary quantities are stored as `INTEGER` or `TEXT` exact scaled minor units (`_minor`) alongside `currency_code` and `currency_precision` — **never** floating point. All timestamps are ISO-8601 UTC strings (`TEXT`).

| Table | Purpose | Key Columns & Constraints |
|---|---|---|
| `currencies` | Authoritative ISO currency catalog | `code` PK, `name`, `symbol`, `precision` (0..8), `is_common` |
| `people` | Saved individuals reusable across scopes & sharing | `id` PK, `name`, `initials`, `phone`, `email`, `notes`, `is_active`, `is_self`, `created_at`, `updated_at` |
| `households` | Shared living groups / families | `id` PK, `name`, `description`, `is_active`, `created_at`, `updated_at` |
| `household_memberships` | Historical join/leave tracking (separate from ownership) | `id` PK, `household_id` FK, `person_id` FK, `role`, `joined_at`, `left_at`, `is_active` |
| `accounts` | All financial account types | `id` PK, `name`, `type` (cash/bank/wallet/credit_card/personal/professional/investment_platform/loan/other), `institution`, `currency_code` FK, `opening_balance_minor`, `credit_limit_minor`, `household_id` FK nullable, `status` (active/archived), `notes`, `created_at`, `updated_at` |
| `account_owners` | Explicit ownership join table | `(account_id, person_id)` PK, `ownership_share_bps` (default 10000 = 100%) |
| `categories` | Income, expense, investment & loan categories | `id` PK, `name`, `kind` (income/expense/investment/loan), `icon_key`, `is_system`, `is_archived`, `created_at` |
| `products` | Normalized catalog for Purchase Intelligence | `id` PK, `name`, `default_unit`, `category_id` FK nullable, `created_at` |
| `transactions` | Authoritative ledger of money movement | `id` PK, `type` (income/expense/transfer), `amount_minor`, `currency_code` FK, `occurred_at`, `category_id` FK nullable, `source_account_id` FK nullable, `destination_account_id` FK nullable, `person_id` FK nullable, `household_id` FK nullable, `description`, `notes`, `idempotency_key` UNIQUE nullable, `linked_batch_id` nullable, `linked_loan_repayment_id` nullable, `linked_investment_id` nullable, `linked_settlement_id` nullable, `is_reversed`, `reversed_by_tx_id` nullable, `reversal_reason`, `created_at`, `updated_at` |
| `purchase_items` | Line-item details linked to a single expense transaction | `id` PK, `transaction_id` FK, `product_id` FK nullable, `name`, `quantity_scaled`, `unit`, `unit_price_minor`, `total_minor` |
| `shared_expense_periods` | Settlement cycles (day/week/month/custom) | `id` PK, `name`, `household_id` FK nullable, `currency_code` FK, `start_date`, `end_date`, `status` (open/closed), `closed_at`, `notes`, `created_at`, `updated_at` |
| `shared_purchase_batches` | Single payer's shared purchase grouped into a period | `id` PK, `period_id` FK, `payer_person_id` FK, `payment_account_id` FK, `linked_transaction_id` FK, `currency_code` FK, `total_minor`, `occurred_at`, `description`, `notes`, `status` (active/adjusted/reversed), `created_at`, `updated_at` |
| `shared_purchase_items` | Itemized lines inside a batch | `id` PK, `batch_id` FK, `product_id` FK nullable, `name`, `quantity_scaled`, `unit_price_minor`, `total_minor`, `allocation_method` (equal/custom/quantity/item_specific) |
| `shared_item_participants` | Per-item participants & shares (supports unequal subsets!) | `id` PK, `item_id` FK, `person_id` FK, `quantity_scaled` nullable, `allocated_minor`, `rounding_adjustment_minor` |
| `shared_allocations` | Aggregated batch obligation per person | `id` PK, `batch_id` FK, `person_id` FK, `allocated_minor`, `rounding_adjustment_minor`, `is_payer` |
| `settlements` | Repayments clearing receivables (NOT new income) | `id` PK, `period_id` FK, `batch_id` FK nullable, `from_person_id` FK, `to_person_id` FK, `amount_minor`, `currency_code` FK, `destination_account_id` FK nullable, `linked_transaction_id` FK nullable, `settled_at`, `notes`, `status` (active/reversed) |
| `investments` | Holdings across 5 permanent groupings | `id` PK, `name`, `group_type` (profitable_venture/share_market/crypto/non_profitable/charity), `account_id` FK nullable, `person_id` FK nullable, `household_id` FK nullable, `currency_code` FK, `invested_minor`, `notes`, `status` (active/archived), `created_at`, `updated_at` |
| `investment_valuations` | Timestamped valuation snapshots with provenance | `id` PK, `investment_id` FK, `value_minor`, `valued_at`, `source` (manual/imported/verified), `notes`, `created_at` |
| `loans` | Liabilities with full interest/schedule metadata | `id` PK, `name`, `loan_type` (personal/business/car/house/gold/other), `institution`, `account_id` FK nullable, `person_id` FK nullable, `household_id` FK nullable, `currency_code` FK, `principal_minor`, `annual_rate_bps` (basis points, e.g. 1050 = 10.50%), `method` (reducing_balance/flat_rate/bullet), `accrual_frequency` (monthly/quarterly/annual), `payment_frequency` (monthly/quarterly/annual), `term_months`, `emi_minor`, `start_date`, `end_date`, `next_due_date`, `status` (active/closed/archived), `notes`, `created_at`, `updated_at` |
| `loan_repayments` | Split repayments (P + I + Penalty + Fee) | `id` PK, `loan_id` FK, `payment_account_id` FK nullable, `linked_transaction_id` FK nullable, `paid_at`, `total_minor`, `principal_minor`, `interest_minor`, `penalty_minor`, `fee_minor`, `notes`, `status` (active/reversed) |
| `exchange_rates` | Cached FX rates with full provenance | `(base_currency, quote_currency)` PK, `rate_scaled` (scale 12), `provider`, `fetched_at`, `source_type` (remote/manual) |
| `change_history` | Append-only audit trail for edits/reversals/period close | `id` PK, `entity_type`, `entity_id`, `action`, `summary`, `occurred_at` |
| `audit_runs` | Persisted read-only financial audit runs | `id` PK, `ran_at`, `overall_status`, `pass_count`, `warning_count`, `fail_count`, `unavailable_count`, `duration_ms` |
| `audit_findings` | Individual evidence-backed check results | `id` PK, `run_id` FK, `check_key`, `check_name`, `status`, `summary`, `evidence_json` |
| `backup_records` | Backup/restore operation history | `id` PK, `operation` (backup/restore), `file_name`, `schema_version`, `checksum_sha256`, `encrypted`, `status` (success/failed), `error_message`, `created_at` |
| `incident_logs` | Redacted runtime/diagnostic incident log | `id` PK, `severity`, `area`, `message`, `likely_cause`, `resolution_hint`, `is_resolved`, `occurred_at` |
| `app_preferences` | Key-value persistent app configuration | `key` PK, `value`, `updated_at` |

## 3. Domain Glossary
- **Money received** = Income transaction (increases account balance, counts in income analysis).
- **Money spent** = Expense transaction (decreases account balance, counts in expense analysis).
- **Move between accounts** = Transfer (reduces source, increases destination; excluded from income & expense).
- **They owe you** = Receivable from shared purchase allocations unpaid by other participants.
- **You owe** = Payable to a payer for your unpaid shared purchase share (or loan liability).
- **Settlement** = Repayment clearing a receivable/payable; never counted as new income or duplicate expense.
