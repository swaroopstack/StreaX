# StreaX

A gamified habit and progress tracker for Android: quests, streaks, XP levelling, health-driven challenges and long-range analytics — local-first, offline by default, synced when it makes sense.

> **Status: pre-implementation.** The architecture and phased plan are written and under review. No application code exists yet; the plan gates implementation on explicit approval.

## What it will do

- **Quests** — daily and weekly objectives with measurable targets (steps, active minutes, workouts, manual check-ins).
- **XP and levels** — append-only ledger, so progress is auditable and cannot drift between devices.
- **Streaks** — earned by completing at least one quest a day.
- **Health-aware progress** — Health Connect aggregates (steps, active minutes, workout count) feed quests without uploading raw health data.
- **Progress views** — contribution heatmap and trend charts.
- **Plans and AI import** — export a structured prompt, paste back a validated plan, review the diff, import quests.
- **Challenges** — opt-in community challenges with steps/active-minutes/workout metrics.

## Stack

| Concern | Choice |
|---|---|
| App | Flutter 3.50.3 / Dart 3.14.3, Riverpod, go_router |
| Local data | Drift over SQLite, via `drift_sqlite_async` |
| Sync | PowerSync client + PowerSync Service |
| Backend | Supabase (Postgres, Auth, RLS) |
| Health | Health Connect through the `health` package |
| Background work | `workmanager` |
| Charts | `fl_chart` |
| Sharing | `share_plus`, `receive_sharing_intent` |

Every dependency was checked for maintenance, licence and version compatibility before adoption. Details: [`docs/open-source-inventory.md`](docs/open-source-inventory.md).

## Architecture in one paragraph

Feature-first modules (`core`, `data`, `domain`, `features`, `integrations`) with integration boundaries expressed as ports, so a device SDK or sync engine can be replaced without touching domain logic. Health readings are reduced to daily aggregates on device; only aggregates sync. XP is derived from an append-only ledger rather than a mutable counter.

Full plan: [`docs/implementation-plan.md`](docs/implementation-plan.md).

## Documents

| Document | Purpose |
|---|---|
| [`docs/implementation-plan.md`](docs/implementation-plan.md) | Architecture, schema, phase order, risks, approval gate |
| [`docs/open-source-inventory.md`](docs/open-source-inventory.md) | Verified libraries, licences, alternatives, unverified claims |
| [`docs/adr/0001-local-first-sync.md`](docs/adr/0001-local-first-sync.md) | Why PowerSync + Drift + Supabase |
| [`docs/adr/0002-health-data-policy.md`](docs/adr/0002-health-data-policy.md) | Why only consented daily aggregates sync |
| [`docs/adr/0003-ai-plan-exchange.md`](docs/adr/0003-ai-plan-exchange.md) | Why AI plans are files, not live API calls |

## Getting started

Requires Flutter 3.50.3 (Dart 3.14.3), JDK 17 and Android SDK platform 36. These are installed in Phase 0; until then the repository contains documentation only.

```bash
flutter pub get
flutter test
flutter run
```

## Repository layout

```
docs/           plan, research inventory, architecture decision records
lib/            application source (Phase 0 onward)
test/           unit and widget tests
supabase/       SQL migrations and local Supabase configuration
```

## Licence

Not chosen yet. The repository is public, but no licence is granted until one is added.
