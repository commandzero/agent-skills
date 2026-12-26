# Cursor Rules

Use this reference when Cursor CLI needs persistent execution permissions for the `cpr-loop` helper scripts.

## Rule Location

Cursor CLI stores persistent permissions in:

```text
~/.cursor/cli-config.json
```

The relevant fields are:

```json
{
  "approvalMode": "allowlist",
  "permissions": {
    "allow": []
  }
}
```

Edit this JSON carefully. Do not add comments, and preserve valid JSON syntax.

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

Prefer allowing the packaged helper scripts by absolute path. Do not allow broad shells such as `Shell(bash)`, `Shell(zsh)`, or the whole skill directory just to run these helpers.

Add entries for the discovered skill directory:

```json
[
  "Shell(<skill_dir>/scripts/review.sh)"
]
```

If the skill directory is symlinked, also add:

```json
[
  "Shell(<skill_real_dir>/scripts/review.sh)"
]
```

Do not use `~` in allow-list entries.

## Related GitHub Commands

The helper scripts call `gh` and `tq` internally, so script-specific `Shell(...)` permissions are usually enough for request, wait, and thread resolution.

The skill also uses direct preflight commands during repository and PR selection. Useful narrow entries are:

```json
[
  "Shell(git rev-parse)",
  "Shell(git branch)",
  "Shell(git remote)",
  "Shell(git status)",
  "Shell(git add)",
  "Shell(git commit)",
  "Shell(git push)",
  "Shell(gh repo view)",
  "Shell(gh pr view)",
  "Shell(gh pr list)",
  "Shell(gh pr create)"
]
```

Keep these scoped to the command families the skill needs. Avoid a blanket `Shell(git)` or `Shell(gh)` unless you intentionally want broader approvals.

## Write Permissions

Cursor can also allow specific writes with `Write(...)` entries. The Copilot review helper scripts do not need write permissions by themselves.

Only add `Write(...)` entries for known files the agent must edit. Prefer repository-scoped or file-specific write approvals over broad home-directory write approvals.

## Safety Notes

- Never add allow-list entries for destructive commands such as `git reset --hard`, broad `rm`, or general-purpose shell interpreters unless you explicitly want that risk.
- Prefer script-specific absolute-path rules over interpreter rules.
- If Cursor still asks for approval after adding a rule, compare the requested tool call with the allow-list entry exactly. Wrappers such as `rtk`, `bash`, or `zsh` change the command prefix that Cursor sees.
- When updating `~/.cursor/cli-config.json`, consider starting a new Cursor CLI session if the current session does not pick up the new permissions.
