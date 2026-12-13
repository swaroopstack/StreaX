# Streax — Open-Source Inventory

**Verification snapshot:** 2026-12-11
**Scope:** Android-first Flutter app; iOS deferred. Research only — no application code.
**Method:** GitHub REST API (repo metadata), `raw.githubusercontent.com` (LICENSE files, READMEs), pub.dev API (versions, SDK constraints, dependencies), and official vendor docs (Android Developers, Apple Developer Documentation, Supabase, PowerSync, Anthropic, OpenAI). Where a claim could not be verified, it is marked **UNVERIFIED**.

> Star counts and issue counts are a point-in-time snapshot and change continuously.
> Licence labels were read from each repository's LICENSE file, not inferred.

---

## 1. Decision summary

| Layer | Decision | Why |
|---|---|---|
| Health/activity source | **Reuse** `health` 14.0.0 | Only mature MIT package covering both Health Connect and HealthKit |
| Local database | **Reuse** Drift 2.36.0 | Typed, reactive SQLite; MIT; active |
| Offline sync | **Reuse** PowerSync 2.6.5 + `drift_sqlite_async` 0.3.1 | Official Supabase + Drift integration; Apache-2.0/MIT |
| Backend | **Reuse** Supabase (Postgres, RLS, Realtime, Edge Functions) | Apache-2.0 stack; Postgres is required by PowerSync |
| Steps fallback (Android ≤13) | **Reuse** `pedometer` 4.2.0 | MIT; hardware step counter + CMPedometer |
| Background scheduling | **Reuse** `workmanager` 0.10.10 | MIT; wraps WorkManager/BGTaskScheduler |
| Charts | **Reuse** `fl_chart` 1.3.2 | MIT; active; covers line/bar/pie |
| Heatmap | **Build** (optionally adapt `contribution_heatmap`) | Existing packages are stale or low-adoption |
| Quest engine, XP, levels, streaks, achievements | **Build** | No credible reusable engine exists |
| Community challenges | **Build** on Supabase RLS + Edge Functions | No reusable component |
| AI plan exchange | **Build** prompt export + validated import | No app-to-app AI API exists |
| Exercise metadata | **Reuse** `free-exercise-db` | Unlicense dataset, 800+ exercises |
| GPL/AGPL projects | **Reference only** | Licence-incompatible with a closed-source app |

---

## 2. Health, steps and activity

### 2.1 `health` (CARP / DTU) — primary

| Field | Value |
|---|---|
| Repository | https://github.com/carp-dk/carp-health-flutter |
| Package | `health` 14.0.0 (published 2026-11-20) |
| Licence | **MIT** |
| Stars | 43 (repo moved from `cph-cachet`; the package itself is the de-facto standard) |
| Maintenance | Active — last push 2026-11-20; 188 open issues |
| Platforms | Android API 26+ (Health Connect is practical from Android 9+/API 28; built in from Android 14), iOS 15+ |
| Complexity | Medium–High |

**Verified functionality**

- One Dart API over HealthKit (iOS) and Health Connect (Android): permissions, paged reads, interval aggregation, workouts, sleep, mindfulness.
- `getTotalStepsInInterval`, `getHealthIntervalDataFromTypes`, `removeDuplicates`.
- Android background reads via `READ_HEALTH_DATA_IN_BACKGROUND`, with dedicated authorization helpers.
- Incremental reads via `getChangesToken` / `getChanges`.
- Reads can filter `RecordingMethod.manual` (with platform caveats).

**Verified limitations**

- **Background read quota** (measured by the package on three devices): ~1,000 reads / 15 min and 8,000 / 24 h. Google states these quotas vary by Health Connect version.
- Without the background permission, aggregates and cross-app reads fail while backgrounded.
- Health Connect deduplicates aggregates using the **user's app priority list**; lower-priority overlapping sources are excluded.
- On Android ≤13, Health Connect is a separate Play Store app; on-device step counting is unavailable.
- On-device steps since **June 2026** carry a per-device synthetic package name; `"android"` must not be hardcoded.
- Manual-entry filtering is unreliable on Android (metadata often `unknown`).
- Health Connect is unavailable in work profiles (any Android version) and private spaces (Android 15+).

**Build requirement (important)**

`health` 14.0.0 requires **`compileSdk` 37, AGP 9.1.0+ and Gradle 9.3.1+** (it depends on `androidx.health.connect:connect-client` 1.2.0-alpha06). This is aggressive and may conflict with other plugins until they adopt AGP 9.
**Fallback:** `health` 13.3.2 (2026-08-14, MIT) has much lower build requirements. Test AGP 9 compatibility in Phase 0; fall back if plugins conflict.

**Alternatives**

| Package | Licence | Stars | Status | Assessment |
|---|---|---|---|---|
| `health_connector` 3.15.0 | MIT | 16 | Active (2026-11-23) | Broader API surface, far less adoption — monitor |
| `flutter_health_connect` 1.2.3 | MIT | 4 | Stale (2024-07) | **Avoid** |
| `health_connect` 0.0.0 | — | — | Placeholder (2023) | **Avoid** |
| `open_wearables_health_sdk` 0.0.28 | MIT | 24 | Pre-1.0 (2026-11) | Watch, do not ship |

### 2.2 `pedometer` — Android ≤13 / no-Health-Connect fallback

| Field | Value |
|---|---|
| Repository | https://github.com/carp-dk/flutter-plugins (formerly `cph-cachet/flutter-plugins`) |
| Package | `pedometer` 4.2.0 (2026-02-24) |
| Licence | **MIT** (package LICENSE verified) |
| Stars | 609 (monorepo) |
| Platforms | Android `TYPE_STEP_COUNTER`; iOS `CMPedometer` |
| Complexity | Low–Medium |

**Verified limitation:** `CMPedometer` retains **only the past seven days** of history (Apple documentation). Continuous background sensor use is battery-expensive; use only as a fallback and compute deltas from the hardware counter.

### 2.3 Platform facts (verified against Android/Apple docs)

- Health Connect on-device step counting requires **Android 14 + SDK Extension 20**; uses `TYPE_STEP_COUNTER`; writes are batched **at most once per minute**.
- Reading data older than 30 days requires `PERMISSION_READ_HEALTH_DATA_HISTORY`.
- **Google Fit APIs are supported only until the end of 2026** — not a viable foundation.
- Publishing: the Play **Health apps declaration** is mandatory for all apps; the Play privacy policy must match the Health Connect rationale screen; an `ACTION_SHOW_PERMISSIONS_RATIONALE` activity is required.
- iOS background delivery requires the `com.apple.developer.healthkit.background-delivery` entitlement (default **false**) plus `enableBackgroundDelivery(for:frequency:)`. The system wakes the app **at most once per frequency period**; `HKObserverQuery` background delivery does not work in the Simulator.
- Wear OS data reaches the app through Health Connect; a future Wear companion should use **Health Services** (`PassiveMonitoringClient`, `ExerciseClient`).

### 2.4 Smartwatches and bands

Health Connect / HealthKit act as the aggregation hub, so no per-vendor SDK is needed. Any companion app that writes to those stores becomes a source. Per-brand write behaviour (Fitbit, Garmin, Samsung) was **not verified per device** — validate with real hardware during Phase 2.

**Licence traps (reference only, never copy):**

| Project | Licence | Stars | Note |
|---|---|---|---|
| Gadgetbridge (Codeberg; GitHub mirror archived) | **AGPL-3.0** | 4,623 | Strong technical reference for BLE bands |
| openScale | **GPL-3.0** | 2,716 | Body-composition/BLE reference |

---

## 3. Storage, offline and sync

### 3.1 Verified compatibility matrix (the requested check)

| Dependency | Version | Licence | Constraint | Verdict |
|---|---|---|---|---|
| `drift` | 2.36.0 | MIT | Dart >=3.10.0 | OK |
| `drift_dev` | 2.36.0 | MIT | Dart >=3.10.0 | OK (match drift) |
| `drift_sqlite_async` | 0.3.1 | **MIT** (repo LICENSE, Journey Mobile) | `drift >=2.28.0 <3.0.0`, `sqlite3 ^3.2.0`, `sqlite_async ^0.14.0` | OK with drift 2.36 |
| `powersync` | 2.6.5 | **Apache-2.0** (SDK) | Dart ^3.10.0, `sqlite_async ^0.14.4`, `sqlite3 ^3.3.3` | OK |
| `sqlite_async` | 0.14.8 | MIT | `sqlite3 ^3.5.0` | Resolves with both |
| `supabase_flutter` | 2.18.4 | MIT | Dart >=3.9.0, Flutter >=3.35.0 | OK |
| `health` | 14.0.0 | MIT | Dart >=3.12.0, Flutter >=3.44.0 | OK (toolchain risk below) |

**Resolution analysis:** the constraint sets intersect cleanly — `drift_sqlite_async 0.3.1` accepts `drift >=2.28 <3.0`, `powersync 2.6.5` accepts `sqlite_async ^0.14.4`, and `sqlite_async 0.14.8` requires `sqlite3 ^3.5.0` which satisfies both. The official PowerSync demo `demos/supabase-todolist-drift` pins `powersync ^2.0.0`, `drift ^2.20.2`, `drift_sqlite_async ^0.3.0`, `supabase_flutter ^2.0.1` in one app — independent confirmation that the stack is intended to work together.

**Risks**

- `drift_sqlite_async` is **beta** (0.3.x). Pin exact versions and wrap it behind a connection factory so it can be swapped.
- `sqlite3_flutter_libs` is now published as **`0.6.0+eol`**; SQLite loading is moving to Dart build hooks / native assets. PowerSync 2.6.5 still depends on the EOL package plus `hooks`/`code_assets`. Build tooling must be validated in Phase 0.
- PowerSync requires a Postgres role with **`REPLICATION BYPASSRLS`**; RLS is **not** enforced on the replication path. Access control for reads lives in Sync Streams. The upload path goes through PostgREST with the user JWT, so RLS *is* enforced for writes.
- Hosted Supabase requires **direct (IPv6) connections**; PowerSync cannot use the connection pooler.

### 3.2 Licences (verified)

| Component | Licence | Evidence |
|---|---|---|
| PowerSync Dart/Flutter SDK | Apache-2.0 | Repository `LICENSE`, verified |
| PowerSync Service | **Apache-2.0 since 2026-11-03** (older releases FSL, converting after 2 years) | Vendor announcement + licensing page |
| `sqlite_async` / `drift_sqlite_async` | MIT | Repository `LICENSE`, verified |
| Supabase platform + `supabase_flutter` | Apache-2.0 / MIT | Repo metadata + docs |
| Postgres | PostgreSQL Licence | Official docs |

Pin a PowerSync Service release published **after 2026-11-03** so the Apache-2.0 grant applies.

### 3.3 Sync Streams (verified current syntax)

PowerSync now uses **Sync Streams** (`config.edition: 3`), a YAML file with SQL-like queries; the older "sync rules/buckets" format is not assumed here.

Verified constraints that shape the schema:

- Every synced table must have a **primary key column named `id`, type `text`**.
- `GROUP BY`, `ORDER BY` and `LIMIT` are **not supported** in stream queries.
- `auto_subscribe: true` syncs on connect; otherwise the client subscribes explicitly with parameters and a TTL.
- `auth.user_id()` reads the signed JWT claim; `subscription.parameter()` is client-supplied (needs `accept_potentially_dangerous_queries` to silence warnings).
- Default bucket limit is 1,000 per user.

### 3.4 Alternatives considered

| Option | Licence | Assessment |
|---|---|---|
| Hand-rolled outbox (Drift + PostgREST) | — | No vendor, full control; 2–3 weeks extra work and conflict handling |
| Couchbase Lite (`cbl` 4.0.0) | Apache-2.0 | Viable document sync; different query model; 153 stars |
| ElectricSQL | Apache-2.0 | No first-class Dart client; Postgres→HTTP shapes |
| Isar | Apache-2.0 | Last push 2025-06 — stalled |
| Hive | Apache-2.0 | Last push 2024-06 — stalled |
| Realm | Apache-2.0 | 2025-10; hosted sync strategy in flux — **UNVERIFIED**, do not bet on it |

---

## 4. Gamification, heatmap and charts

| Need | Candidate | Licence | Stars | Status | Verdict |
|---|---|---|---|---|---|
| Heatmap | `contribution_heatmap` 0.6.0 | BSD-3 | 15 | 2026-07 | Optional adapt |
| Heatmap | `flutter_heatmap_calendar` 1.0.5 | MIT | 62 | 2024-07 | Stale |
| Heatmap | `heatmap_calendar` 1.2.8 | MIT | 51 | 2020 | Avoid |
| Charts | https://github.com/imaNNeo/fl_chart | MIT | 7,595 | 2026-12 | **Reuse** |
| Charts | https://github.com/entronad/graphic | MIT | 1,792 | 2026-02 | Alternative |
| Charts | Syncfusion | **Proprietary** | 1,787 | 2026-11 | Avoid for core |
| Quest/XP | `flutter_quests_kit` 0.2.0 | — | — | 2026-11 | Too new / narrow — **build** |
| Quest/XP | `gamification` 0.0.3 | — | — | 2023 | **Avoid** |
| Streaks | `streak_calculator` 1.0.0 | — | — | 2026-01 | Trivial to build; not adopted |

**Reference implementations (design only):**

| Project | Licence | Stars | Constraint |
|---|---|---|---|
| Habitica | Code **GPL-3.0**; assets **CC-BY-NC-SA 3.0** | 14,363 | Assets are non-commercial — do not reuse |
| Loop Habit Tracker | **GPL-3.0** | 10,504 | Do not copy |

**Recommendation:** build the heatmap as a `CustomPainter` (365 cells, testable, no dependency). Use `fl_chart` for trend charts.

---

## 5. AI integration

| Need | Package / mechanism | Licence | Status | Notes |
|---|---|---|---|---|
| Share prompt | `share_plus` 13.3.1 | BSD-3 | Active | Native share sheet |
| Receive plan | `receive_sharing_intent` 1.9.0 | Apache-2.0 | 2026-06 | Android `ACTION_SEND`; iOS needs a Share Extension + App Group; **SPM-only** |
| File import | `file_picker` 13.6.1 | MIT | 2026-12 | Optional paste/file fallback |
| Direct AI SDK | `google-generative-ai-dart` | Apache-2.0 | **ARCHIVED** | Do not use |
| Later: MCP | Remote MCP server | — | — | See below |

**Verified reality check**

- There is **no documented app-to-app API** for ChatGPT/Gemini/Claude to push a plan into Streax. The reliable v1 is user-mediated: export a structured prompt → user pastes into the assistant → assistant returns JSON → user shares/pastes it back.
- **Claude:** custom connectors via remote MCP are available on Free/Pro/Max/Team/Enterprise (Free = one connector). Verified.
- **ChatGPT:** custom MCP servers are documented for **Business/Enterprise/Edu on web**, with the Apps SDK in preview. Verified. Consumer Plus coverage is not documented.
- **Gemini:** consumer-app third-party MCP support is **UNVERIFIED**; Gemini CLI supports MCP, which is a different surface.

**Plan JSON** is the real integration contract; the transport (share sheet, paste, MCP) is replaceable. Version it (`schemaVersion`) from day one.

---

## 6. Supporting libraries

| Purpose | Package | Licence | Stars | Status | Complexity |
|---|---|---|---|---|---|
| Background work | `workmanager` 0.10.10 | MIT | 1,029 | 2026-09 | Low |
| Notifications | `flutter_local_notifications` 23.0.4 | BSD-3 | 2,670 | 2026-12 | Medium |
| Secure storage | `flutter_secure_storage` 11.2.0 | BSD-3 | 1,291 | 2026-12 | Low |
| State management | `flutter_riverpod` 3.5.0 | MIT | 7,439 | 2026-11 | Low |
| Routing | `go_router` 18.2.0 | BSD-3 | (flutter.dev) | 2026-12 | Low |
| Serialization | `json_annotation` 4.12.0 / `json_serializable` 6.15.2 | BSD-3 | — | 2026 | Low |
| Testing | `mocktail` 1.0.5 | MIT | — | 2026-04 | Low |
| Crash reporting | `sentry_flutter` (MIT, version pinned at install) | MIT | 880 (dart repo) | 2026-12 | Optional |

**Avoid:** `flutter_background_service` (305 stars, last release 2024-12, **229 open issues**, no LICENSE file found — licence UNVERIFIED). Unsuitable for a health app.

**Verified platform constraints**

- `WorkManager` periodic work minimum interval is **15 minutes**.
- iOS `BGAppRefreshTask` is **opportunistic** — iOS decides whether/when it runs.
- Android 13+ requires `POST_NOTIFICATIONS`; habit reminders do not need exact alarms.

---

## 7. Cross-cutting requirements

### 7.1 Duplicate records

1. Prefer Health Connect `aggregate()` for cumulative types — it de-duplicates across sources by priority list.
2. Deduplicate imported samples on `(type, uuid | clientRecordId, start, end, dataOrigin)`.
3. Use **deterministic IDs** for derived rows (e.g. `uuidv5(user_id + local_date)`) so repeated computation on multiple devices converges to the same row.
4. XP is an append-only ledger with `UNIQUE(user_id, source_type, source_id)`.
5. Manual entries are excluded from step totals where the platform allows it, and labelled in the UI.

### 7.2 Battery

- Never sample the accelerometer continuously.
- Rely on Health Connect's batched on-device counter (≤1 write/min) and read with change tokens.
- Background sync every 30–60 minutes + on foreground; foreground reads are much cheaper than background quota.
- A foreground service only if live workout tracking is added later.

### 7.3 Privacy

- **Sync daily aggregates only** (steps, active minutes, workout count/minutes, distance, energy). Raw samples remain on-device.
- Health Connect data must not be used for advertising; Play Data Safety must reflect actual practice.
- Community features see aggregates only — never raw health data.

---

## 8. Explicitly unverified

- Star/issue counts (2026-12-11 snapshot).
- Syncfusion exact Community Licence thresholds.
- `flutter_background_service` licence (LICENSE 404).
- `simple_heatmap_calendar` licence (not found on `main`).
- Gemini consumer-app MCP support.
- Per-brand Health Connect write behaviour (Fitbit/Garmin/Samsung).
- PowerSync Cloud pricing/limits and Supabase free-tier quotas in detail.
- `free-exercise-db` image provenance: the repo declares **Unlicense**, but the data derives from `wrkout/exercises.json`; the images may carry CC-BY-SA attribution obligations. Verify before shipping assets.
- Health Connect background quota values are package measurements, not published constants.

---

## 9. Sources

- GitHub REST API repository metadata and repository LICENSE files (fetched 2026-12-11).
- pub.dev package API: versions, SDK constraints, dependency constraints.
- Android Developers: Health Connect read data, migration from Fit, publish/declare access, data types, PeriodicWorkRequest.
- Apple Developer Documentation: `enableBackgroundDelivery(for:frequency:)`, `com.apple.developer.healthkit.background-delivery`, `HKObserverQuery`, `CMPedometer.queryPedometerData`, `BGAppRefreshTask`.
- Supabase docs: architecture; partners — PowerSync.
- PowerSync docs: licensing terms, service licence announcement (2026-11-03), Supabase integration, Drift/ORM support, Sync Streams overview/quickstart, self-hosting.
- Anthropic Help Center: custom connectors using remote MCP.
- OpenAI Help Center / Developers: Apps SDK, connecting custom MCP servers.
- `health` package README (v14.0.0), PowerSync `supabase-todolist-drift` demo `pubspec.yaml`.
