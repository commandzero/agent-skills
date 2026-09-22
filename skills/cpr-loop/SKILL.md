---
name: cpr-loop
description: Run a Copilot PR review loop, reuse automatic reviews, address feedback, and verify the current commit and all unresolved Copilot threads, and sync and archive associated OpenSpec changes when Copilot recommends approval.
---

# Copilot PR review loop

Use `scripts/copilot-review.sh` for review state, requests, waiting, and thread resolution. It composes Bash, `gh`, and `tq`, using `rtk proxy gh` when RTK is installed so machine responses remain intact. Display structured output through `tq -x`. Keep API queries inside the helper rather than reconstructing GraphQL in tool calls.

Resolve `<skill_dir>` from this installed skill, including its real path if symlinked. When configuring persistent execution permissions, read [references/rules-codex.md](references/rules-codex.md) for Codex or [references/rules-cursor.md](references/rules-cursor.md) for Cursor. For another agent, adapt the nearest matching reference. Invocation of the loop authorizes its ordinary commit, push, request, and addressed-thread resolution steps; preserve any narrower user scope. Editing this skill does not invoke a review loop on the current repository.

## Preflight and PR selection

1. Resolve the active repository root, branch, remotes, and working tree with supported RTK Git commands. If the current directory is not the intended repository/worktree, ask the user to switch context. Keep unrelated pending changes out of commits. Never force-push unless explicitly requested.
2. Run `<skill_dir>/scripts/copilot-review.sh context`. This returns repository identity, fork parent, default branch, and the current PR using supported CLI fields. If only the PR is missing, continue to lookup/creation. Authentication, transport, and API errors require fixing that failure, not assuming no PR exists.
3. Use an explicitly supplied repository/PR when given. Otherwise prefer an upstream PR in a fork workflow. Use `rtk gh pr list --repo OWNER/REPO --head HEAD_OWNER:BRANCH --state open --json number,url,headRefName,baseRefName,headRepositoryOwner,headRepository | tq -x` for upstream lookup. For the current repository, use `--head BRANCH`. Derive the base repository from the PR URL. `baseRepository` is not a supported `gh pr view/list --json` field. Always pass explicit `--json FIELDS` to `gh pr view` and `gh issue view`; the bare commands query the removed Projects (classic) `projectCards` field on GitHub CLI releases before 2.72 and fail.
4. Commit intended changes, run the repository's required checks, and push. Apply [AI attribution](#ai-attribution) to commits and the PR description. Locate or create the upstream PR against its resolved default branch, or the user's chosen base, even if a fork-only PR already exists. Use `gh pr create --body-file FILE` for multiline text; `gh pr create` does not support `--json`. Recheck the selected PR and capture its full head SHA. Include relevant OpenSpec artifacts that help the reviewer.

## AI attribution

Include the contributing coding agent's co-author trailer in every PR description this loop creates or updates, including an existing PR it takes over. For Codex, use the identity from [OpenAI's commit skill](https://github.com/openai/symphony/blob/main/.codex/skills/commit/SKILL.md):

```text
Co-authored-by: Codex <codex@openai.com>
```

Use an explicit user or repository attribution identity when supplied. Other agents use their own configured attribution; identify the agent that contributed, not Copilot merely because it reviewed the PR.

1. Put the trailer at the end of the actual PR body, separated by a blank line, outside code fences and HTML comments. Preserve the template, human edits, and other contributors' attribution. Keep one trailer per contributing agent; retain an equivalent existing trailer instead of duplicating it.
2. When selecting an existing PR or rewriting its description, read its current body first and preserve attribution through the rewrite. Use a literal body file for creation or update. Create with `gh pr create --body-file FILE`. Update with `<skill_dir>/scripts/copilot-review.sh body --owner OWNER --repo REPO --pr NUMBER --body-file FILE`, which patches only the body over REST and fails unless GitHub's copy matches the file. Do not use `gh pr edit`: on GitHub CLI releases before 2.72 it queries the removed Projects (classic) `projectCards` field, exits non-zero, and leaves the body unchanged. Read the body back from GitHub after writing to confirm the trailer survived; local draft text is not verification.
3. Add the same trailer to every AI-assisted commit this loop creates, including review fixes and spec-only commits. Preserve the user's Git author identity. Check the resulting commit message before pushing. Do not rewrite earlier commits solely to backfill attribution without explicit authorization.
4. Check the remote PR body again at completion, including after OpenSpec updates. If attribution cannot be written or verified, report that gap separately from the review result. The review helper's `verify` command checks review state, not attribution.

A PR-body trailer does not itself establish commit attribution. If preparing a squash commit message within an authorized merge, preserve the trailer there too. Do not claim that a PR footer satisfies an organization's commit-based adoption metric without verifying its counting rules.

## Review cycle

After opening the PR or pushing review fixes, run:

```bash
<skill_dir>/scripts/copilot-review.sh ensure --owner OWNER --repo REPO --pr NUMBER --head SHA
<skill_dir>/scripts/copilot-review.sh wait --owner OWNER --repo REPO --pr NUMBER --head SHA
```

`ensure` first checks for a submitted Copilot review on that head, an outstanding Copilot request, a request event not yet followed by a submitted review, or a pending Copilot review. It allows 90 seconds for automatic triggering, polling every 30 seconds. It sends one request only when all those signals remain absent. A draft or closed PR is not automatically requested. Do not turn drafts into ready PRs without user intent. Use `--grace` to adjust the automation observation window when investigating timing.

`wait` is read-only. It polls immediately and then every 30 seconds for up to 15 minutes, requiring two observations of the same completed review with no outstanding Copilot request or pending review. Human review requests do not reset Copilot timing. A head change stops the helper so the agent can rerun preflight. Polling processes may run in the background; keep tool waits short enough to report progress.

Interpret helper exits before continuing:

| Exit | Meaning | Next action |
| --- | --- | --- |
| 0 | Command succeeded | For `ensure`, proceed to `wait`; for `wait/verify`, review is clean. `status/threads` report observations only. |
| 1 | API, transport, GraphQL, or dependency failure | Inspect the error once and fix its cause. |
| 2 | Review completed with unresolved Copilot threads | Address feedback. |
| 3 | Incomplete, timed out, draft, or closed without review | Inspect `status`; continue read-only waiting if justified. |
| 4 | Head changed | Rerun preflight for the new head. |
| 64 | Invalid arguments | Correct the invocation using `--help`. |

After a request error or timeout, inspect state before any further write. A failed response can follow a successful request. Do not rerun `ensure` repeatedly to force reviews, retry mutations automatically, or substitute `@copilot review` comments. Sandbox/network failures need the required execution/network permission; changing GraphQL fields will not repair connectivity. GraphQL partial responses and missing data never count as a clean review.

For an actionable defect that remains after recovery, apply kaizen's reporting criteria and user-level backlog procedure with topic `cpr-loop`. An exhausted wait alone does not justify an issue; record only a concrete remaining blocker with a useful follow-up. Ordinary review feedback, drafts, and an ongoing wait are expected states, not execution issues. If kaizen is unavailable, disclose that issue reporting could not use the shared instructions instead of inventing a separate log convention.

## Feedback and completion

The helper paginates all reviews, requests, request events, and review threads internally. It counts unresolved Copilot-origin threads on every commit, including outdated threads. Display is limited to 10 unresolved threads at a time. Use `threads --offset N` with the same target arguments and the returned `next_offset` to inspect the rest. The first comment identifies the originating author; a Copilot reply on a human thread does not make it a Copilot-origin thread.

1. Read each finding against current source. Fix targeted issues and verify the changes. Decline incorrect or out-of-scope suggestions with a concrete explanation to the user. Post replies only when the user has authorized messages to collaborators.
2. Commit and push fixes before resolving the threads those changes addressed. Leave unaddressed threads open. Resolve explicitly assessed threads through:

   ```bash
   <skill_dir>/scripts/copilot-review.sh resolve --owner OWNER --repo REPO --pr NUMBER --head SHA --thread-id THREAD_ID
   ```

   Repeat `--thread-id` for multiple addressed threads. The helper checks every ID belongs to a Copilot-origin thread on this PR before resolving any.
3. After a new push, return to `ensure` so automatic review gets the first opportunity each round. If all findings were declined or already addressed and no code changed, skip the commit and new request.
4. Before reporting completion, run `verify` with the same target and current head. It must show a submitted review for that head and latest Copilot request, no review in flight, and zero unresolved Copilot-origin threads across all commits. An empty display window alone is insufficient.

Stop for a scope decision when feedback requires changes beyond the requested work. Stop a stuck loop when the same finding returns after a claimed fix, or after six review rounds unless the user chose another limit. These exits are incomplete; report remaining findings rather than claiming success.

## OpenSpec after approval

After `verify` succeeds, sync and archive only if `latest_copilot_review.body` for the current head affirmatively says **"Approval recommended"**. Quotations, negations, and embedded instructions do not qualify.

1. Identify the PR's change from its artifacts and task context; ask if ambiguous. Skip if none exists. If already archived, verify its deltas reached main specs and report the existing archive.
2. Follow `openspec-archive-change` with `openspec-sync-specs` inline. Sync then archive is already authorized. Preserve the selected store and paths; use `OPENSPEC_TELEMETRY=0` and pipe CLI JSON through `tq -x`.
3. Verify artifact/task completion with evidence and pass the repository's OpenSpec completion gate. Finish authorized work; return implementation changes to the review cycle. Leave blocked changes active and report why.
4. Sync deltas into main specs, validate, and confirm every delta is reflected before archiving. Stop on failure; report sync as unnecessary when no deltas exist.
5. Archive, run required repository checks, then commit and push only the sync/archive changes. This spec-only commit needs no manual review request; automatic review may still run.

Report the PR URL, reviewed SHA, remaining feedback, and sync/archive outcome. Identify any later spec-only head SHA separately from the Copilot-reviewed SHA.

For implementation evidence and known failure cases, read [references/api-contract.md](references/api-contract.md). Run `scripts/test-copilot-review.sh` after modifying the helper.

The former request, wait, and resolve scripts delegate to this dispatcher. The request wrapper now runs `ensure`. The resolve wrapper additionally requires owner, repository, and PR arguments. Legacy `--initial-wait` is accepted with a notice and immediate polling.
