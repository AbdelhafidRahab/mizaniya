# Mizaniya

**Master your money — completely offline, free, and open source.**

Mizaniya is a free, open-source, 100% offline personal finance manager built with Flutter for mobile and desktop (Android, iOS, Linux, macOS, Windows). No accounts, no bank scraping, no ads, and no telemetry — your financial data stays locally on your device.

## Core Principles

- **100% Offline & Private:** Local SQLite persistence via Drift, vendored typography, and zero runtime network calls.
- **Exact Multi-Currency Arithmetic:** All monetary values are stored and calculated as signed 64-bit integer minor units (`MoneyAmount`), supporting accounts that hold balances in one or multiple currencies with zero floating-point rounding drift.
- **Bank-Linked Cards & Wallets:** Supports multi-currency Cash, Bank/CCP, Card, and Savings wallets, including debit cards linked directly to a parent bank account so balances stay synchronized without double-counting in net worth.
- **Clean Architecture:** Feature-first layout (`UI -> Cubit -> Repository -> Drift DB`) with `get_it` dependency injection and typed `go_router` navigation.
- **Cross-Platform Adaptive UI:** Bottom navigation on mobile and a collapsible navigation rail on desktop/tablet, with full Light and Dark themes.

## Architecture

```text
lib/
├── core/
│   ├── di/                   # get_it service locator
│   ├── global_fuctionality/  # Cross-feature app preferences
│   ├── helpers/              # Constants, regex, extensions
│   ├── money/                # Exact minor-unit MoneyAmount & currency config
│   ├── networking/           # Offline stubs (not registered in DI)
│   ├── routing/              # Typed AppRoutes & GoRouter configuration
│   ├── theming/              # Emerald Vault & Obsidian design tokens
│   └── widgets/              # Shared responsive & reusable components
├── features/
│   ├── splash/               # Launch screen
│   ├── home/                 # Adaptive navigation shell
│   └── dashboard/            # Financial overview
├── my_app.dart
└── main.dart
```

## Getting Started

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
flutter run -d linux   # or android / macos / windows / ios
```

## License

Licensed under the [MIT License](LICENSE).
