# Seed the Kaizen lesson bundle

Use this guide when a durable lesson needs persistence and `~/.agents/memory/kaizen/index.md` is missing, or when the user requests shared-bundle initialization. Read [the OKF reference](open-knowledge-format.md) before writing lesson files.

[Automated issue tracking](issues.md) works without this bundle. Create only the user-level tracker when an issue meets the reporting criteria. Do not seed the shared bundle, create an empty tracker, or add execution reports to its indexes as part of routine issue reporting.

## Create the topic layout

Keep the root index small. Give each major topic its own directory and its own index. Keep `preferences.md` at the root because it is the cross-topic map of tool and working preferences.

```text
~/.agents/memory/kaizen/
├── index.md
├── preferences.md
├── tools/
│   ├── index.md             # short tool rules and links to long ones
│   └── <tool>.md            # only for a long tool rule
├── corrections/
│   └── index.md
├── decisions/
│   └── index.md
├── standards/
│   └── index.md
└── access/
    └── index.md
```

Add a topic directory when the knowledge needs a distinct home. Do not create empty concept files just to fill the tree.

## Seed the root index

`index.md` is an OKF directory listing, not a concept document. It has no frontmatter. Start with this shape and keep its links relative:

```markdown
# Kaizen

Shared preferences, standards, decisions, corrections, and access lessons for every agent and provider. Kaizen keeps actionable unresolved issues in `issues/` under this user-level root. Exclude that backlog from the OKF lesson bundle.

## Preferences

* [Tool preferences](preferences.md) - How to choose and use preferred tools.

## Topics

* [Tools](tools/) - One concept document per tool.
* [Corrections](corrections/) - User corrections that should persist.
* [Decisions](decisions/) - Choices, rationale, and constraints.
* [Standards](standards/) - Rules for recurring work.
* [Access](access/) - Reusable permission and access lessons.
```

Each topic index follows the same pattern. Link every concept it contains and copy the concept's `description` into the link text or trailing summary.

## Seed preferences and tool concepts

Create `preferences.md` as a `type: preference` concept. Explain the user's selection rules, then link to tool entries. Keep short rules in `tools/index.md`; use a separate concept only when the [tool-entry length rule](open-knowledge-format.md#tool-entries) requires one. Start with `rtk`, `rg`, `tq`, `ys`, and Codex-managed editing when those preferences are in scope.

Use this shape for `preferences.md`:

```markdown
---
type: preference
title: Tool preferences
description: User preferences for selecting and using command-line and editing tools.
tags: [preferences, tools]
status: active
---

# Tool preferences

Use the linked tool rule that matches the task.

* [RTK](tools/rtk.md) - Use for supported commands and check its rewrite support first.
* [ripgrep](tools/rg.md) - Use for searching files and text.
* [tq](tools/tq.md) - Use for JSON and YAML queries.
* [Tools](tools/) - Short rules, including `ys`.
* [Codex-managed editing](tools/apply-patch.md) - Use Codex's exposed file-edit tool.
```

A dedicated tool concept holds the detail that pushed a rule past the threshold. Keep shorter rules in the tools index.

## Seed the topic indexes

Create the topic `index.md` files even when they have no concepts yet. Keep them short:

```markdown
# Tools

* [RTK](rtk.md) - Use the token-saving command wrapper for supported commands.
* `ys` - Use for YAML schema validation.
```

When a concept is added, link it from the nearest topic index and the root index when it is important enough to discover directly. If the bundle has `log.md`, add a newest-first entry for the initialization and later changes.

## Finish the seed

Read the root index and every new index back. Check that each link resolves, every concept has YAML frontmatter with `type`, and `tools/index.md` lists every seeded tool. Keep the user's explicit instructions authoritative. Do not add guessed preferences or copy secrets into the bundle. The seed is complete when the root index discovers all initial topics and the tool preference map reaches every tool rule.
