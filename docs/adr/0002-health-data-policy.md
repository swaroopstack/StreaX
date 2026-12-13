# ADR 0002 — Health data stays on device except consented daily aggregates

- **Status:** Accepted
- **Date:** 2026-12-13
- **Deciders:** project owner
- **Related:** [implementation plan](../implementation-plan.md) §3, §8.1; [inventory](../open-source-inventory.md) §2

## Context

Quests, streaks and challenges need step counts, active minutes and workout counts. That data is sensitive: it can reveal location patterns, sleep and medical conditions. Google Play requires a **Health apps declaration** for any app reading Health Connect, and the declared rationale must match the published privacy policy.

Two failure modes to avoid:

1. Uploading raw samples because it is the easy path, then owing users a deletion story for data we never needed.
2. Per-device watch integrations that multiply maintenance and duplicate the same activity from phone and watch.

## Decision

1. Integrate with **Health Connect** on Android (HealthKit on iOS later) through the `health` package. Do not integrate with individual watch vendors.
2. Read data on device, reduce it to **daily aggregates**, and store the aggregates in the local database.
3. Sync only the aggregates. Raw samples — heart rate series, per-workout GPS, sleep stages — never leave the device and are never stored by the app beyond the reduction step.
4. Require explicit, revocable consent before the first read, with a plain-language explanation of what is read and why.
5. Deduplicate at ingestion: one activity record per (source, day, metric) so phone and watch do not double-count.
6. Ship the Health apps declaration with a privacy policy whose wording matches the in-app rationale.

Background reads respect the Health Connect quota (~1,000 reads per 15 minutes) and run through `workmanager` 0.10.10 at a low, user-visible cadence.

`health` 14.0.0 requires compileSdk 37, AGP 9.1.0+ and Gradle 9.3.1+, which conflicts with some plugin baselines. Phase 0 resolves this spike; `health` 13.3.2 is the fallback and does not change this ADR.

## Consequences

- Offline-first behaviour is unchanged: aggregates are ordinary local rows and sync like any other table.
- Cross-device analytics are available without shipping raw health data.
- Some future features (e.g. intraday heart-rate charts) are out of scope by design. Adding them requires a new ADR and a new consent surface.
- Users who deny Health Connect still get a usable app: manual quests, plans and XP do not depend on health data.

## Alternatives considered

- **Google Fit APIs** — being retired in 2026; not a viable baseline.
- **Vendor SDKs (Fitbit, Garmin, Samsung Health)** — per-device auth, review and maintenance, and duplicated activity.
- **Uploading raw samples to the backend** — rejected: unnecessary exposure, larger sync payloads, heavier deletion obligations.
