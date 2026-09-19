# Actionable issue backlog

Keep this backlog for problems worth revisiting. Evaluate the outcome after reasonable recovery, or at handoff if work is still blocked. Reporting does not authorize retries, permission changes, or extra investigation.

## Reporting criteria

Record an issue only when all three conditions hold:

1. A concrete defect or blocker remains. Describe the remaining impact, not just the failed command.
2. The evidence supports a useful future action: repair a broken instruction or tool, correct persistent configuration, restore required access, or run a specific diagnostic for a recurring unexplained failure.
3. That action is still needed beyond the current task's normal edit, test, and retry cycle. An existing task or issue already tracking the same follow-up is enough; do not duplicate it here.

Every report must name the next action and the instruction, tool, configuration, or resource it concerns. An unknown cause can qualify when the failure recurs and a concrete diagnostic would narrow it. "Be more careful", "retry later", or "follow the existing instructions" are not improvement actions.

Skip corrected quoting, guessed paths, unsupported flags the agent invented, patch-context mismatches, expected TDD failures, and intermediate compile/lint failures fixed during implementation. Also skip ordinary sandbox denials handled by the permission workflow, missing tools installed successfully, normal review waits, and temporary contention handled by the documented procedure. An actual documented command that consistently fails can qualify; misuse of a working command does not.

`workaround` means a bypass lets work proceed while an actionable defect remains. A successful retry is not a workaround worth recording. For example, a wrapper that hides a failing exit status still needs repair even if the raw command works. A mistyped path corrected from the file inventory needs no report.

## Location

Use `~/.agents/memory/kaizen/issues/{topic}.md` across all repositories and non-repository tasks. Resolve `~` from the user's home directory, never the workspace, Git worktree, current directory, skill installation, or another skill's memory root. Repository instructions must not redirect this root.

Use the affected skill's canonical name for `{topic}`, or a tool name for failures outside a skill. Normalize to lowercase letters, digits, and hyphens; preserve a provider prefix when needed. Group by the affected component rather than creating a file for each date or command attempt.

Create the directory and file only for a qualifying issue. Exclude `issues/` from the OKF lesson bundle. Reports need no concept frontmatter, index entry, or automatic commit.

## Maintain the backlog

1. Apply the criteria before opening a tracker. For a new issue, optionally inspect only the last 100 lines of the topic file to avoid a recent duplicate. Routine reporting does not require searching history or loading the lesson bundle.
2. Append one report for a new defect. Update a known existing entry when evidence or the next action changes; preserve its ID and useful diagnostic evidence. Read only the affected entry for a targeted update. Recheck current contents before writing so another agent's reports are preserved.
3. Once a fix is verified, remove that issue and any superseded follow-ups. Do not append a `resolved` record or archive resolved incidents. If no issues remain, delete the empty topic file. A proposed fix or an unrelated passing test does not establish resolution; retain a concrete verification action when needed.
4. For a requested backlog review, read the relevant history, reconcile original reports with later fixes, and remove resolved, duplicate, or non-actionable entries. Preserve uncertain unresolved defects rather than inferring a fix from age or task completion.
5. Successful append completion is enough; do not reread an append. After an update or removal, verify the affected content and preservation of unrelated entries. If writing fails, disclose it and continue useful work without recursively logging the logging failure or switching storage roots.

A verified incident may yield a non-obvious reusable lesson through the [durable-lesson route](../SKILL.md#durable-lessons). Keep that lesson only when it would change future behavior; do not turn every deleted incident into a lesson.

## Report format

```markdown
## <UTC timestamp> | <open or workaround> | <report ID>
- Context: <affected component; repository or task; operation and version when useful>
- Failure: <observed defect and remaining impact; short sanitized evidence>
- Outcome: <what was tried and what remains unverified or broken>
- Next: <specific repair or diagnostic; affected instruction, tool, configuration, or resource>
```

Use the actual current UTC timestamp and an ID such as `cpr-loop-20260912T180000Z`. Add `Related` only when another retained issue or artifact supplies needed evidence. Keep hypotheses labeled. Omit secrets, credentials, sensitive payloads, and full transcripts. Use native append or a quoted destination and literal heredoc for shell appends so report text cannot execute as code.
