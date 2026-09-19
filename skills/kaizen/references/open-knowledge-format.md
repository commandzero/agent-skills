# Open Knowledge Format (OKF)

Use this reference when reading or changing durable lessons in `~/.agents/memory/kaizen`. The shared lesson store is a provider-neutral OKF knowledge bundle. It is a directory of linked Markdown documents that agents can inspect, update, diff, and share. This reference summarizes Google Cloud's OKF v0.2. Consult the [official specification](https://github.com/GoogleCloudPlatform/knowledge-catalog/blob/main/okf/SPEC.md) when a less common feature matters.

## Issue trackers and lessons

[Automated issue tracking](issues.md) keeps actionable unresolved reports under `~/.agents/memory/kaizen/issues/`. The `issues/` directory is excluded from the OKF lesson bundle. Do not apply concept frontmatter, index updates, or newest-first log ordering to execution trackers. Follow the issue reference for targeted update and removal checks. Routine reporting does not require reading or initializing this bundle.

When an incident yields a verified, reusable lesson, record that lesson through the [durable-lesson route](../SKILL.md#durable-lessons). Remove the issue once its fix is verified; apply the OKF rules below only to the durable lesson.

## Bundle shape

```text
kaizen/
├── index.md                 # canonical entry point for this bundle
├── log.md                   # optional newest-first update history
├── preferences.md           # concept document
├── decisions/
│   ├── index.md             # directory listing
│   └── example.md           # concept document
└── references/              # optional convention for supporting material
```

The bundle may be nested or distributed as a Git repository, archive, or directory. `index.md` and `log.md` are reserved at every level: they are listings and update history, not concept documents. Other `.md` files within the declared lesson bundle are concepts; execution trackers are excluded. An index is a progressive-disclosure map, so link each concept with a relative Markdown link and a short description. In this bundle, `~/.agents/memory/kaizen/index.md` is the canonical root entry point even though OKF treats root indexes as optional.

## Concept documents

Each concept is UTF-8 Markdown with YAML frontmatter at the top and a Markdown body after the closing `---`. `type` is the only required frontmatter key; use a descriptive, provider-neutral value. For Kaizen, useful types include `correction`, `preference`, `standard`, `decision`, and `access-lesson`.

Recommended fields are:

- `title`: human-readable name.
- `description`: one-sentence summary used by indexes and previews.
- `tags`: short cross-cutting labels such as `writing`, `tooling`, `permissions`, or a provider name.
- `status`: local lifecycle such as `active` or `superseded`.
- `generated`: who or what wrote the document and when.
- `verified`: who confirmed it and when, when confirmation exists.
- `sources`: materials supporting the concept, when applicable.

Preserve unknown frontmatter fields when editing. Timestamps use ISO 8601 with an explicit UTC offset. Actor values follow the OKF convention: `human:<id>` for people, `process:<id>` for automated processes, and `<producer>/<version>` for agents or tools. Do not put secrets, access tokens, private keys, or raw sensitive error payloads in a concept.

Prefer a small, structured body:

```markdown
---
type: decision
title: Example: retain provider-neutral memory
description: Shared lessons live in one Markdown bundle readable by every provider.
tags: [example, interoperability]
status: active
generated:
  by: human:example
  at: 2026-01-01T00:00:00Z
---

# Decision

Keep durable lessons in the shared bundle rather than in provider-specific memory.

# Rationale

Any agent can read and update the same source of truth.
```

## Kaizen conventions

### Tool entries

Count Markdown body words, excluding YAML frontmatter and headings. A body of 100 words or fewer belongs in `tools/index.md`. A body of 101 words or more gets a `tools/<tool>.md` concept linked from the index.

Keep one durable lesson per concept when that makes it easy to find and revise. Update the existing concept when the new information refines it; create a new concept when it is genuinely distinct. For a correction, state the old behavior, the corrected behavior, and the scope. For a preference or standard, state the desired behavior and any exceptions. For a decision, state the choice, rationale, and constraints. For an access lesson, state the environment, resource, operation, failure class, safe workaround, and whether user approval is required; omit credentials and machine-specific secrets.

Use relative links within the bundle. When adding a concept, make it reachable from the nearest index and keep index descriptions aligned with the concept's `description`. If the bundle has `log.md`, add a concise newest-first entry with the date and linked concept. Keep the user's explicit wording and current instruction authoritative when older knowledge conflicts. Mark superseded concepts rather than silently erasing useful history.
