# CommandZero agent skills

Reusable skills for coding agents, with workflows for Codex and Copilot PR reviews,
continuous improvement, and repository standards.

## Install

Install [Node.js](https://nodejs.org/) with npm, then use the
[skills CLI](https://github.com/vercel-labs/skills) to select skills and agents:

```bash
npx skills@latest add commandzero/agent-skills --global
```

Install all 4 skills for Codex and Claude Code:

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
| [dash](skills/dash/SKILL.md) | Triage PRs, diagnose CI failures and draft contributor replies without posting. | Read access to the requested repositories and checks. |
| [cpr-loop](skills/cpr-loop/SKILL.md) | Run the Copilot Review Loop and verify final CI. | Bash, Git, authenticated GitHub CLI, `tq`, and Copilot code review access. |
| [codex-review](skills/codex-review/SKILL.md) | Run Codex Review and verify final CI. | Bash, Git, authenticated GitHub CLI, `tq`, and the Codex connector for the repository. |
| [kaizen](skills/kaizen/SKILL.md) | Track actionable unresolved issues and retain reusable corrections, preferences, and decisions. | Write access to user-level memory. |
| [repo-man](skills/repo-man/SKILL.md) | Apply standards, audit repositories, and [close out a PR thread](skills/repo-man/references/close-out-thread.md). | Your own standards bundle and its validation tools. Uses `okf` when no bundle validator is supplied. |

Review helpers use [GitHub CLI](https://cli.github.com/) and
[tq](https://github.com/commandzero/tq).
The installation includes workflow instructions and supporting files.
It does not install those tools or a private standards bundle.

## Use

In Codex, invoke a skill with `$dash`, `$cpr-loop`, `$codex-review`, `$kaizen`, or `$repo-man`.
In Claude Code, use `/dash`, `/cpr-loop`, `/codex-review`, `/kaizen`, or `/repo-man`.
Agents can also select these skills when their descriptions match the task.

Install either review skill independently or both together. Use `$cpr-loop` for
GitHub Copilot and `$codex-review` for Codex. For generic review requests, you
can record your preferences by PR base owner in `~/.agents/review-routing.md`.
The base owner is the upstream organization when submitting from a fork.

If you used the combined skill, move Codex calls to
`skills/codex-review/scripts/review.sh`. The CPR-loop dispatcher and its legacy
entry points now use Copilot exclusively. Neither skill falls back to the other.

Each skill has shared YAML frontmatter in `SKILL.md`.
Codex UI metadata lives in `agents/openai.yaml` inside each skill directory.

## Validate locally

With Bash 3.2+, [tq](https://github.com/commandzero/tq) 0.5.0, and ShellCheck
on `PATH`, run from the checkout root:

```bash
bash scripts/preflight.sh
```

This checks skill frontmatter and Codex UI metadata, runs Bash syntax checks
and ShellCheck, tests both review providers with local `gh`
and `rtk` stubs, and exercises cleanup using temporary Git repositories. The preflight requires no network access or GitHub credentials. GitHub
handles live review delivery and PR state.

To smoke-test distribution, install a copy from the candidate checkout into
a temporary project with the same [skills CLI](https://github.com/vercel-labs/skills)
used above. The first invocation may download the CLI from npm.

```bash
(
  set -e
  source_dir=$PWD
  smoke_dir=$(mktemp -d)
  trap 'rm -rf -- "$smoke_dir"' EXIT
  cd "$smoke_dir"
  export DISABLE_TELEMETRY=1
  npx --yes skills@latest add "$source_dir" --copy --agent codex claude-code --skill '*' --yes
  npx --yes skills@latest list --agent codex claude-code
  bash .agents/skills/cpr-loop/scripts/copilot-review-test.sh
  bash .agents/skills/codex-review/scripts/codex-review-test.sh
)
```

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
