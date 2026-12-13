# ADR 0001 — Local-first sync with PowerSync, Drift and Supabase

- **Status:** Accepted
- **Date:** 2026-12-13
- **Deciders:** project owner
- **Supersedes:** none
- **Related:** [implementation plan](../implementation-plan.md) §3, §4, §8.3; [inventory](../open-source-inventory.md) §3

## Context

StreaX must work offline, stay responsive on mid-range Android devices, and sync quests, XP, streaks and challenge progress across devices without us writing a reconciliation engine. Data is relational (quests reference plans, attempts reference quests, challenges reference members), so a document store or a blob-per-row sync would push merge logic into the app.

Constraints that shaped the choice:

- No self-hosted backend team; the sync backend must be operable by one person.
- Health data must not leave the device in raw form (see ADR 0002).
- Android-first, iOS deferred but structurally possible later.
- Licences must permit commercial use.

## Decision

Use a local-first stack:

| Layer | Choice | Licence |
|---|---|---|
| Local database | Drift (`drift` 2.36.0) over SQLite | MIT |
| Local database, async bridge | `drift_sqlite_async` 0.3.1 | MIT |
| Sync client | `powersync` 2.6.5 | Apache-2.0 |
| Sync service | PowerSync Service | Apache-2.0 (since 2026-11-03) |
| Backend | Supabase (Postgres, Auth, RLS) via `supabase_flutter` 2.18.4 | Apache-2.0 |

Compatibility was verified rather than assumed: `drift_sqlite_async 0.3.1` accepts `drift >=2.28 <3.0`, and `powersync 2.6.5` requires `sqlite_async ^0.14.4`, which resolves at `0.14.8`. The resolved graph installs together.

## Consequences

Constraints this imposes on the schema and code — all discovered from vendor documentation, not guessed:

1. Every synced table needs `id text` as primary key. No integer or composite PKs on synced tables.
2. Sync Streams (`config.edition: 3`) reject `GROUP BY`, `ORDER BY` and `LIMIT` in the stream definition. Filtering must be expressible as plain predicates over synced columns.
3. The replication role needs `BYPASSRLS`; Row Level Security is not enforced on the replication read path. RLS still protects the PostgREST/Auth paths, so the app never reads business data directly through PostgREST — only through PowerSync.
4. Derived rows (aggregates, snapshots) are written with deterministic UUIDv5 IDs so two devices computing the same aggregate converge instead of duplicating.
5. There is no `user_stats` table. XP and level are derived from the append-only `xp_ledger`, so counters cannot drift between devices.
6. Migrations are two-sided: Drift schema migrations on device, SQL migrations on Postgres, with a parity check in CI (see plan §4.6).

## Alternatives considered

- **Firebase Firestore** — no relational queries, weak offline conflict semantics for counters, vendor lock-in, and rules language is not SQL.
- **Supabase realtime only** — no offline queue; every read would need custom caching.
- **Custom REST + last-write-wins** — reintroduces the reconciliation engine this decision avoids.
- **ElectricSQL** — viable, but the PowerSync/Drift/Supabase path was the one verified end to end against current package constraints.

## Reversal cost

The sync layer sits behind repository interfaces (plan §2.5). Replacing PowerSync means reimplementing one adapter plus the stream definitions; domain and UI code do not change.
