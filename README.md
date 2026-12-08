# Heimsmak

Heimsmak is a Flutter app for Android and iOS. It connects Warsaw home cooks and buyers for personal pickup by district. Buyers can browse cooks and dishes, explore nearby cooks on the Warsaw map, save dishes, chat, and place pickup orders. Cooks can publish dishes and post food updates or offers to share kitchen equipment.

The production stack uses Flutter and Dart, ASP.NET Core Web API on .NET 10, EF Core with PostgreSQL, separate database migrations in Docker Compose, and Microsoft Entra External ID for real accounts. Flutter features live in `client/lib/features`. Attribute-routed ASP.NET Core MVC controllers and their feature services live in `server/Features`. The server shares PostgreSQL and identity infrastructure across features. See the [ordered sprint backlog](docs/sprints.md).

The Flutter app shell wires navigation between features. Features can share the HTTP client, session, and market state through the client core. The server routes requests through MVC controllers into feature services. Marketplace handles menus and listings, Community handles food and equipment posts, Messages handles the inbox and private conversations, and Orders handles checkout and Stripe events. Existing API routes and JSON contracts are retained for the client. The existing PostgreSQL migration history, Compose project name, and OAuth redirect also carry forward.

## Run against the local API

Install Flutter with the Android toolchain or Xcode and Docker Compose. Use the Android or iOS target under `client/`.

```sh
docker compose up --build
cd client
flutter pub get
flutter run --dart-define=API_BASE=http://10.0.2.2:8080
```

The example API address is for Android Emulator. On iOS Simulator or a physical device, use an HTTPS development endpoint reachable from the device and pass it as `API_BASE`. Debug Android permits local HTTP. The mobile app requires HTTPS in release mode. If host port 8080 is already occupied, set `API_PORT` when running Compose and use the same port in `API_BASE`.

The database migration service runs before the API starts. The API exposes `/health` and exposes `/openapi/v1.json` in Development. Compose enables sample data and local demo accounts. Use the **Account** icon to try a demo buyer or cook. Buyers can place sample orders with no charge. Demo cook posts and listings are private to the account that created them. Demo sessions are in memory on the device and expire when the app or API restarts, or after 12 hours.

## Warsaw map

The map uses OpenStreetMap tiles. Its basemap requires an internet connection. Its markers represent district centers. Select a district to see local cooks with active menus. Arrange pickup with the cook through private chat.

## Endpoint smoke test

With the development API and its demo data running, use Node.js 24 to exercise the API from the repository root.

```sh
node scripts/smoke-api.mjs
```

Set `API_BASE` if you run the API on a port other than 8080. The test creates demo accounts and sample orders in the development database.

## Configure real accounts

Register an API and a native public client in an Entra External ID tenant. Configure a sign-in user flow, grant the native client the delegated API scope and register `pl.goodhood.app://oauthredirect`. Set `IDENTITY_AUTHORITY`, `IDENTITY_AUDIENCE`, and `IDENTITY_SCOPE` in the Compose environment. Use the tenant's OpenID issuer, the expected API token audience and scope claim value.

```sh
flutter run \
  --dart-define=API_BASE=https://api.example.com \
  --dart-define=ENTRA_CLIENT=<native-client-id> \
  --dart-define=ENTRA_DISCOVERY=<openid-configuration-url> \
  --dart-define=ENTRA_SCOPE=<full-delegated-api-scope>
```

The app stores the Entra refresh token in platform secure storage. New users select a Warsaw district and a cook or buyer role after signing in. Use production configuration and a separate PostgreSQL database for live users. Demo sign-in is restricted to Development with `Demo__Enabled=true`. Configure release signing with your own Android keystore and Apple development team.

## Configure Stripe Connect

Use Stripe test mode for your first integration check. Configure the API with `Stripe__SecretKey`, `Stripe__WebhookSecret`, and `Stripe__PublicOrigin` (the publicly reachable HTTPS API origin). Map each approved cook's Heimsmak user ID, available from `GET /api/me`, to their connected Stripe account with `Stripe__ConnectedAccounts__<heimsmak-user-id>=acct_…`. Supply this setting directly to the API container or its deployment configuration. Cook onboarding and account mapping are manual in this version.

Stripe-hosted Checkout accepts PLN destination payments. Configure `/api/stripe/webhook` for `checkout.session.completed`, `checkout.session.async_payment_succeeded`, `checkout.session.async_payment_failed`, and `checkout.session.expired`. Heimsmak marks an order paid after validating the signed webhook and matching its amount. The buyer returns to the app from the external checkout browser and can refresh the Orders screen. Enable and verify Entra and Stripe in a staging environment before accepting live payments.
