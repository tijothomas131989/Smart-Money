# Smart Money — Project Inventory (Phase 0)

**Date:** 2027-01-01  
**Repository:** `https://github.com/tijothomas131989/Smart-Money` (public)  
**Product:** Smart Money | Premium Personal Wealth Management  
**Slogan:** Take control of your money, secure your future.  

## 1. Environment & Toolchain Baseline

| Component | Version / Status |
|---|---|
| Flutter SDK | `3.50.0` (channel `stable`, framework revision `ab2912035e`) |
| Dart SDK | `3.14.0` |
| DevTools | `2.61.0` |
| OpenJDK | `21.0.13.0.3` |
| Android SDK | Platforms `android-34`, `android-35`, `android-36`; Build-tools `33.0.2`, `34.0.0`, `35.0.0`; licenses accepted |
| Web / Chrome | Google Chrome `158.0.8127.36` |
| Linux Desktop | Clang 18, CMake 3.28, Ninja 1.11 (GTK 3.0 dev libraries absent in VM — Linux build not claimed as verified until installed) |
| Android Package / Application ID | `com.tijothomas.smart_money` |
| App Version | `1.0.0+1` |

## 2. Initial Repository State

The GitHub repository was **empty** (no branches, no commits, no legacy code to migrate). Therefore:
- There is no legacy database schema to migrate.
- There are no existing screens, mocks, or conflicting calculation engines to remove.
- We scaffold a clean greenfield Flutter Clean Architecture project using the attached authoritative documents:
  - `docs/specs/Smart_Money_Permanent_Constitution.md`
  - `docs/specs/Smart_Money_App_Concept_and_Vision.md`
  - `docs/specs/Smart_Money_Antigravity_Master_Development_Plan.md`
- Brand asset copied to `assets/branding/smart_money_logo.jpg` (navy leather wallet, golden S + growth arrow, global currency coins ₹, $, €, £, ¥, د.إ, ₹500 notes, cards, upward bar chart).

## 3. Target Platform Support Matrix

| Target | Scaffolded | Built & Verified Status | Notes |
|---|---|---|---|
| Android (Play Store APK / AAB) | Yes | Verified via Gradle + CI | Primary target; SQLite, Keystore (`flutter_secure_storage`), `local_auth`, PDF/share, live HTTPS rates |
| Web | Yes | Scaffolded | No native biometric lock or local SQLite file encryption claimed; see `ARCHITECTURE_DECISIONS.md` |
| iOS | Yes | Scaffolded (macOS runner required for IPA build) | Not claimed as built/verified in Linux VM |
| Linux / Windows / macOS | Yes | Scaffolded | Desktop builds require native toolchains; SQLite FFI supported for desktop/tests |

## 4. Conflicts / Decisions Resolved

1. **Database Encryption:** We use SQLite (`sqflite` on mobile, `sqflite_common_ffi` on tests/desktop) with explicit per-platform protection documentation, plus `flutter_secure_storage` for cryptographic secrets (app lock salt/hash & backup encryption key derivation), and **AES-256-GCM + PBKDF2-HMAC-SHA256** encrypted versioned backups. If native SQLCipher (`sqflite_sqlcipher`) is incompatible with Flutter 3.50/AGP, we truthfully report storage protection status in Diagnostics rather than falsely claiming transparent database-level encryption.
2. **Numeric Precision:** Authoritative monetary values **never** use binary `double`. All money values use `BigInt` scaled minor units (`Money`) with explicit ISO currency precision (0/2/3/8 decimals), and rates/quantities/interest use exact `BigInt`-backed `ScaledDecimal` (scale 12).
3. **No Dummy Data Policy:** Production startup opens an **empty, real SQLite database** (with only the immutable standard ISO currency catalog and default base categories seeded as system metadata — zero fake balances, zero fake transactions, zero fake exchange rates, zero fake audit scores).
4. **Live Currency Rates:** Uses `https://open.er-api.com/v6/latest/{base}` over HTTPS with `https://api.frankfurter.dev/v1/latest` fallback. Rates are cached in SQLite with exact `fetched_at`, `provider`, and `status` (`LIVE`, `CACHED`, `STALE`, `UNAVAILABLE`). When offline with no cached rate, UI explicitly displays `Unavailable`.
5. **Material 3 / Flutter 3.50:** Uses `package:flutter/material.dart` (compatible with `go_router`, `fl_chart`, `flutter_riverpod`, and Flutter 3.50) wrapped strictly by the centralized Smart Money Global Theme Engine.
