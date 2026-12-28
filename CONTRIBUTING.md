# Contributing to Mizaniya

Thank you for your interest in contributing to **Mizaniya**! This guide covers our financial invariants, architecture boundaries, local setup, and pull request workflow.

---

## Core Engineering Invariants

1. **Zero floating-point money math:** Every monetary value in domain logic, state, repositories, and SQLite must be a signed 64-bit integer in minor units (`MoneyAmount`). Never use `double` for balances, totals, budgets, goals, or debts.
2. **100% offline & privacy-preserving:** Zero accounts, zero ads, zero telemetry, and zero runtime network calls. Typography is vendored under `assets/google_fonts/` with `GoogleFonts.config.allowRuntimeFetching = false`.
3. **Strict layer boundaries:**
   - **UI (`lib/features/*/ui/`, `lib/core/widgets/`):** Presentation only. Widgets never talk to `AppDatabase` directly.
   - **Domain (`lib/features/*/domain/`, `lib/core/money/`):** Pure Dart calculators with deterministic unit tests.
   - **State (`lib/features/*/logic/cubit/`):** Scoped `Cubit`s with immutable state classes.
   - **Data (`lib/features/*/data/`, `lib/core/database/`):** Repositories own all Drift queries and atomic SQLite transactions.
4. **Bank-linked card integrity:** Linked cards (`linkedWalletId != null`) always resolve debits/credits to their parent bank wallet while preserving `cardWalletId`, and net-worth aggregation sums only root wallets (`linkedWalletId IS NULL`).
5. **Accessibility & i18n readiness:** Use `Theme.of(context).colorScheme`, `AppSpacing`, `AppRadii`, `AppTheme.tabularFigures` for monetary figures, and directional spacing (`EdgeInsetsDirectional`) so RTL locales work cleanly.

---

## Local Setup

```bash
git clone https://github.com/AbdelhafidRahab/mizaniya.git
cd mizaniya
flutter pub get
dart run build_runner build --delete-conflicting-outputs
```

> **Ubuntu Snap Flutter tip:** Run `snap run flutter pub run build_runner build` when using the Snap package.

---

## Quality Checks

Every pull request must pass static analysis and the full test suite with zero warnings:

```bash
flutter analyze
flutter test
```

- **Database migrations:** Whenever modifying tables under `lib/core/database/tables/`, increment `AppDatabase.schemaVersion`, add a clean `onUpgrade` migration, and add a migration test under `test/core/database/`.
- **Backup compatibility:** If adding or altering persisted tables, bump `BackupService.currentSchemaVersion` and verify full JSON round-trip tests in `test/features/analytics_backup_test.dart`.

---

## Branching & Pull Requests

- Target `develop` for feature/fix pull requests; `main` is protected for verified release merges.
- Follow [Conventional Commits](https://www.conventionalcommits.org/) (`feat: ...`, `fix: ...`, `test: ...`, `docs: ...`).

---

## License

By contributing to Mizaniya, you agree that your contributions will be licensed under the [MIT License](./LICENSE).
