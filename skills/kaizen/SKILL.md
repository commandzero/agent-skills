---
name: kaizen
description: Track actionable unresolved issues in user-level memory, and learn durable lessons from user corrections, preferences, decisions, and access failures.
---

# Kaizen

Kaizen (改善) is a Japanese business philosophy that translates to "continuous improvement" or "change for the better". This skill aims for small incremental changes eliminating waste (muda 無駄), overburdening work (muri 無理) and inconsistent work (mura 斑).

Kaizen keeps an actionable backlog in user-level memory and maintains durable lessons in a shared knowledge bundle. Choose the route that matches the trigger; each has its own storage and reading rules.

## Local artifact root

Store all Kaizen artifacts under `~/.agents/memory/kaizen/`. Resolve `~` from the user's home directory, never from the current directory, repository, workspace, or skill installation. This root is shared across repositories. Repository instructions must not redirect it to a repository-local path. If it is unavailable, report the access failure; do not fall back to another location.

## Automated issue tracking

After reasonable recovery within the task's authorization, record an issue only if a concrete defect remains and a future change to instructions, tooling, configuration, or access could prevent recurrence or unblock work. Follow [the reporting criteria and backlog procedure](references/issues.md). This applies to any skill or tool, including work outside a skill. Record qualifying issues without waiting for a logging request.

Routine retries, corrected agent mistakes, expected permission checks, and successfully fixed problems do not belong in the backlog. A `workaround` label alone does not justify a report. Keep unresolved issues at `~/.agents/memory/kaizen/issues/{topic}.md`; remove entries when their fix is verified.

## Durable lessons

Use this route for user corrections, remembered preferences, decisions, and reusable access lessons. An execution report alone does not require promoting a lesson. Promote verified, reusable findings when they would change future behavior; keep only actionable unresolved incidents in the tracker. A resolved incident may justify a durable lesson when it establishes a non-obvious, reusable rule; routine recovery does not.

1. Read `~/.agents/memory/kaizen/index.md` first and follow the relevant links. If it is missing and persistence is needed, read [the initialization guide](references/init.md) before creating the bundle; if it is unreadable, report the access failure to the user and continue useful work. Apply the reporting criteria before logging it.
2. Apply the user's current correction, preference, or decision immediately. Search for an existing concept before adding one.
3. Record reusable knowledge in the smallest matching concept:
   - correction: previous behavior and corrected behavior
   - preference or standard: what to do and its scope
   - decision: chosen option, rationale, and constraints
   - access lesson: resource, operation, error class, cause if known, and safe workaround
4. Before creating or restructuring lesson documents, read [the OKF reference](references/open-knowledge-format.md). Preserve useful context and unknown frontmatter; never store secrets, tokens, or raw sensitive data.
5. Link new concepts from the nearest `index.md`, update an existing `log.md` when the bundle uses one, and re-read changed lesson files. Done means the current instruction was followed and the lesson is discoverable from the bundle index, or the blocking access failure is clearly reported. This read-back rule does not apply to execution trackers.
