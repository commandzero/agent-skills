# Codex Rules

Use this reference when Codex needs persistent execution permissions for the `cpr-loop` helper scripts.

The command-prefix format and restart behavior follow [OpenAI's rules documentation](https://learn.chatgpt.com/docs/agent-configuration/rules). Prefer the direct dispatcher path; it already handles RTK internally.

## Rule Location

Codex reads persistent command approval rules from rule files under:

```text
~/.codex/rules/
```

The default user rule file is commonly:

```text
~/.codex/rules/default.rules
```

Add rules there, or to another rules file loaded by the user's Codex configuration. Start a new Codex session after editing rules so the permission set is refreshed.

## Skill Path Resolution

Resolve the skill directory at runtime. Do not hard-code a host-specific install path in the skill instructions or shared examples.

Use the absolute installed skill directory for `<skill_dir>`. If `<skill_dir>` is a symlink, also resolve its real location and add the same script rules for `<skill_real_dir>`.

Examples:

```bash
skill_dir="<absolute path to the discovered cpr-loop skill directory>"
skill_real_dir="$(realpath "$skill_dir")"
```

For example, if the discovered path is `/home/alex/.agents/skills/cpr-loop` and it resolves to `/opt/shared/skills/cpr-loop`, allow-list scripts under both paths.

## Script Rules

The examples cover the shared dispatcher for Codex and Copilot. If you only use the legacy Copilot entry point, substitute `copilot-review.sh` for `review.sh`. Keep the permission scoped to the command you actually invoke.

Prefer allowing the packaged helper scripts by absolute path. Do not allow broad prefixes such as `python3`, `bash`, `zsh`, or the whole skill directory.

Add rules for the discovered skill directory:

```text
prefix_rule(pattern=["<skill_dir>/scripts/review.sh"], decision="allow")
```

If the skill directory is symlinked, also add:

```text
prefix_rule(pattern=["<skill_real_dir>/scripts/review.sh"], decision="allow")
```

Do not use `~` in the rule pattern; Codex matches the command argv prefix literally.

## Optional RTK-Wrapped Rules

If the local workflow runs helper scripts through `rtk proxy`, add the RTK-wrapped equivalents as separate rules:

```text
prefix_rule(pattern=["rtk", "proxy", "<skill_dir>/scripts/review.sh"], decision="allow")
```

Only add the RTK rules if the top-level command really starts with `rtk`; they do not replace the direct script rules. If the skill directory is symlinked, add RTK-wrapped rules for both `<skill_dir>` and `<skill_real_dir>`.

## Related GitHub Commands

The helper scripts call `gh` and `tq` internally, so the script rules above are usually enough for review request, wait, verification, and thread resolution. The skill also uses direct `gh` commands during preflight and PR selection. Useful narrow rules are:

```text
prefix_rule(pattern=["gh", "auth", "status"], decision="allow")
prefix_rule(pattern=["gh", "repo", "view"], decision="allow")
prefix_rule(pattern=["gh", "pr", "view"], decision="allow")
prefix_rule(pattern=["gh", "pr", "list"], decision="allow")
prefix_rule(pattern=["gh", "pr", "create"], decision="allow")
```

Keep these scoped to the command families the skill needs. Do not add a blanket `gh` rule.

## Safety Notes

- Never add a rule for destructive commands such as `rm`, `git reset --hard`, or broad shells.
- Prefer script-specific absolute-path rules over interpreter rules.
- If Codex still asks for approval after adding a rule, compare the requested command argv with the pattern exactly; shell wrappers and `rtk` change the prefix.
