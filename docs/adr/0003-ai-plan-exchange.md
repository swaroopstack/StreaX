# ADR 0003 — AI plans are exchanged as validated files, not live API calls

- **Status:** Accepted
- **Date:** 2026-12-13
- **Deciders:** project owner
- **Related:** [implementation plan](../implementation-plan.md) §6, §8.5; [inventory](../open-source-inventory.md) §5

## Context

The useful AI feature is not chatting inside the app. It is turning "help me build a 4-week habit plan" into real quests with measurable targets. That needs a language model, but shipping our own AI backend would mean:

- storing user health summaries and goals on a server we then have to secure;
- paying per request and handling outages;
- picking a vendor on the user's behalf;
- taking on prompt-injection and model-behaviour risk inside the app.

Users already have capable assistants (Claude, ChatGPT, Gemini). Custom MCP connectors exist, but availability is uneven: Claude free tier allows one connector, ChatGPT custom MCP is limited to Business/Enterprise/Edu web, and Gemini consumer support was not verified.

## Decision

Version 1 uses a file-based exchange protocol and no network AI calls from the app:

1. **Export** — the app produces a structured prompt containing the user's goals, available days, equipment, constraints and the quest DSL reference. The user shares it with their own assistant via `share_plus` or the system share sheet.
2. **Import** — the assistant replies with a plan document. The app reads it through `receive_sharing_intent`, validates it strictly, shows a preview diff, and only then writes quests to the database.
3. **Closed DSL** — the plan format accepts a closed set of quest types and metrics. No expression evaluation, no arbitrary code, no free-text instructions executed by the app. Unknown fields reject the import.
4. **Deterministic IDs** — imported quests receive UUIDv5 IDs derived from the plan content so re-importing the same plan is idempotent.

No MCP server, no AI backend, no in-app model SDK in v1.

## Consequences

- Zero AI cost and zero AI data retention for us; the user chooses their assistant and sees exactly what is shared.
- Works offline after the assistant step, and keeps the app store review surface small.
- The UX is a share-sheet round trip rather than a chat panel. This is a deliberate v1 trade-off.
- Import validation is now security-critical: it is the boundary between untrusted text and our database. Tests must cover malformed, oversized and hostile plans.
- MCP support can be added later behind the same import validator, without changing the plan format.

## Alternatives considered

- **Direct OpenAI/Anthropic calls** — requires a backend key, cost control and a privacy story for health summaries.
- **Local on-device model** — APK size and device-class performance make it unsuitable for v1.
- **MCP connector as the v1 path** — client support is still too uneven to promise it to every user.
