# Mizaniya

**Master your money — completely offline, free, and open source.**

Mizaniya is a free, open-source, 100% offline personal finance application built with Flutter for mobile and desktop (**Android, iOS, Linux, macOS, Windows**). No accounts, no bank scraping, no ads, and no telemetry — every wallet, transaction, budget, goal, and debt stays locally on your device.

---

## Features

- **Multi-Currency Wallets & Accounts:** Manage Cash, Bank/CCP, Card, and Savings wallets. Any account can hold balances in one or multiple currencies (e.g. `DZD`, `EUR`, `USD`, `GBP`, `MAD`, `TND`, `SAR`, `AED`, `CAD`, `JPY`) with totals displayed cleanly per currency.
- **Bank-Linked Cards (e.g. CCP + Edahabia):** Link a debit card directly to a parent bank account so it mirrors the bank's live balance automatically. Payments logged on the card debit the parent bank account while preserving card-level attribution — with **zero double-counting** in net worth.
- **Fast Ledger & Atomic Transfers:** Log Income, Expense, and Transfers (same-currency or cross-currency), create custom categories inline, and filter by search query, type, or wallet/card.
- **Monthly Budgets & Spending Alerts:** Set monthly limits per category and currency with customizable warning thresholds (`50%`–`100%`), month-to-month navigation, one-tap copy from last month, and live alert banners on the Overview dashboard.
- **Recurring Transactions:** Automate salary, rent, utilities, and subscriptions with end-of-month/leap-year clamping, idempotent auto-posting on launch (zero duplicates), and manual confirm-on-due workflows.
- **Savings Goals & Debts/Loans:** Track savings targets with atomic contributions and manage money lent or borrowed (`Owed to Me` vs. `I Owe`) with partial/full repayments and auto-settlement.
- **Offline Analytics & Backup:** 6-month Income vs. Expense bar chart, monthly category donut chart, savings rate, RFC 4180 CSV transaction export, and versioned atomic JSON full-database backup & restore.
- **Desktop Keyboard Shortcuts:** `Ctrl/Cmd + 1..5` to switch sections, `Ctrl/Cmd + N` to add a new transaction.

---

## Engineering Principles

- **Exact Integer Money Arithmetic:** All monetary values are stored and calculated as signed 64-bit integers in minor units (`MoneyAmount`), completely eliminating IEEE-754 floating-point rounding drift.
- **100% Offline & Private:** Local SQLite persistence via Drift (`PRAGMA foreign_keys = ON`), vendored `Plus Jakarta Sans` typography (`GoogleFonts.config.allowRuntimeFetching = false`), and zero outbound network requests.
- **Feature-First Clean Architecture:** Strict `UI -> Cubit -> Repository -> Drift SQLite` separation with `get_it` dependency injection and typed `go_router` navigation.

---

## Architecture

```text
lib/
├── core/
│   ├── database/             # Normalized Drift SQLite schema, indexes & seeds
│   ├── di/                   # get_it service locator
│   ├── global_fuctionality/  # Persistent AppPreferences & Cubit
│   ├── helpers/              # Date formatters, icons, regex, constants
│   ├── money/                # Exact minor-unit MoneyAmount & CurrencyConfig
│   ├── networking/           # Offline stubs (not registered in DI)
│   ├── routing/              # Typed AppRoutes & GoRouter configuration
│   ├── theming/              # Emerald Vault & Obsidian Light/Dark theme
│   └── widgets/              # Shared reusable components
├── features/
│   ├── splash/               # Launch screen
│   ├── home/                 # Adaptive BottomNav / NavigationRail shell
│   ├── dashboard/            # Live Overview, balances, cashflow & alerts
│   ├── wallets/              # Wallets, multi-currency pockets & linked cards
│   ├── transactions/         # Searchable Ledger, categories & entry form
│   ├── budgets/              # Monthly category budgets & spending alerts
│   ├── recurring/            # Schedule calculator & idempotent engine
│   ├── goals/                # Savings goals & atomic contributions
│   ├── debts/                # Debts/loans tracker & repayments
│   ├── plan/                 # 3-tab Plan hub (Recurring | Goals | Debts)
│   ├── analytics/            # 6-month cashflow & category donut charts
│   └── settings/             # Theme, currency, CSV export & JSON backup
├── my_app.dart
└── main.dart
```

---

## Getting Started

```bash
git clone https://github.com/AbdelhafidRahab/mizaniya.git
cd mizaniya
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
flutter run -d linux   # or android / macos / windows / ios
```

> **Ubuntu Snap Flutter note:** Invoke via `snap run flutter ...` if Flutter is installed as a Snap package.

---

## Contributing & License

Contributions are welcome! Please read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request.

Licensed under the [MIT License](LICENSE).
