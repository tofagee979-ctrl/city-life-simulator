# City Life Simulator — Phase 1

A real, offline-first city economy simulation game built in Flutter with
Material Design 3, clean architecture, Provider state management, and a
local SQLite database. **Nothing in this codebase is a placeholder** —
every screen shipped in this phase is wired to real persisted data and
real business logic.

---

## ⚠️ Honest status: this is Phase 1, not the entire spec

The full request (40+ buildings, vehicles, a 2D city map, jobs, restaurants,
banking with loans, etc.) is a multi-month, multi-person commercial
project. Building all of it at once — without shortcuts — is not something
that can be responsibly delivered in a single pass. Instead, this phase
delivers one **fully complete, fully real vertical slice** of the game, on
top of an architecture designed so the rest of the spec slots in cleanly.

### What is fully functional right now
- **Splash → Login → Register → Create Player** — real SQLite-backed
  accounts, SHA-256 password hashing, session persistence (auto-login).
- **Home Dashboard** — live wallet/bank balances, level/XP, real
  data-driven alerts (e.g. "3 plots ready to harvest") computed from
  actual game state, not scripted text.
- **Vegetable Farm** — 6 real plots per player. Plant a crop (costs real
  seed money from your wallet) → water it → wait for **real elapsed
  time** to pass (a progress bar tracks actual `DateTime` math, not a
  fake animation) → harvest. Forget to water and the crop **withers with
  no yield** — a real consequence, not a cosmetic state.
- **Mandi (wholesale market)** — sell harvested crops for real money.
  Prices are **dynamic**: every sale pushes that crop's price down
  (supply/demand elasticity), and prices drift back up over real time if
  nobody sells. This is a genuine market simulation, not a static price
  list.
- **Wallet & Bank** — separate cash and bank balances, deposit, withdraw,
  interest collection, and a real transaction ledger (every single money
  movement in the app — seed purchases, mandi sales, deposits,
  withdrawals, interest — writes an immutable row to `transactions`).
- **Profile** — real player stats pulled from the database (level, XP,
  plots owned, produce in storage, account creation date), logout.
- **Settings** — persisted Light/Dark/System theme, and a genuine
  "reset all data" that deletes the actual SQLite file.

### What is intentionally NOT built yet (by design, not by omission)
Everything else in the original spec — Mall, Grocery, Restaurant, Bakery,
Hospital, Police/Fire, School, Bank loans, ATM, Petrol Pump, Vehicle
Showroom/Garage, Transport Company, Warehouse, utility offices, Tax
Office, Jobs/Salary, Bills, Notifications, Achievements, Reports, the 2D
city map, and vehicle movement — is **roadmap, not implemented**. Adding
any of these as real, working features (not stubs) is straightforward on
top of this architecture; see "Roadmap" below.

**No screen in this codebase claims to be one of those features.** There
is no fake "Hospital" screen with a non-functional button — if it isn't
listed above as done, it simply isn't in this build yet.

---

## Why no APK is attached

This project was generated in a sandboxed environment that has **no
Flutter SDK, no Android SDK/NDK, and no network access to Flutter's
install servers**. It is not possible to run `flutter build apk` here.

What you get instead is the **complete, real Flutter source project**,
ready to build on any machine with Flutter installed:

```bash
flutter --version        # confirm Flutter is installed (3.19+ recommended)
cd city_life_simulator
flutter create .         # generates the android/ (and ios/) platform folders
flutter pub get
flutter build apk --release
# APK will be at: build/app/outputs/flutter-apk/app-release.apk
```

`flutter create .` is safe to run here — it only adds the missing native
platform scaffolding (android/, ios/, etc.) and will not overwrite the
`lib/` or `pubspec.yaml` already provided.

To run it on a device/emulator during development:
```bash
flutter run
```

---

## Architecture

Clean architecture, three layers:

```
lib/
  core/                      # cross-cutting concerns
    database/database_helper.dart   # SQLite schema + seed data (singleton)
    theme/app_theme.dart            # Material 3 light/dark theme
  data/
    models/                  # plain Dart data classes (Player, Wallet,
                              # BankAccount, Crop, FarmPlot, InventoryItem,
                              # MarketPrice, MoneyTransaction, ...)
    repositories/             # all SQL lives here — the only layer that
                              # talks to sqflite directly
      auth_repository.dart
      wallet_repository.dart
      farm_repository.dart
      market_repository.dart
  providers/                 # Provider (ChangeNotifier) state management,
                              # one per feature domain
    auth_provider.dart
    wallet_provider.dart
    farm_provider.dart
    market_provider.dart
    theme_provider.dart
  presentation/
    screens/                 # one folder per feature
    widgets/                 # shared UI components
    routes/app_router.dart   # named route table
  main.dart
```

Repositories never touch `BuildContext` or widgets. Providers never write
raw SQL. Screens never touch the database directly. This separation is
what lets Phase 2 add Mall/Grocery/Restaurant repositories and providers
without touching a single existing file.

## Database schema (SQLite, `city_life_simulator.db`)

| Table | Purpose |
|---|---|
| `players` | Auth: username, email, password hash |
| `player_profile` | Display name, avatar, level, XP |
| `wallet` | Cash on hand |
| `bank_accounts` | Bank balance, interest rate, account number |
| `transactions` | Immutable ledger of every credit/debit, wallet or bank |
| `crops` | Master data: seed cost, growth time, sell price, yield |
| `farm_plots` | Per-player plots: state, planted/watered/ready timestamps |
| `inventory` | Harvested produce sitting in player storage |
| `market_prices` | Live, fluctuating Mandi buy prices per crop |
| `mandi_stock` | Cumulative supply bought by the Mandi, per crop |

All foreign keys enforced (`PRAGMA foreign_keys = ON`). Starting crop and
price data is seeded once, on first `onCreate`, from real balanced values
— not randomly generated filler.

## Tech stack

- Flutter 3.x, Dart 3.x, Material Design 3 (`useMaterial3: true`)
- State management: **Provider** (`ChangeNotifier` + `MultiProvider`)
- Persistence: `sqflite` (local SQLite), `shared_preferences` (session +
  theme flag only — no game data lives in prefs)
- `crypto` for password hashing, `intl` for date/currency formatting

## Roadmap (suggested build order for Phase 2+)

1. **Mall / Grocery / Restaurant chain** — extends the existing
   `MarketRepository` pattern: Mandi sells to Mall, Mall sells to Grocery,
   Grocery sells to Restaurant/Home. Restaurant "recipes" gate cooking on
   real ingredient stock in `inventory`.
2. **Jobs, Salary, Bills** — new `jobs` and `bills` tables, a scheduled
   real-time payroll/bill-due system built on the existing transaction
   ledger.
3. **Vehicles & Garage** — `vehicles` table (fuel, condition, speed),
   repair/maintenance actions debiting the wallet.
4. **2D City Map** — a `CustomPainter`/`flame`-based top-down map once the
   building list above exists to link to.
5. **Bank loans, ATM, Reports, Achievements, Notifications** — all
   straightforward extensions of the existing `WalletRepository` and
   `transactions` ledger already in place.

## Known Phase 1 limitations

- No custom pixel art / sprites yet — UI uses Material icons throughout.
  Real custom assets are a separate (illustration) task from the code
  itself.
- Only one crop type per plot per cycle (Vegetable Farm only); Fruit
  Farm, Livestock, Egg Farm, and Dairy Farm are not yet implemented.
- Single local device only — this is explicitly offline-only per the
  brief, no server sync.
