# CommandZero agent skills

Reusable skills for coding agents, with workflows for Copilot PR reviews,
continuous improvement, and repository standards.

## Install

Install [Node.js](https://nodejs.org/) with npm, then use the
[skills CLI](https://github.com/vercel-labs/skills) to select skills and agents:

```bash
npx skills@latest add commandzero/agent-skills --global
```

Install all 3 skills for Codex and Claude Code:

```bash
npx skills@latest add commandzero/agent-skills --global --agent codex claude-code --skill '*' --yes
```

List available skills without installing:

```bash
npx skills@latest add commandzero/agent-skills --list
```

To install one skill, add `--skill kaizen` or another name from the table below.
The `--global` option makes skills available across projects.
Omit it for a project installation.

The installer reads the `skills/` directory directly from GitHub.
This repository does not require a separate npm package or build step.

## Skills

| Skill | Purpose | Requirements |
| --- | --- | --- |
| [cpr-loop](skills/cpr-loop/SKILL.md) | Reuse Copilot reviews, address feedback, and verify the current commit and unresolved threads. | Bash, Git, authenticated GitHub CLI, `tq`, and access to Copilot PR reviews. RTK is optional for the helper. |
| [kaizen](skills/kaizen/SKILL.md) | Track actionable unresolved issues and retain reusable corrections, preferences, and decisions. | Write access to user-level memory. |
| [repo-man](skills/repo-man/SKILL.md) | Apply adopted standards, audit repositories, and maintain shared guidance. | Your own standards bundle and its validation tools. Uses `okf` when no bundle validator is supplied. |

Copilot review helpers use [GitHub CLI](https://cli.github.com/) and
[tq](https://github.com/commandzero/tq).
The installation includes workflow instructions and supporting files.
It does not install those tools or a private standards bundle.

## Use

In Codex, invoke a skill with `$cpr-loop`, `$kaizen`, or `$repo-man`.
In Claude Code, use `/cpr-loop`, `/kaizen`, or `/repo-man`.
Agents can also select these skills when their descriptions match the task.

Each skill has shared YAML frontmatter in `SKILL.md`.
Codex UI metadata lives in `agents/openai.yaml` inside each skill directory.

## Local memory

Kaizen and repo-man keep their artifacts in user-level directories across all
repositories, regardless of where the skills are installed:

| Skill | Location |
| --- | --- |
| Kaizen lessons | `~/.agents/memory/kaizen/` |
| Kaizen execution reports | `~/.agents/memory/kaizen/issues/` |
| Repo-man standards | `~/.agents/memory/repo-man/` |
| Repo-man audit reports | `~/.agents/memory/repo-man/reports/` |

Kaizen can initialize its lesson bundle when needed.
Repo-man reads your existing standards and asks for their location if unavailable.
Local memory is separate from this public skill collection.

## License

[MIT](LICENSE.md). Copyright 2026 CommandZero.
