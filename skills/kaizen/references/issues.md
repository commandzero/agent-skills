# Automated issue tracking

Use this route automatically when a skill or tool encounters an unexpected execution failure, regardless of its author or provider. Include failures during work outside a skill. Do not wait for a separate logging request. Keep reports brief enough to append while continuing the task.

Expected workflow states and ordinary review feedback do not trigger reports. Automated tracking means the agent appends a local report during the task; it does not require a background service or create tickets in an external issue tracker.

## Location

Use `~/.agents/memory/kaizen/issues/{topic}.md`.

- Resolve `~` from the user's home directory. Use the same root across all repositories and non-repository tasks.
- Never derive the destination from the workspace, Git worktree, current directory, skill installation, or another skill's memory directory. Repository instructions must not redirect this root.
- Use the failing skill's canonical name for `{topic}`, such as `cpr-loop`. Normalize names to lowercase letters, digits, and hyphens; retain a provider prefix where needed to distinguish namespaced skills. Use a tool or task name for failures outside a skill.

Create the parent directory and tracker only when there is an issue to record. These are working logs; exclude `issues/` from the shared OKF lesson bundle. They need no concept frontmatter, index update, or automatic commit.

## Append procedure

1. Record the failure from the current execution context. Do not read or search the tracker. You may optionally use `tail -n 100` to inspect only its most recent reports for a duplicate.
2. If that bounded view contains the same operation and error with no new information, skip the duplicate. Group repeated identical attempts in the current incident into one report. New evidence, a changed outcome, or recurrence after a reported fix merits an append.
3. Append one report with `>>` or a native append operation. Never overwrite, prepend, reorder, or revise existing reports. Append a resolution or correction referencing the original report ID instead. If the original is outside the last 100 lines, refer to its known ID or operation without searching history.
4. Treat successful completion of the append operation as confirmation. Do not reread the tracker afterward. If writing fails, report that failure to the user and continue useful work; do not recursively log logging failures or silently switch to another location.

Promote a verified, reusable finding through the [durable-lesson route](../SKILL.md#durable-lessons) when it would change future behavior. A report alone does not require a lesson or shared-bundle initialization. Keep the original report in its user-level tracker.

Explicit user requests to investigate, consolidate, or migrate historical reports are separate maintenance tasks. Routine issue reporting never requires a full-file read.

## Report format

Use this format, normally five lines plus a separating blank line:

```markdown
## <UTC timestamp> | <open, workaround, or resolved> | <report ID>
- Context: <skill; repository/PR or task; failing command or step>
- Failure: <error class/code and short sanitized message; observed impact>
- Outcome: <workaround or fix and observed result, or "Not resolved">
- Related: <prior report ID or source, only for a follow-up/import>
```

Omit `Related` when it does not apply. Use an ID such as `cpr-loop-20260907T212306Z`, with a short suffix if needed to distinguish reports made at the same time. A follow-up has its own timestamp and ID and references the earlier one. `workaround` means the task can proceed but the underlying failure remains; `resolved` requires observed verification. Keep hypotheses labeled as hypotheses. Record a version or commit in Context when it helps reproduce the failure.

Include only the relevant command shape and error excerpt. Omit credentials, tokens, authorization headers, sensitive payloads, and full tool transcripts. Reporting does not authorize retrying a failed mutation or changing permissions.

For shell appends, quote the destination and use a literal heredoc so report text cannot execute as shell code:

```bash
mkdir -p "$HOME/.agents/memory/kaizen/issues"
cat >> "$HOME/.agents/memory/kaizen/issues/$topic.md" <<'REPORT'

## 2026-09-07T21:23:06Z | open | cpr-loop-20260907T212306Z
- Context: cpr-loop; owner/repo PR 123; copilot-review.sh status
- Failure: GraphQL validation error; review state unavailable.
- Outcome: Not resolved. No review request sent.
REPORT
```

The sample is a template, not an incident to append. Substitute actual observations and a fresh timestamp. Routine reporting is complete when the append succeeds, a recent duplicate is skipped, or a write failure is disclosed.
