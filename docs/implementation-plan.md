# Streax — Phased Implementation Plan

**Status:** DRAFT — awaiting approval. No application code has been written.
**Date:** 2026-12-11
**Target:** Android first (API 26+; Health Connect practical from API 28). iOS deferred but structurally prepared.
**Companion document:** `streax-open-source-inventory.md` (verified library research and licences).

---

## 0. Approval gate

This plan is the deliverable. Implementation starts only after explicit approval.

Before coding, three decisions are confirmed and locked:

1. **Sync:** PowerSync + Drift + Supabase. Compatibility and licences verified (see §3).
2. **Health data:** only daily aggregates sync, behind explicit consent. Raw samples stay on-device.
3. **AI:** structured prompt export + validated plan import. No MCP, no AI backend, no in-app model calls.

Nothing in this plan introduces features outside the agreed scope.

---

## 1. Verified preconditions and environment gaps

### 1.1 Environment (checked on this machine)

| Item | Status | Action |
|---|---|---|
| Working directory `E:\Projects\StreaX` | Empty, not a git repo | Initialise |
| Git | 2.51.0 | Ready |
| Node | v22.17.0 | Ready |
| JDK | `C:\Users\Shri\jdk-17` present | Ready |
| Dart / Flutter | **NOT INSTALLED** | **Blocker — install Flutter 3.50.3 stable (Dart 3.14.3)** |
| Android SDK / adb | **NOT INSTALLED** (`ANDROID_HOME` empty) | **Blocker — install cmdline-tools, platform 36 (+37 for `health` 14), build-tools, emulator** |
| Docker | CLI present at `C:\Program Files\Docker\Docker` | Verify daemon for local Supabase + PowerSync |
| Supabase CLI | Not installed | Install for local migrations |
| Disk free | 54.8 GB | Sufficient |

### 1.2 Toolchain risk that must be resolved in Phase 0

`health` 14.0.0 requires **compileSdk 37, AGP 9.1.0+, Gradle 9.3.1+**. Other plugins (PowerSync, `workmanager`, `receive_sharing_intent`, `supabase_flutter`) may not yet support AGP 9.

**Phase 0 gate:** create a throwaway app with the full dependency set and run `flutter build apk --debug`.

- Pass → pin `health` 14.0.0.
- Fail → drop to `health` 13.3.2 (MIT, lower toolchain requirements) behind the same `HealthGateway` port. No app-level changes required.

---

## 2. Architecture

### 2.1 Principles

- **Local-first:** every read and write goes to SQLite first; the network is an optimisation.
- **Ports and adapters:** each external system (health, sync, sharing, notifications) sits behind a Dart interface. Feature code never imports a plugin directly.
- **One-way data flow:** platform samples → normaliser → reducer → `metric_days` → UI/quests → (consent-gated) sync.
- **Deterministic domain:** quests, XP, streaks and levels are pure functions over facts. No I/O, no clocks — injected `Clock`.
- **Versioned contracts:** quest DSL, plan JSON, client schema, and sync stream config all carry explicit versions.

### 2.2 Module map

```
┌──────────────────────────── features (UI) ────────────────────────────┐
│ onboarding · today · quests · progress · plans · community · settings │
└───────────────▲───────────────────────────────▲───────────────────────┘
                │                               │
┌───────────────┴────────── domain ────────────┴───────────────────────┐
│ activity · gamification (quests/xp/streaks/achievements) · plans ·   │
│ challenges · sharing                                                 │
└───────────────▲───────────────────────────────▲───────────────────────┘
                │                               │
┌───────────────┴────────── data ──────────────┴───────────────────────┐
│ repositories · drift schema · mappers · sync projector              │
└───────────────▲───────────────────────────────▲───────────────────────┘
                │                               │
┌───────────────┴──── integrations ────────────┴───────────────────────┐
│ health (HC | HealthKit | preview) · sync (PowerSync) · share ·       │
│ notifications · secure storage                                       │
└──────────────────────────────────────────────────────────────────────┘
```

### 2.3 Folder structure

```
lib/
  main.dart                     # production bootstrap (mobile): drift native + PowerSync
  main_preview.dart             # preview bootstrap (web): drift wasm + fake health, no sync
  app/                          # MaterialApp, router, theme wiring
  core/
    clock.dart                  # Clock abstraction (system | fixed)
    ids.dart                    # uuidv7 / uuidv5 helpers
    result.dart                 # Result<T> for domain errors
    logging.dart
    extensions/
  design/                       # tokens, typography, components, icons
  data/
    db/
      schema.dart               # Drift tables (synced + local-only)
      database.dart             # AppDatabase + connection factories
      migrations.dart
      daos/
    repositories/
      metrics_repository.dart
      quests_repository.dart
      xp_repository.dart
      plans_repository.dart
      challenges_repository.dart
      settings_repository.dart
    sync/
      projector.dart            # metric_days -> daily_metrics (consent gate)
      uploader.dart             # PowerSync uploadData()
      sync_status.dart
  domain/
    activity/                   # HealthSample, DailyMetrics, reducer
    gamification/
      quest_dsl.dart
      quest_engine.dart
      xp.dart
      levels.dart
      streaks.dart
      achievements.dart
    plans/
      plan_schema.dart
      plan_validator.dart
      prompt_builder.dart
      plan_materializer.dart
    challenges/
      challenge_rules.dart
      progress.dart
  integrations/
    health/
      health_gateway.dart       # port
      health_models.dart
      health_connect_gateway.dart
      healthkit_gateway.dart    # stub for future iOS
      preview_health_gateway.dart
      health_gateway_factory.dart  # conditional import
    sync/
      powersync_schema.dart
      powersync_connector.dart  # Supabase auth + upload
    sharing/
    notifications/
  features/
    onboarding/ today/ quests/ progress/ plans/ community/ settings/
test/
  domain/ data/ features/ fixtures/
integration_test/
supabase/
  migrations/                   # single source of truth for Postgres DDL
  functions/                    # grant_xp, settle_challenge (Phase 7)
powersync/
  sync-config.yaml
docs/
  adr/                          # architecture decision records
```

**Extensibility rule:** adding a feature means adding `features/<x>`, `domain/<x>`, optionally `data/repositories/<x>_repository.dart`, and — if it needs new server data — one table plus one Sync Stream. No existing module is restructured.

### 2.4 Data flow

```
Health Connect / HealthKit
        │  (change tokens; incremental)
        ▼
integrations/health  →  normalise → dedupe → health_samples (local-only)
        │
        ▼
domain/activity/reducer  (pure, per local_date)
        ▼
metric_days (local-only, authoritative for UI)
        │
        ├──► quest engine ──► user_quests + xp_ledger (offline-capable)
        ├──► streaks / achievements
        ├──► heatmap / charts
        └──► projector (only if consents.health_aggregates_upload)
                    ▼
             daily_metrics (synced)
```

### 2.5 Ports (interfaces that make replacement cheap)

| Port | Methods (shape) | Implementations |
|---|---|---|
| `HealthGateway` | `availability()`, `requestPermissions()`, `hasBackgroundPermission()`, `readSamples(since, token)`, `readAggregates(range)` | Health Connect, HealthKit (later), Preview |
| `SampleSink` | `upsertSamples()`, `getCursor()`, `setCursor()` | Drift |
| `MetricsSource` | `watchRange(start, end)` | Drift |
| `SyncEngine` | `connect(userId)`, `status`, `upload()`, `subscribe()` | PowerSync, Noop (preview) |
| `SharePort` | `shareText()`, `streamIncoming()` | `share_plus`, `receive_sharing_intent`, fakes |
| `Notifier` | `scheduleDaily()`, `showNow()` | `flutter_local_notifications`, fake |

### 2.6 Preview harness (for the side-panel review requirement)

- `main_preview.dart` runs the **same** widgets, repositories and domain engines.
- Differences: Drift on WASM (`sqlite3.wasm` + `drift_worker.js` in `web/`), `PreviewHealthGateway` emitting deterministic fixtures, no PowerSync, seeded demo user.
- Production bootstrap is the only place that references PowerSync and the native SQLite connection.
- Plugin imports are confined to `integrations/*`; `health_gateway_factory.dart` uses conditional imports so the web build never links `health`.

---

## 3. Dependencies and responsibilities

Verified 2026-12-11. All are commercially usable: **MIT, BSD-3, Apache-2.0 or Unlicense**.

| Package | Version | Licence | Responsibility |
|---|---|---|---|
| `flutter_riverpod` | 3.5.0 | MIT | DI + state; repository/provider composition |
| `go_router` | 18.2.0 | BSD-3 | Navigation, deep links, preview routes |
| `drift` | 2.36.0 | MIT | Typed reactive SQLite schema |
| `drift_dev` / `build_runner` | 2.36.0 / 2.17.1 | MIT | Code generation |
| `drift_flutter` | 0.3.1 | MIT | Native connection helper (preview/mobile fallback) |
| `powersync` | 2.6.5 | Apache-2.0 | Sync client, local write queue |
| `drift_sqlite_async` | 0.3.1 | MIT | Drift over PowerSync's sqlite_async (beta — pinned) |
| `supabase_flutter` | 2.18.4 | MIT | Auth, PostgREST, Realtime, Edge Function calls |
| `health` | 14.0.0 | MIT | Health Connect + HealthKit reads |
| `workmanager` | 0.10.10 | MIT | Periodic background ingest/sync |
| `fl_chart` | 1.3.2 | MIT | Trend charts |
| `share_plus` | 13.3.1 | BSD-3 | Prompt export via share sheet |
| `receive_sharing_intent` | 1.9.0 | Apache-2.0 | Import shared text/files (Android) |
| `file_picker` | 13.6.1 | MIT | Import from file (fallback) |
| `flutter_local_notifications` | 23.0.4 | BSD-3 | Quest reminders |
| `flutter_secure_storage` | 11.2.0 | BSD-3 | Session/token storage if needed |
| `uuid` | 4.7.0 | MIT | UUIDv7 / UUIDv5 deterministic IDs |
| `intl` | 0.20.3 | BSD-3 | Dates, numbers, formatting |
| `json_annotation` / `json_serializable` | 4.12.0 / 6.15.2 | BSD-3 | Plan/quest JSON codecs |
| `mocktail` | 1.0.5 | MIT | Test doubles |

**Not adopted:** `sentry_flutter` (optional, privacy decision), `flutter_background_service` (unmaintained, licence unverified), any AI SDK (archived/deprecated).

---

## 4. Database schema

### 4.1 Conventions (driven by verified PowerSync constraints)

1. Every **synced** table has a primary key column **`id text`** — PowerSync requires exactly this.
2. IDs are **time-ordered UUIDv7** for user-created rows, and **deterministic UUIDv5** for derived rows (`uuidv5(user_id + local_date)` etc.) so repeated derivation on multiple devices converges instead of duplicating.
3. Snake_case, lowercase identifiers.
4. `created_at` / `updated_at` are `timestamptz` (UTC).
5. `local_date` (`date`) is the **device-local calendar date**; period logic never uses raw timestamps.
6. All user-owned tables carry `user_id text` so sync filters stay simple.
7. Sync queries avoid `GROUP BY`, `ORDER BY`, `LIMIT` (unsupported).
8. No table stores raw health samples server-side.

### 4.2 Synced tables (Postgres → PowerSync)

**`profiles`**
| Column | Type | Notes |
|---|---|---|
| id | text PK | = `auth.users.id` |
| display_name | text | |
| avatar_url | text null | |
| timezone | text | IANA |
| unit_system | text | `metric` \| `imperial` |
| created_at / updated_at | timestamptz | |

**`consents`**
| Column | Type | Notes |
|---|---|---|
| id | text PK | |
| user_id | text unique | |
| health_aggregates_upload | boolean default false | Gate for `daily_metrics` |
| ai_export_opt_in | boolean default false | Gate for prompt export |
| analytics_opt_in | boolean default false | |
| policy_version | text | |
| updated_at | timestamptz | |

**`daily_metrics`** (aggregates only)
| Column | Type | Notes |
|---|---|---|
| id | text PK | uuidv5(user_id + local_date) |
| user_id | text | |
| local_date | date | |
| steps / active_minutes / workout_minutes / workout_count / distance_m / energy_kcal | integer | |
| workout_types | jsonb | `{"run": 20, "strength": 40}` minutes by type |
| sources | jsonb | data-origin package names |
| computed_at / updated_at | timestamptz | |
| | | **UNIQUE(user_id, local_date)** |

**`quest_definitions`** (catalog, service-role writes)
| Column | Type |
|---|---|
| id (slug) | text PK |
| dsl_version | integer |
| cadence | text (`daily` \| `weekly`) |
| title / description / icon | text |
| conditions | jsonb |
| rewards | jsonb |
| active_from / active_to | date / date null |
| is_active | boolean |
| updated_at | timestamptz |

**`user_quests`**
| Column | Type | Notes |
|---|---|---|
| id | text PK | uuidv5(user_id + quest_id + period_start) |
| user_id / quest_id | text | |
| quest_version | integer | pin definition version |
| period_start | date | |
| status | text | `assigned` \| `completed` \| `expired` |
| progress | jsonb | cached evaluation detail |
| completed_at | timestamptz null | |
| xp_awarded | integer default 0 | |
| updated_at | timestamptz | |
| | | **UNIQUE(user_id, quest_id, period_start)** |

**`xp_ledger`** (append-only)
| Column | Type | Notes |
|---|---|---|
| id | text PK | uuidv7 |
| user_id | text | |
| amount | integer | CHECK 1..500 |
| source_type | text | `quest` \| `achievement` \| `streak` \| `challenge` |
| source_id | text | |
| local_date | date | |
| created_at | timestamptz | |
| | | **UNIQUE(user_id, source_type, source_id)** |

> Total XP and level are **derived** (`SUM(amount)` + pure function). No `user_stats` table — that removes the most conflict-prone write target.

**`achievement_definitions`** / **`user_achievements`**
- Definitions: `id`, `dsl_version`, `title`, `description`, `icon`, `condition jsonb`, `xp`, `is_active`.
- User unlocks: `id`, `user_id`, `achievement_id`, `unlocked_at`, `local_date`; `UNIQUE(user_id, achievement_id)`.

**`plans`**
| Column | Type |
|---|---|
| id | text PK (uuidv7) |
| user_id | text |
| title / goal | text |
| weeks | integer (1–12) |
| source | text (`manual` \| `ai_import`) |
| schema_version | integer |
| content | jsonb (normalised plan) |
| is_active | boolean |
| created_at / updated_at | timestamptz |

**`plan_sessions`**
| Column | Type |
|---|---|
| id | text PK (uuidv5(plan_id + week + day)) |
| plan_id / user_id | text |
| week / day | integer |
| title | text |
| exercises | jsonb |
| scheduled_date | date null |
| completed_at | timestamptz null |
| updated_at | timestamptz |

**`challenges`**
| Column | Type |
|---|---|
| id | text PK (uuidv7) |
| creator_id | text |
| title / description | text |
| metric | text (`steps` \| `active_minutes` \| `workouts`) |
| target | integer |
| starts_on / ends_on | date |
| visibility | text (`public` \| `unlisted`) |
| join_code | text unique null |
| max_participants | integer null |
| status | text (`draft` \| `active` \| `ended`) |
| created_at / updated_at | timestamptz |

**`challenge_participants`**
| Column | Type |
|---|---|
| id | text PK (uuidv5(challenge_id + user_id)) |
| challenge_id / user_id | text |
| joined_at | timestamptz |
| progress | integer (server-computed) |
| completed_at | timestamptz null |
| updated_at | timestamptz |
| | **UNIQUE(challenge_id, user_id)** |

### 4.3 Local-only tables (never synced)

| Table | Purpose |
|---|---|
| `health_cursors` | `data_origin`, `data_type`, `change_token`, `last_sync_at`, `status` |
| `health_samples` | Normalised samples: `id`, `type`, `start_utc`, `end_utc`, `value`, `unit`, `source_package`, `source_device`, `recording_method`, `dedupe_key` UNIQUE |
| `workout_sessions_local` | Session list for plan adherence and workout quests (not synced) |
| `metric_days` | Authoritative local daily aggregate: `local_date` PK, metrics, `origin` (`computed`/`synced`), `computed_at` |
| `import_log` | AI import audit: `id`, `source`, `bytes`, `schema_version`, `result`, `created_at` |
| `app_settings` | Reminder time, preview seed flag, last sync UI state |

> `metric_days` is what the UI reads. `daily_metrics` is a consent-gated mirror used for multi-device sync; on a new device, synced rows are merged back into `metric_days`.

### 4.4 Row-Level Security matrix

| Table | SELECT | INSERT | UPDATE | DELETE |
|---|---|---|---|---|
| `profiles` | own | own | own | — |
| `consents` | own | own | own | — |
| `daily_metrics` | own | own | own | own |
| `quest_definitions` | authenticated | service_role | service_role | service_role |
| `achievement_definitions` | authenticated | service_role | service_role | service_role |
| `user_quests` | own | own | own | — |
| `xp_ledger` | own | own, `source_type IN ('quest','achievement','streak')` and `amount BETWEEN 1 AND 500` | — | — |
| `user_achievements` | own | own | — | — |
| `plans` / `plan_sessions` | own | own | own | own |
| `challenges` | public+active OR creator OR participant | creator = `auth.uid()` | creator (metadata only, status guarded) | — |
| `challenge_participants` | same challenge visible | self only | **denied** (server function) | self only |

Public leaderboard data is exposed through a **view** (`challenge_leaderboard`) that returns display name + progress only, never health rows.

### 4.5 Sync Streams configuration (verified syntax, `edition: 3`)

```yaml
config:
  edition: 3

streams:
  me:
    auto_subscribe: true
    queries:
      - SELECT * FROM profiles WHERE id = auth.user_id()
      - SELECT * FROM consents WHERE user_id = auth.user_id()
      - SELECT * FROM daily_metrics WHERE user_id = auth.user_id()
      - SELECT * FROM user_quests WHERE user_id = auth.user_id()
      - SELECT * FROM xp_ledger WHERE user_id = auth.user_id()
      - SELECT * FROM user_achievements WHERE user_id = auth.user_id()
      - SELECT * FROM plans WHERE user_id = auth.user_id()
      - SELECT * FROM plan_sessions WHERE user_id = auth.user_id()
      - SELECT * FROM challenge_participants WHERE user_id = auth.user_id()

  catalog:
    auto_subscribe: true
    queries:
      - SELECT * FROM quest_definitions WHERE is_active = true
      - SELECT * FROM achievement_definitions WHERE is_active = true

  my_challenges:
    auto_subscribe: true
    query: |
      SELECT * FROM challenges
      WHERE id IN (
        SELECT challenge_id FROM challenge_participants
        WHERE user_id = auth.user_id()
      )
```

**Deliberate exclusion:** public challenge **discovery** is fetched online via PostgREST with pagination. Sync Streams cannot `LIMIT`, and syncing every public challenge into every device would be unbounded.

**Leaderboard scope:** the `me` stream syncs only the current user's `challenge_participants` row. Co-participant progress is read **online** through the `challenge_leaderboard` view (RLS allows co-participants), keeping buckets bounded. The UI therefore shows cached self-progress offline and refreshes the leaderboard when connected.

**Operational checks (Phase 6):** bucket count per user stays well under the 1,000 default; `my_challenges` is verified with the PowerSync Sync Test tool.

### 4.6 Migration and parity strategy

- `supabase/migrations/*.sql` is the **single source of truth** for synced tables.
- Drift mirrors those tables 1:1 (names, columns, PK) for local querying; Drift `schemaVersion` increments **only** for local-only tables.
- Schema changes to synced tables: SQL migration → PowerSync client schema → Drift mirror, deployed together.
- `test/data/schema_parity_test.dart` asserts:
  - every synced table has `id` as `text` primary key;
  - Drift column names match a checked-in SQL snapshot;
  - no synced table is missing from the Sync Streams YAML.

This test is the guard against the most likely structural failure.

---

## 5. Domain engine specifications

### 5.1 Quest DSL (v1, closed set — no expression evaluation)

```json
{
  "dslVersion": 1,
  "id": "daily_steps_8000",
  "cadence": "daily",
  "title": "Step it up",
  "description": "Walk 8,000 steps today",
  "icon": "footsteps",
  "conditions": { "all": [ { "metric": "steps", "op": "gte", "value": 8000 } ] },
  "rewards": { "xp": 40 },
  "limits": { "perPeriod": 1 }
}
```

- Metrics (v1): `steps`, `active_minutes`, `workout_minutes`, `workout_count`, `distance_m`, `energy_kcal`, `quests_completed`, `streak_days`.
- Operators: `gte`, `lte`, `eq`. Combinators: `all`, `any`.
- Any unknown metric/operator/field → definition rejected at load time (fail closed), surfaced in logs.

### 5.2 Evaluation and rewards

- `QuestEngine.evaluate(definition, facts, clock)` is pure and table-tested.
- Assignment: idempotent, keyed by `uuidv5(user_id + quest_id + period_start)`.
- Completion: writes `user_quests.status` and appends **one** `xp_ledger` row; the unique constraint makes double-award impossible.
- Offline: quests complete locally; the ledger syncs later.

### 5.3 Levels

`totalXp = SUM(xp_ledger.amount)`; level derived from a cumulative threshold function in pure Dart (`levels.dart`), with tests at boundaries. **Values are a product default — see §13.**

### 5.4 Streaks

- Active day = at least one completed quest (default threshold, configurable).
- `current_streak` counts consecutive active `local_date` values ending today or yesterday.
- Computed from `metric_days` / `user_quests`; never stored as a mutable counter.
- Timezone/DST tests with a fixed `Clock`.

### 5.5 Achievements

Same condition language over lifetime facts (`total_steps`, `level`, `longest_streak`, `workouts_completed`). Unlock is idempotent; XP flows through the same ledger.

### 5.6 Challenges

- Metrics: `steps`, `active_minutes`, `workout_count` summed over `starts_on..ends_on`.
- Progress is computed **server-side** from `daily_metrics` by an Edge Function; participants have read-only progress locally.
- Sanity bounds (reject/clamp): steps ≤ 100,000/day; active_minutes ≤ 1,440/day; workouts ≤ 10/day; workout_minutes ≤ 600/day.
- Reward XP is granted only by the server function, with an idempotency key.

---

## 6. AI plan protocol (v1)

**Transport:** `share_plus` for export; `receive_sharing_intent`, paste, or file picker for import. No network call, no API key, no server-side AI.

**Export**
1. User picks goal, days/week, equipment, constraints.
2. `prompt_builder.dart` renders a prompt containing the JSON schema, two examples, and "return only JSON".
3. Share sheet opens; the user pastes into ChatGPT/Gemini/Claude.

**Import**
1. Accept raw JSON or a fenced ````json` block inside prose (assistant output is extracted, not trusted).
2. Enforce ≤ 256 KB.
3. Validate strictly: `schemaVersion == 1`, `weeks` 1–12, unique `(week, day)`, exercise entries well-formed, numbers bounded.
4. Show a **preview** (title, weeks, sessions, exercise count) before saving.
5. Save `plans` + generated `plan_sessions` in one transaction; log to `import_log`.
6. Rejections return actionable reasons, not a generic error.

**Plan schema (v1)**

```json
{
  "schemaVersion": 1,
  "title": "4-Week Beginner Strength",
  "goal": "strength",
  "weeks": 4,
  "daysPerWeek": 3,
  "sessions": [
    {
      "week": 1, "day": 1, "title": "Full Body A", "estimatedMinutes": 45,
      "exercises": [
        { "exerciseId": "Barbell_Squat", "name": "Barbell Squat", "sets": 3, "reps": "5", "restSeconds": 120 }
      ]
    }
  ]
}
```

`exerciseId` is optional; free-text names are allowed. The exercise catalog (Phase 5) provides suggestions only — no dependency on external APIs.

---

## 7. Phased implementation order

Estimates assume one developer and are indicative, not commitments. Each phase ends with a **preview update** and a green test suite.

### Phase 0 — Toolchain and skeleton (1–2 days)
- Install Flutter 3.50.3 stable (Dart 3.14.3), Android SDK (platform 36/37, build-tools, emulator), Supabase CLI; verify Docker daemon.
- `git init`, project scaffold, lints, CI workflow (`analyze` + `test`).
- Dependency-resolution spike: full dependency set + `health` 14 build test (§1.2).
- Empty shell with bottom navigation; `main_preview.dart` served in the side panel.

**Exit:** `flutter doctor` clean; debug APK builds; preview shell visible; AGP decision recorded in an ADR.

### Phase 1 — Core, data layer and schema parity (3–4 days)
- Design tokens, theme, router, error boundary, DI composition.
- Drift schema (synced mirrors + local-only tables), DAOs, in-memory test database.
- Postgres DDL + RLS in `supabase/migrations`; local Supabase if Docker is available.
- `schema_parity_test.dart`; seed fixtures for preview.

**Exit:** parity test green; Today screen renders seeded metrics; CRUD verified in tests.

### Phase 2 — Health ingestion (4–6 days)
- `HealthGateway` port + Health Connect adapter + preview adapter.
- Availability check, permission onboarding, optional background permission, `installHealthConnect` flow for Android 9–13.
- Incremental import with change tokens; normalisation; dedupe; `local_date` assignment.
- Reducer → `metric_days`; periodic `workmanager` job + foreground refresh.
- Permission-denied, no-data, and unsupported-device states.

**Exit:** real steps appear on a physical device; re-import is idempotent; airplane mode loses nothing; `health_samples` contains no duplicates.

### Phase 3 — Quest engine, XP, streaks, achievements (4–6 days)
- DSL parser/validator, evaluator, scheduler, completion, ledger, levels, streaks, achievement unlocks.
- Screens: Today (quests + XP + streak), quest detail, completion feedback.
- Tests: table-driven evaluator, idempotent rewards, DST/timezone, rollover at midnight.

**Exit:** daily quests complete from real step data; XP awarded exactly once; streak correct across simulated days.

### Phase 4 — Progress: heatmap and analytics (2–3 days)
- Custom `CustomPainter` heatmap (365 days, week alignment, intensity buckets, tooltips, accessibility semantics).
- `fl_chart` trends for steps/active minutes; weekly summary.
- Golden tests for heatmap states; performance check with 1 year of data.

**Exit:** heatmap matches `metric_days`; empty/partial states handled; no jank in profile mode.

### Phase 5 — Plans and AI import (4–5 days)
- Plan model, schema v1, validator, materialiser (`plan_sessions`), repository.
- Screens: plan list, detail, today's session, minimal manual create.
- Prompt export (`share_plus`), import (`receive_sharing_intent`, paste, file), preview-before-save.
- Exercise catalog import from `free-exercise-db` (bundled JSON; image provenance resolved first — see inventory §8).

**Exit:** exported prompt round-trips into a valid plan; malformed input is rejected with reasons; import is transactional.

### Phase 6 — Supabase and PowerSync (5–7 days)
- Supabase project (or local), migrations, RLS, views.
- PowerSync service (Docker self-host or Cloud, pinned to a post-2026-11-03 release for Apache-2.0).
- Sync Streams config; client schema; `drift_sqlite_async` connection; `uploadData` mapping.
- Consent-gated projector (`metric_days` → `daily_metrics`); merge-back on new device.
- Conflict policy: deterministic IDs, LWW on `updated_at`, append-only ledger; no counters incremented blindly.
- Sync status UI; retry/backoff; multi-device test.

**Exit:** two devices converge; offline writes upload once; with consent off, no health aggregate leaves the device (verified with a proxy/log inspection).

### Phase 7 — Community challenges (4–6 days)
- Create/publish/join (code), participant list, progress, completion, reward.
- Online-only discovery with pagination; server-side progress function + bounds; idempotent rewards.
- Screens: challenge list, detail, create wizard, my challenges.

**Exit:** two accounts complete a challenge end-to-end; reward granted once; forged progress rejected.

### Phase 8 — Notifications, settings, release hardening (3–4 days)
- Daily quest reminder + completion notification; quiet hours; default off.
- Settings: consent management, timezone, units, data export/delete.
- Privacy policy, Health Connect rationale activity, Play Health declaration + Data Safety checklist.
- Performance/crash pass; release build on internal track.

**Exit:** installable internal build; policy checklist complete; deletion request removes server data and stops sync.

**Total:** ~30–43 developer-days.

---

## 8. Integration strategy

### 8.1 Health ingestion
- Request the **minimum** data types: steps, active energy, distance, exercise sessions. Add heart rate/sleep only if a quest needs them (they don't, in scope).
- Prefer `aggregate()` for cumulative metrics; `getChanges` for incremental sync.
- Store `dataOrigin` so the UI can attribute and so duplicates can be explained.
- Manual entries excluded from step totals where the platform permits; flagged in the UI when not.
- Background permission is optional — the app works with foreground-only reads, with a visible "background sync off" state.

### 8.2 Background work
- `workmanager` periodic task every 30–60 minutes (Android minimum is **15 minutes**).
- Recompute only affected dates; never full history.
- Foreground app open always triggers a refresh.
- iOS later: `BGAppRefreshTask` is opportunistic — the UI must not promise exact timing.

### 8.3 Sync
- All writes go to SQLite first; PowerSync queues them.
- `uploadData()` maps local ops to PostgREST upserts with the user JWT (RLS enforced on the write path).
- Reads are governed by Sync Streams (RLS is bypassed on replication).
- On 4xx from the upload path, surface a non-destructive error and retry with backoff; never drop user data silently.

### 8.4 Notifications
- Local only. No push infrastructure in v1 (not in scope).
- Android 13+ `POST_NOTIFICATIONS`; inexact alarms for reminders.
- Reminder content derived from the day's quests.

### 8.5 Sharing / AI
- `receive_sharing_intent` needs a manifest `ACTION_SEND` filter for `text/*` and `*/*` (JSON files).
- iOS later requires a Share Extension + App Group; the `SharePort` interface stays unchanged.

---

## 9. Testing and validation

| Level | Scope | Tooling |
|---|---|---|
| Unit | Quest DSL, evaluator, XP idempotency, levels, streaks (DST/TZ), plan validator, dedupe keys | `flutter test`, `mocktail`, table-driven fixtures |
| Data | Drift DAOs, migrations, schema parity, projector consent gate | in-memory SQLite |
| Widget | Heatmap, quest cards, XP header, import preview, empty/error states | `flutter_test`, golden files |
| Integration | Onboarding → permission → metrics → quest completion | `integration_test` on emulator |
| Sync | Two clients converge; offline queue; rejected writes | Phase 6 harness + local Supabase/PowerSync |
| Manual | Real device with Health Connect data; airplane mode; timezone change; duplicate sources; permission revocation | QA matrix |

**CI:** `dart format --set-exit-if-changed`, `flutter analyze`, `flutter test` on every push. Sync integration tests are gated behind a Docker-enabled job (optional in CI, mandatory before Phase 6 exit).

**Definition of done per phase:** tests green, preview updated, ADR written if a structural decision was made, no new dependency without a licence entry in the inventory.

---

## 10. Technical limitations and potential blockers

| # | Limitation / blocker | Impact | Mitigation |
|---|---|---|---|
| 1 | Flutter, Dart, Android SDK, adb absent | Cannot build | Phase 0 install; verify `flutter doctor` |
| 2 | `health` 14 needs compileSdk 37 + AGP 9.1 + Gradle 9.3.1 | Plugin conflicts may break the build | Spike first; fall back to `health` 13.3.2 behind the port |
| 3 | `drift_sqlite_async` is beta | Upgrade risk | Pin exact versions; connection factory seam; smoke test on upgrade |
| 4 | `sqlite3_flutter_libs` is EOL; native-assets migration in progress | Build/tooling fragility | Pin Flutter 3.50.3; validate web + Android builds in Phase 0 |
| 5 | PowerSync replication needs `BYPASSRLS`; RLS not applied | Read isolation depends on Sync Streams correctness | Review streams per table; Sync Test tool; adversarial test with a second account |
| 6 | Health Connect background quota (~1,000/15 min) | Background reads can fail | Foreground-first; change tokens; backoff on `rateLimitExceeded` |
| 7 | Background permission can be denied | No background aggregates | Degrade to foreground-only with clear UI |
| 8 | Android ≤13 needs the Health Connect app; on-device steps unavailable | Empty step data on old devices | Detect and offer install; fall back to `pedometer` |
| 9 | Health Connect unavailable in work profiles and private spaces | Feature missing for those users | Detect `sdkUnavailable` and hide the integration |
| 10 | Manual entries are indistinguishable on Android | Inflated step totals | Prefer aggregates; label; optional stricter mode |
| 11 | Challenge progress is client-reported health data | Cheating | Server-side computation, daily bounds, no monetary rewards, no XP leaderboard |
| 12 | Play Health apps declaration review | Release delay | Prepare rationale + privacy policy early (Phase 8, draft in Phase 2) |
| 13 | No app-to-app AI integration exists | Users must copy/paste | Explicit UX copy; share sheet; import validation |
| 14 | Web preview cannot use Health Connect (and likely not PowerSync) | Preview differs from device | `PreviewHealthGateway` + WASM Drift; device verification with screenshots/logs |
| 15 | `free-exercise-db` image provenance unclear | Asset licence risk | Verify before bundling; ship text-only catalog if unresolved |
| 16 | iOS not implemented | Future work | Ports + conditional imports keep the seam clean; no iOS-only assumptions in domain code |
| 17 | Account deletion + data export are Play requirements | Cannot ship without them | Phase 8, server function + UI |

---

## 11. Extensibility rules

1. **Feature = folder + port.** New integrations implement an existing port or add one; feature code never imports plugins.
2. **No schema shortcuts.** New synced tables must have `id text`, a `user_id`, a Sync Stream entry, and a parity test.
3. **Version everything external:** `dslVersion` (quests), `schemaVersion` (plans), `policy_version` (consent), `edition` (sync config).
4. **Derive, don't store counters.** Totals, levels and streaks are computed from facts; only append-only ledgers are stored.
5. **One reducer.** All daily metrics come from `domain/activity/reducer.dart`; heatmap, quests and analytics share it.
6. **Preview must not fork the UI.** Preview differs only at bootstrap/adapters.
7. **Repositories are the only data API** for features; no widget touches Drift or Supabase directly.

---

## 12. Preview and review workflow

- A Flutter **web** build runs locally on a fixed port and is opened in the side panel at each phase.
- Preview uses seeded data + `PreviewHealthGateway`, so every screen is reviewable without a device.
- The Android build is verified on an emulator/device; results are shared as screenshots and logs alongside the live preview.
- Preview updates are **incremental per phase**, not a single big-bang reveal.
- If the environment cannot serve a live preview (e.g. missing toolchain), I will say so explicitly and fall back to screenshots rather than claim otherwise.

---

## 13. Product defaults that need your confirmation

These are placeholders so the engine can be built and tested. They are not assumptions I will silently ship:

| # | Default | Proposed value |
|---|---|---|
| 1 | Active-day definition for streaks | ≥ 1 completed quest |
| 2 | Daily quest count | 3 |
| 3 | XP per daily quest | 30–50, weighted by difficulty |
| 4 | Level curve | Triangular: level *n* starts at `100 · n(n−1)/2` XP |
| 5 | Weekly quest cadence | Monday-start, device timezone |
| 6 | Challenge metrics | steps, active minutes, workout count |
| 7 | Public XP leaderboard | **None** in v1 (challenge progress only) |
| 8 | Reminders | Off by default, opt-in |

Changing any of these is a config/constant change, not a refactor.

---

## 14. What approval unlocks

On approval I will:

1. Execute **Phase 0 only** (toolchain, skeleton, dependency spike), and report the AGP/`health` decision.
2. Commit the ADR for the sync stack and schema conventions.
3. Open the preview shell in the side panel.
4. Proceed phase by phase, pausing after each for review.

No application code will be written before that approval.
