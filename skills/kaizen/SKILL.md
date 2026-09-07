---
name: kaizen
description: Always track execution issues in user-level memory from any skill or tool, and learn durable lessons from user corrections, preferences, decisions, and access failures.
---

# Kaizen

Kaizen (改善) is a Japanese business philosophy that translates to "continuous improvement" or "change for the better". This skill aims for small incremental changes eliminating waste (muda 無駄), overburdening work (muri 無理) and inconsistent work (mura 斑).

Kaizen automatically tracks execution issues in user-level memory and maintains durable lessons in a shared knowledge bundle. Choose the route that matches the trigger; each has its own storage and reading rules.

## Local artifact root

Store all Kaizen artifacts under `~/.agents/memory/kaizen/`. Resolve `~` from the user's home directory, never from the current directory, repository, workspace, or skill installation. This root is shared across repositories. Repository instructions must not redirect it to a repository-local path. If it is unavailable, report the access failure; do not fall back to another location.

## Automated issue tracking

When any skill or tool encounters an unexpected tool/API error, permission failure, timeout, broken instruction, or incorrect result, automatically follow [the issue-reporting instructions](references/issues.md). Append a short report to `~/.agents/memory/kaizen/issues/{topic}.md`. Do not wait for the user to request a report. This applies to third-party skills, personal skills, and work outside a skill; the failing skill does not need its own logging instructions.

Append without reading the tracker. Optionally inspect only its last 100 lines to avoid a recent duplicate. Do not load the shared knowledge bundle, search old reports, or reread the tracker to verify an append. Continue useful work after recording the issue. Expected workflow states and ordinary review feedback are not execution failures.

## Durable lessons

Use this route for user corrections, remembered preferences, decisions, and reusable access lessons. An execution report alone does not require promoting a lesson. Promote verified, reusable findings when they would change future behavior; keep individual incidents in the user-level tracker.

1. Read `~/.agents/memory/kaizen/index.md` first and follow the relevant links. If it is missing and persistence is needed, read [the initialization guide](references/init.md) before creating the bundle; if it is unreadable, use the issue-reporting route for the access failure and continue useful work.
2. Apply the user's current correction, preference, or decision immediately. Search for an existing concept before adding one.
3. Record reusable knowledge in the smallest matching concept:
   - correction: previous behavior and corrected behavior
   - preference or standard: what to do and its scope
   - decision: chosen option, rationale, and constraints
   - access lesson: resource, operation, error class, cause if known, and safe workaround
4. Before creating or restructuring lesson documents, read [the OKF reference](references/open-knowledge-format.md). Preserve useful context and unknown frontmatter; never store secrets, tokens, or raw sensitive data.
5. Link new concepts from the nearest `index.md`, update an existing `log.md` when the bundle uses one, and re-read changed lesson files. Done means the current instruction was followed and the lesson is discoverable from the bundle index, or the blocking access failure is clearly reported. This read-back rule does not apply to execution trackers.
