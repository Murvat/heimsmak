# Heimsmak sprint backlog

## Sprint 1 · Application structure and identity

| Ticket | Work | Acceptance |
| --- | --- | --- |
| HM-101 | Establish the Flutter client and ASP.NET Core server boundaries | `client/` owns Android and iOS, and `server/` owns HTTP, PostgreSQL and migrations. Both organize domain code by feature. Docker Compose builds the server from its new path. |
| HM-102 | Convert the HTTP API to MVC | Attribute-routed controllers delegate to feature services. Feature services own validation and workflows. EF Core remains in the server. Existing mobile API paths, JSON, status codes and authorization remain compatible. |
| HM-103 | Adopt the Heimsmak name | Mobile navigation, app labels, server metadata and setup instructions use Heimsmak. Preserve existing native application IDs and the PostgreSQL migration history so existing configuration continues to work. |

## Sprint 2 · Community and conversations

| Ticket | Work | Acceptance |
| --- | --- | --- |
| HM-201 | Port and verify the community feed | Buyers browse food and equipment posts. Cook accounts can publish both types. The posting and feed screens are owned by the community feature. |
| HM-202 | Port and verify private chat | Authenticated participants can open conversations from the feed, dish or cook menu. Inbox and message reads are scoped to each account. Cursor polling and message validation remain compatible. |
| HM-203 | Verify listings and checkout compatibility | Cook publishing, saved meals, demo orders and signed Stripe webhook processing still work through the current client/API contracts. |

## Sprint 3 · Warsaw discovery

| Ticket | Work | Acceptance |
| --- | --- | --- |
| HM-301 | Add the Warsaw map | The Flutter map shows district centers and a selected-district state. The map makes clear that pins represent districts. Cook pickup addresses stay private. |
| HM-302 | Connect the map to nearby cooks | Selecting a district pin shows that district’s cooks with active menus. Users can open a menu and start a chat. Districts without active cooks have an empty state. |
| HM-303 | Verify the integrated build | Run Flutter analysis and tests, build the ASP.NET Core server and exercise data-backed API flows where tooling is available. Record device and staging checks separately. |

Sprint 1 establishes the boundaries. Sprint 2 moves existing flows behind them, and Sprint 3 adds and verifies map discovery.

## Verification

- HM-101 to HM-103: built the controller-based server and validated Compose configuration. Ran the new migration entry point against a database initialized by the previous build and verified that it retained its migration history and six seeded dishes.
- HM-201 to HM-203: passed the PostgreSQL API smoke suite for cook-only publishing, equipment posts, private chat, and idempotent demo checkout. Verified Stripe signature, amount, and order-state handling with local webhook fixtures.
- HM-301 to HM-303: passed Flutter analysis and widget tests for district discovery, all 18 map markers, cook filtering, menu and chat actions, and districts without active menus. Native device testing, live map tile loading, and staging Entra and Stripe verification are pending.
