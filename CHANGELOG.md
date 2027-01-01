# Changelog

All notable changes to **Mizaniya** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.5.1] - 2027-01-01

### Fixed
- **Windows Release Build (MSVC 14.52+):** Upgraded `local_auth` to `^3.0.0` and added `_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS` in `windows/CMakeLists.txt` so `local_auth_windows` compiles cleanly on GitHub Actions Windows runners.

## [0.5.0] - 2027-01-01

### Added
- **App Lock with PIN & Optional Biometrics (#14):**
  - Added **Security & App Lock** section in Settings to enable/disable a 4-digit or 6-digit PIN, change PIN (with current-PIN verification), toggle device biometric unlock (fingerprint / Face ID with PIN fallback), and configure auto-lock timeout (`Immediately`, `1 minute`, `5 minutes`, `15 minutes`).
  - PINs are hashed with a cryptographic random salt using 10,000-round iterated SHA-256 and stored outside SQLite (never in plaintext and never exported in JSON backups).
  - Added Android `FLAG_SECURE` window protection + lifecycle privacy shield overlay to hide financial content in the OS recent-apps switcher when App Lock is enabled.
- **UI & Privacy Refinements:**
  - Switched privacy mask from dots to asterisks (`*****`), kept a single master eye toggle on Overview affecting Overview, Wallets, Debts, Recurring, and Goals.
  - Upgraded Overview's top global bar to a clean 2-line layout (`Total:` / `Debt:`) so large amounts never clip with ellipsis.
  - Updated Overview monthly chart Y-axis to display exact real decimal values (e.g. `1000.00` instead of `1.0k`).
  - Refined Plan → Debts `Owed to Me` & `I Owe` summary cards with directional icon badges, tinted borders, and stacked multi-currency rows.

## [0.4.0] - 2027-01-01

### Added
- **Privacy Mode (Eye Toggle):** Persistent show/hide eye toggle across Overview (top `Total:` + `Debt:`, wallet balance, Today stats, monthly chart), Wallets & Cards, and Plan → Debts.
- **Monthly Chart Money Y-Axis:** Added a fixed vertical money scale (`0`, mid, max) with horizontal reference grid lines alongside the scrollable daily bars.
- **Transaction Form Upgrades:** Quick Templates switched to a clean dropdown, always-available quantity multiplier (`5x × 50 DA = 250 DA`, saving unit price when saved as a template), full searchable Material icon catalog (`material_icon_catalog.dart`), full category Edit & Delete management, and `"Other Expense"` / `"Other Income"` always kept last.
- **Debt Edit with Impact Confirmation:** Edit any debt and review a calculated impact confirmation (new remaining balance, status transitions, and wallet link changes) before saving.
- **Recurring Edit & Action Confirmations:** Edit any recurring rule and review clear "what will happen" confirmation dialogs for Post Now, Skip, Pause/Resume, and Delete.
- **Cleaner Transaction & Recurring Cards:** Redesigned card layouts with clear 2-row hierarchy, category pills, cadence/auto-post badges, and zero cramped/hidden metadata.

## [0.3.0] - 2027-01-01

### Added
- **Wallet-Linked Debts & Auto-Pay (Schema v4):** When creating a debt (`I owe` or `Owed to me`), optionally record the initial amount directly into/from a wallet (with non-negative balance protection), link a repayment wallet for manual or automatic settlement on the due date, and view full repayment history per debt.
- **Redesigned Debt Repayment Sheet:** Full vs. Partial payment mode toggle, `25%` / `50%` / `75%` quick-pick chips, wallet toggle, date picker, and note.
- **Overview Top Global Total Strip:** Moved the global totals bar above the Overview AppBar and relabeled it `Total:` (separate from `Debt:`) to clearly distinguish global net balance from the currently selected wallet.

## [0.2.1] - 2027-01-01

### Added
- **Signed Android Releases:** Automatic `android/key.properties` keystore loading in `build.gradle.kts` for seamless in-place updates on all future GitHub Releases.
- **Native Android Save to Device:** Added Android Storage Access Framework (`ACTION_CREATE_DOCUMENT`) file saver and Save/Share choice sheet for CSV and JSON backup exports.
- **Daily Overview & Quick Templates:** Default wallet + session-only Overview AppBar switcher, AppBar Balance + separate Debt strip, Today's daily Income/Expense, scrollable day-by-day monthly chart, date-grouped Recent Activity, and Quick Templates with quantity stepper (schema v3).

## [0.1.0] - 2026-12-23

### Added
- **Multi-Platform Foundation:** Cross-platform Flutter shell (Android, iOS, Linux, macOS, Windows) with adaptive mobile `NavigationBar` / desktop `NavigationRail`, desktop keyboard shortcuts (`Ctrl/Cmd+1..5`, `Ctrl/Cmd+N`), vendored `Plus Jakarta Sans` fonts, and Emerald Vault & Obsidian Light/Dark themes.
- **Exact Minor-Unit Money Engine:** Signed 64-bit integer `MoneyAmount` and `CurrencyConfig` presets (`DZD`, `USD`, `EUR`, `GBP`, `MAD`, `TND`, `SAR`, `AED`, `CAD`, `JPY`) with zero floating-point drift.
- **Local Drift SQLite Database:** Normalized 10-table schema with `PRAGMA foreign_keys = ON`, 15 seeded default categories, multi-currency `wallet_balances`, bank-linked cards (`linked_wallet_id`), and idempotent recurring index.
- **Wallets, Linked Cards & Ledger:** Cash, Bank/CCP, Card, and Savings wallets; bank-linked cards (e.g. Edahabia → CCP) sharing live parent balances with zero double-counting; searchable Income/Expense/Transfer ledger with cross-currency transfers and inline category creation.
- **Monthly Budgets & Spending Alerts:** Per-category monthly limits with customizable alert thresholds, month switcher, copy-from-last-month, and live Dashboard alert banners.
- **Recurring Transactions:** Pure end-of-month/leap-year schedule calculator and idempotent auto-post / confirm-on-due engine.
- **Savings Goals & Debts/Loans:** Unified 3-tab Plan hub (`Recurring | Goals | Debts`) with atomic goal contributions and lent/borrowed partial repayments with auto-settlement.
- **Analytics, Settings & Offline Backup:** 6-month Income vs. Expense bar chart, category expense donut chart, RFC 4180 CSV export, and versioned atomic JSON backup & restore.
- **CI & Releases:** GitHub Actions workflows for static analysis, test suite, and multi-platform release packaging (Android APK, Linux, Windows, macOS) with SHA-256 checksums.
