# Producer Basket

Producer Basket is a Flutter shop for weekly pickup orders from small food producers. Customers choose a pickup window, reserve produce from its available stock, and show a code when they collect and pay. The bundled demo runs on Android and iOS without an API.

[![Producer Basket CI](https://github.com/yunusemrekayadev/producer-basket/actions/workflows/ci.yml/badge.svg)](https://github.com/yunusemrekayadev/producer-basket/actions/workflows/ci.yml)

## Screenshots

### Light theme

| Shop | Basket | Pickup receipt |
| --- | --- | --- |
| <img src="docs/screenshots/shop.png" width="200" alt="Shop with a harvest hero, pickup selector, and produce cards with price chips"> | <img src="docs/screenshots/basket.png" width="200" alt="Basket with pickup summary, order lines, and total card"> | <img src="docs/screenshots/receipt.png" width="200" alt="Receipt with a ticket-style pickup code and order summary"> |

| Offline stock | Settings |
| --- | --- |
| <img src="docs/screenshots/offline.png" width="200" alt="Shop showing the last loaded stock banner"> | <img src="docs/screenshots/settings.png" width="200" alt="Settings with preferences and demo controls"> |

### Dark theme

| Shop | Basket | Pickup receipt |
| --- | --- | --- |
| <img src="docs/screenshots/shop-dark.png" width="200" alt="Shop with a harvest hero, pickup selector, and produce cards with price chips in the dark theme"> | <img src="docs/screenshots/basket-dark.png" width="200" alt="Basket with pickup summary, order lines, and total card in the dark theme"> | <img src="docs/screenshots/receipt-dark.png" width="200" alt="Receipt with a ticket-style pickup code and order summary in the dark theme"> |

| Offline stock | Settings |
| --- | --- |
| <img src="docs/screenshots/offline-dark.png" width="200" alt="Shop showing the last loaded stock banner in the dark theme"> | <img src="docs/screenshots/settings-dark.png" width="200" alt="Settings with preferences and demo controls in the dark theme"> |

### Turkish

| Pazar | Sepet | Pazar (koyu) | Teslim fişi (koyu) |
| --- | --- | --- | --- |
| <img src="docs/screenshots/shop-tr.png" width="200" alt="Turkish shop"> | <img src="docs/screenshots/basket-tr.png" width="200" alt="Turkish basket"> | <img src="docs/screenshots/shop-tr-dark.png" width="200" alt="Turkish shop in the dark theme"> | <img src="docs/screenshots/receipt-tr-dark.png" width="200" alt="Turkish receipt in the dark theme"> |

Every screen is also captured as `*-tr.png` and `*-tr-dark.png` in [`docs/screenshots`](docs/screenshots).

## Features

- Browse weekly pickup windows and stock, with a separate basket for the currently selected window.
- Review the exact TRY price and reserve everything in one transaction. The API returns a conflict if a line has sold out or its price has changed.
- Retry an interrupted checkout after restarting the app. The device reuses the saved request and the API returns the original receipt when the first request committed.
- Browse the last loaded catalogue offline. Placing a new order requires a fresh response from the shop.
- Switch between English and Turkish and choose light, dark, or system appearance. The Material 3 layout adapts to screen size, and controls expose labels for assistive technology.
- Use the in-app connection switch to try offline behavior in demo mode.

## Design and theming

The interface uses Material 3 with a farmers' market palette: leafy greens, a harvest orange accent, and linen surfaces that turn into a quiet evening market in dark mode. All tokens live in [`lib/core/theme.dart`](lib/core/theme.dart).

- `buildMarketTheme(Brightness)` derives the color scheme from a leaf green seed (`#3E7A2E`) with tuned warm surfaces and styles cards, filled inputs, buttons, badges, switches, dialogs, the navigation bar, and snack bars in one place.
- The `MarketPalette` theme extension holds the hero gradient, the harvest accent used by the basket badge and pickup ticket, low-stock and sold-out colors, and the ticket surface. Each token has a light and a dark value, and screens read it with `context.market`.
- The shop opens with a gradient hero that holds the pickup selector, followed by produce cards with price chips, stock indicators, and an inline quantity stepper. The basket and receipt use a pickup summary card, grouped order lines, a highlighted total, and a ticket-style pickup code.
- Appearance follows the system by default and can be fixed to Light or Dark in **Settings**. English and Turkish strings live in `lib/l10n/app_en.arb` and `lib/l10n/app_tr.arb`. Run `flutter gen-l10n` after editing them.

## Stack and architecture

Flutter and Dart provide the mobile UI. Bloc's Cubit keeps catalogue, basket, and checkout state together so submission, retries, and conflict recovery follow the same transitions from each route. GetIt supplies the repository and device store at startup. go_router maps the shop, basket, receipt, and settings routes. Flutter's generated localizations format UI labels and dates using the selected language.

The Node.js REST API keeps database credentials and checkout rules on the server. MySQL 8.4 and InnoDB were chosen for row-level locks, unique keys, and atomic writes across stock and orders. SharedPreferences holds the public catalogue and display preferences. Flutter Secure Storage holds the pending request and latest receipt as one snapshot. Device storage is scoped per backend.

```mermaid
flowchart LR
  UI["Presentation<br/>Material 3 and go_router"] --> C["BasketCubit"]
  C --> R["Domain repository and store contracts"]
  DI["GetIt composition root"] --> C
  DI --> D["Demo and REST repositories"]
  R --> D
  R --> S["Device store"]
  S --> P["SharedPreferences"]
  S --> K["Android Keystore / iOS Keychain"]
  D --> API["Node.js REST API"]
  API --> MYSQL["MySQL 8.4 / InnoDB"]
```

```text
producer-basket/
├── .github/workflows/ci.yml
├── android/ and ios/           Native Flutter runners
├── assets/demo/                Fictional product photography
├── backend/
│   ├── compose.yml              Local MySQL fixture
│   ├── server.mjs               HTTP routes and MySQL pool
│   ├── orders.mjs               Validation, locking, and receipts
│   ├── orders.test.mjs          API and MySQL tests
│   └── sql/                    Schema and local demo fixture
├── docs/screenshots/
├── integration_test/           Android checkout flow
├── lib/
│   ├── core/                   Composition and settings
│   ├── features/basket/
│   │   ├── data/               REST, demo, and device storage
│   │   ├── domain/             Models, results, and contracts
│   │   └── presentation/       Pages and BasketCubit
│   ├── l10n/                   English and Turkish ARB catalogs
│   └── main.dart
├── test/                       Dart unit and Flutter widget tests
└── tool/                       Coverage gate and Gradle CI setup
```

## Database schema

| Table | Keys and purpose |
| --- | --- |
| `pickup_windows` | Primary key `id`. Stores localized labels, the Istanbul pickup date and slot, and the UTC order cutoff. |
| `products` | Primary key `id`. Stores the localized name and unit, and the photo key. |
| `inventory` | Primary key `(pickup_id, product_id)`, both foreign keys. Stores available units and unit price in integer kuruş. |
| `orders` | Primary key `id` serves as the pickup code. The unique `intent_hash` identifies retries, and `request_hash` ties the key to the canonical request. Snapshots pickup details and the total. |
| `order_lines` | Primary key `(order_id, product_id)`, both foreign keys. Snapshots the purchased quantity, unit price, and localized name. |

```mermaid
erDiagram
  PICKUP_WINDOWS ||--o{ INVENTORY : offers
  PRODUCTS ||--o{ INVENTORY : stocked_as
  PICKUP_WINDOWS ||--o{ ORDERS : receives
  ORDERS ||--o{ ORDER_LINES : contains
  PRODUCTS ||--o{ ORDER_LINES : recorded_as
```

Checkout validates the request, locks the pickup row for reading, and locks inventory rows by primary key in product-ID order. It checks quantities and prices again under those locks. InnoDB commits the receipt and stock deductions together or rolls them all back. A unique intent hash serializes competing replays, even if a retry reaches the API after the pickup cutoff.

## Run the app

Use Flutter **3.47.7** and an Android device or emulator. The iOS runner requires macOS, Xcode, and an iOS 15+ device or simulator.

```bash
flutter pub get --enforce-lockfile
flutter run
```

### Connect to local MySQL

Install Node.js 24+ and Docker Compose v2. Copy `backend/compose.env.example` to `backend/compose.env` and `backend/.env.example` to `backend/.env`. Set a local root password in `backend/compose.env` and use the same application password in both files. MySQL listens on host loopback port 13316. The official image runs the schema and seed SQL on the first startup of a fresh volume.

```bash
docker compose --env-file backend/compose.env -p producer-basket -f backend/compose.yml up -d
docker compose --env-file backend/compose.env -p producer-basket -f backend/compose.yml cp mysql:/var/lib/mysql/public_key.pem ./backend/mysql-public.pem
npm --prefix backend ci
cd backend
node --env-file=.env server.mjs
```

If the key file is not yet available, wait for MySQL initialization and rerun the copy command. The pinned RSA key authenticates the server during local password exchange. Run the following from the repository root in a second terminal. Android emulators reach the host through `10.0.2.2`. The iOS runner can use an HTTPS API endpoint.

```bash
flutter run --dart-define=BASKET_BACKEND=mysql --dart-define=BASKET_API_URL=http://10.0.2.2:8791/
```

`GET /health` checks that the HTTP server is running. `GET /catalogue` reads active pickup windows and stock. `POST /orders` takes an `Idempotency-Key` header with 64 lowercase hexadecimal characters and a JSON body with `pickup` and `items`. Each item contains `product`, `quantity`, and `priceMinor`. It returns `201` for a new reservation, `200` on replay, and `409` for cutoff, stock, price, or key conflicts.

For a hosted store, use an HTTPS endpoint and configure MySQL over authenticated TLS with `MYSQL_TLS=1` and `MYSQL_CA_FILE` if the server uses a private CA. Provide server credentials through the deployment environment and keep MySQL private. Apply only the schema to a hosted database and load the actual producer catalogue separately. The Flutter endpoint flag is public configuration. For a public rollout, put the anonymous order endpoint behind traffic limits and add a way to manage reservations. The current checkout takes payment at pickup and collects no customer details.

## Tests and CI

```bash
flutter analyze
flutter test --coverage
dart run tool/check_coverage.dart
flutter test integration_test -d emulator-5554
npm --prefix backend test
# With the disposable MySQL fixture running and backend/.env configured:
cd backend
BASKET_LIVE_TEST=1 node --env-file=.env --test
```

The database tests use isolated pickup windows and cover overselling, idempotent retries, closed windows, rollback, localized catalogue data, and input validation. CI enforces 60% Flutter line coverage, builds a downloadable Android demo APK, and runs the Android checkout flow against both the demo and a disposable MySQL API. The `main`, `dev`, and `test` branches have matching GitHub Actions environments that record verified previews.

## Future work

- Producer console for pickup schedules, inventory updates, and marking orders collected.
- Reservation expiry and cancellation with transactional stock release.
- Customer accounts for order history and pickup reminders.

## License

MIT. See [LICENSE](LICENSE). The demo produce images depict fictional products.
