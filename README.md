# Smart Money

**Premium Personal Wealth Management**  
*Take control of your money, secure your future.*

Built with **Flutter 3.50.0 / Dart 3.14.0**, **Clean Architecture**, **Riverpod**, **GoRouter**, and **SQLite** with decimal-safe `BigInt` financial arithmetic.

## Key Capabilities
- **Authoritative Financial Engine** (`lib/core/finance/financial_engine.dart`) — zero binary floating-point math for stored balances, ledger replay, loans, investments, or shared splits.
- **20 Distinct Theme Appearances** — 10 theme families (Pure Violet, Ivory Indigo, Emerald Forest, Royal Sapphire, Imperial Gold, Crimson Ruby, Arctic Cyan, Volcanic Sunset, Orchid Magenta, Botanical Citrus) × Light and Dark modes using consistent 3-stop gradients.
- **Fixed App Shell** — Fixed gradient app bar + exact 7-position bottom navigation (`Home | Transactions | Accounts | [Central FAB] | Wealth | Analysis | Settings`) where the central FAB launches 8 real end-to-end forms.
- **Shared Expenses & Settlements (inside Accounts)** — Multi-item shared purchase batches, per-item participant selection from saved People, equal/custom/quantity/item-specific allocation with transparent rounding residual tracking, period cycles, partial/full settlements (never counted as income), atomic SQLite commits.
- **Live Currency Converter** — Home widget + full ISO currency matrix via HTTPS (`open.er-api.com` / `api.frankfurter.dev` fallback), truthfully labelled `LIVE`, `CACHED`, `STALE`, or `UNAVAILABLE`.
- **Wealth (Investments & Loans)** — 5 permanent investment groupings with ROI & valuation provenance; personal/business/car/house/gold/other loans supporting reducing balance, flat rate, and bullet schedules with exact Principal + Interest + Penalty + Fee repayment splits.
- **Analysis (10 sections) & Reports (11 PDF/CSV exports)** — Real `fl_chart` visualizations and printable/shareable PDF statements generated strictly from persisted records.
- **Financial Audit (12 Read-Only Checks)** — `PASS` / `WARNING` / `FAIL` / `UNAVAILABLE` with traceable evidence; never mutates data or fabricates scores.
- **Security, Encrypted Backup & Diagnostics** — Android Keystore-backed PIN/biometric app lock, AES-256-GCM + PBKDF2-HMAC-SHA256 encrypted versioned backups with SHA-256 integrity checks, redacted logs, Current Health vs Incident History diagnostics.
- **Official Transparent App Icon** — `assets/branding/smart_money_logo.png` (pure RGBA transparent background everywhere).

## Documentation
- [Project Inventory](docs/PROJECT_INVENTORY.md)
- [Architecture Decision Records](docs/ARCHITECTURE_DECISIONS.md)
- [Feature Acceptance Matrix](docs/FEATURE_ACCEPTANCE_MATRIX.md)
- [ERD & Data Dictionary](docs/ERD_AND_DATA_DICTIONARY.md)
- [Google Play Store Release Guide](docs/PLAY_STORE_RELEASE.md)
- [Release Readiness Report](docs/RELEASE_READINESS_REPORT.md)
- [Privacy Policy](docs/PRIVACY_POLICY.md)

## Verification Commands
```bash
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze --fatal-infos
flutter test --reporter expanded
flutter build appbundle --release
flutter build apk --release
```
