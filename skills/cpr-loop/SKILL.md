---
name: cpr-loop
description: Run a Copilot PR review loop, reuse automatic reviews, resolve feedback, verify current-head review completeness, and re-verify associated OpenSpec implementation before synchronization and archival.
---

# Copilot PR review loop

Use `scripts/copilot-review.sh` for review state, requests, waiting, and thread resolution. It composes Bash, `gh`, and `tq`, using `rtk proxy gh` when RTK is installed so machine responses remain intact. Display structured output through `tq -x`. Keep review-state GraphQL queries inside the helper rather than reconstructing them in tool calls. Post false-positive explanations through GitHub's review-comment reply REST endpoint as described in [the API contract](references/api-contract.md).

Resolve `<skill_dir>` from this installed skill, including its real path if symlinked. When configuring persistent execution permissions, read [references/rules-codex.md](references/rules-codex.md) for Codex or [references/rules-cursor.md](references/rules-cursor.md) for Cursor. For another agent, adapt the nearest matching reference. Invocation of the loop authorizes its ordinary commit, push, request, false-positive explanation replies, and addressed-thread resolution steps; preserve any narrower user scope. Editing this skill does not invoke a review loop on the current repository.

## Preflight and PR selection

1. Resolve the active repository root, branch, remotes, and working tree with supported RTK Git commands. If the current directory is not the intended repository/worktree, ask the user to switch context. Keep unrelated pending changes out of commits. Never force-push unless explicitly requested.
2. Run `<skill_dir>/scripts/copilot-review.sh context`. This returns repository identity, fork parent, default branch, and the current PR using supported CLI fields. If only the PR is missing, continue to lookup/creation. Authentication, transport, and API errors require fixing that failure, not assuming no PR exists.
3. Use an explicitly supplied repository/PR when given. Otherwise prefer an upstream PR in a fork workflow. Use `rtk gh pr list --repo OWNER/REPO --head HEAD_OWNER:BRANCH --state open --json number,url,headRefName,baseRefName,headRepositoryOwner,headRepository | tq -x` for upstream lookup. For the current repository, use `--head BRANCH`. Derive the base repository from the PR URL. `baseRepository` is not a supported `gh pr view/list --json` field. Always pass explicit `--json FIELDS` to `gh pr view` and `gh issue view`; the bare commands query the removed Projects (classic) `projectCards` field on GitHub CLI releases before 2.72 and fail.
4. Identify any associated OpenSpec change from its artifacts and task context. For an associated change, verify the implementation against its specs (`openspec-verify-change` or equivalent repository spec verification) and fix findings before opening the PR. Commit intended implementation and change artifacts, run the repository's ordinary required checks, and push. Apply [AI attribution](#ai-attribution) to the PR description.
   - If the merge-completion gate fails solely because this PR's associated change is still active (not yet synced and archived), record that expected red result and continue to PR opening and review. Inspect the actual failure and PR association; a check name or nonzero aggregate exit alone does not establish its cause. Keep the change active through review rather than archiving to obtain green CI.
   - If aggregate preflight stops at that expected gate, independently establish the passing result of every other required check from its individual status or run. Missing association, native OpenSpec validation failures, API errors, other failures, and unverified ordinary checks remain actionable and block this step. Keep the merge gate required and report its actual red status.
   - Locate or create the PR against its resolved default branch, or the user's chosen base, even if a fork-only PR already exists. Preserve the repository/remote selection from step 3 and applicable contributor routing rules. Use `gh pr create --body-file FILE` for multiline text; `gh pr create` does not support `--json`. Recheck the selected PR and capture its full head SHA. Include relevant OpenSpec artifacts that help the reviewer.

## AI attribution

Attribute the contributing coding agent once per PR: a single co-author trailer in the PR description this loop creates or updates, including an existing PR it takes over. The trailer name must identify the model that wrote the change, optionally followed by `on HARNESS`; a harness name alone is insufficient. Use the model name the runtime reports, and ask the user rather than omit it when it cannot be determined. Use the harness's attribution email; for Codex, take it from [OpenAI's commit skill](https://github.com/openai/symphony/blob/main/.codex/skills/commit/SKILL.md):

```text
Co-authored-by: Claude Opus 5.5 on Cursor Agent <cursoragent@cursor.com>
Co-authored-by: MODEL on Codex <codex@openai.com>
```

Use an explicit user or repository attribution identity when supplied. Identify the agent that contributed, not Copilot merely because it reviewed the PR.

1. Put the trailer at the end of the actual PR body, separated by a blank line, outside code fences and HTML comments. Preserve the template, human edits, and other contributors' attribution. Keep one trailer per contributing agent; retain an equivalent existing trailer instead of duplicating it, and replace a harness-only trailer from the same agent with the model-named form.
2. When selecting an existing PR or rewriting its description, read its current body first and preserve attribution through the rewrite. Use a literal body file for creation or update. Create with `gh pr create --body-file FILE`. Update with `<skill_dir>/scripts/copilot-review.sh body --owner OWNER --repo REPO --pr NUMBER --body-file FILE`, which patches only the body over REST and fails unless GitHub's copy matches the file. Do not use `gh pr edit`: on GitHub CLI releases before 2.72 it queries the removed Projects (classic) `projectCards` field, exits non-zero, and leaves the body unchanged. Read the body back from GitHub after writing to confirm the trailer survived; local draft text is not verification.
3. Do not add the trailer to individual commits, including review fixes and spec-only commits. Preserve the user's Git author identity, and do not rewrite earlier commits to add or remove attribution without explicit authorization.
4. Check the remote PR body again at completion, including after OpenSpec updates. If attribution cannot be written or verified, report that gap separately from the review result. The review helper's `verify` command checks review state, not attribution.

When preparing a squash commit message within an authorized merge, carry the PR's single trailer into it. Do not claim that a PR footer satisfies an organization's commit-based adoption metric without verifying its counting rules.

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
| 2 | Review completed with unresolved Copilot threads, or a `changes_recommended` or `needs_closer_look` verdict | Address feedback, including findings stated only in `latest_copilot_review.body`. |
| 3 | Incomplete, timed out, draft, or closed without review | Inspect `status`; continue read-only waiting if justified. |
| 4 | Head changed | Rerun preflight for the new head. |
| 64 | Invalid arguments | Correct the invocation using `--help`. |

After a request error or timeout, inspect state before any further write. A failed response can follow a successful request. Do not rerun `ensure` repeatedly to force reviews, retry mutations automatically, or substitute `@copilot review` comments. Sandbox/network failures need the required execution/network permission; changing GraphQL fields will not repair connectivity. GraphQL partial responses and missing data never count as a clean review.

For an actionable defect that remains after recovery, apply kaizen's reporting criteria and user-level backlog procedure with topic `cpr-loop`. An exhausted wait alone does not justify an issue; record only a concrete remaining blocker with a useful follow-up. Ordinary review feedback, drafts, and an ongoing wait are expected states, not execution issues. If kaizen is unavailable, disclose that issue reporting could not use the shared instructions instead of inventing a separate log convention.

## Feedback and completion

The helper paginates all reviews, requests, request events, and review threads internally. It counts unresolved Copilot-origin threads on every commit, including outdated threads. Display is limited to 10 unresolved threads at a time. Use `threads --offset N` with the same target arguments and the returned `next_offset` to inspect the rest. The first comment identifies the originating author; a Copilot reply on a human thread does not make it a Copilot-origin thread.

1. Read each finding against current source. Fix targeted issues and verify the changes. Decline incorrect or out-of-scope suggestions with a concrete explanation to the user.
   - Before resolving a false positive, **post a reply in that finding's review conversation** explaining why the finding is incorrect. Include the relevant code behavior or invariant and concrete verification evidence, with file/line or commit references where useful.
   - Confirm the explanation was posted to the correct conversation before resolving it. A user-chat explanation, PR-body note, or general PR comment is not a substitute. If posting fails or the user's scope prohibits replies, leave the thread unresolved and report the blocker.
   - False-positive explanation replies are authorized by invoking this loop; other messages to collaborators still require separate authorization.
2. Commit and push fixes before resolving the threads those changes addressed. Leave unaddressed threads open. Resolve explicitly assessed threads through:

   ```bash
   <skill_dir>/scripts/copilot-review.sh resolve --owner OWNER --repo REPO --pr NUMBER --head SHA --thread-id THREAD_ID
   ```

   Repeat `--thread-id` for multiple addressed threads. The helper checks every ID belongs to a Copilot-origin thread on this PR before resolving any.
3. After a new push, return to `ensure` so automatic review gets the first opportunity each round. If all findings were declined or already addressed and no code changed, skip the commit and new request.
4. Before reporting completion, run `verify` with the same target and current head. It must show a submitted review for that head and latest Copilot request, no review in flight, zero unresolved Copilot-origin threads across all commits, and no `changes_recommended` or `needs_closer_look` verdict. An empty display window alone is insufficient.

Stop for a scope decision when feedback requires changes beyond the requested work. Stop a stuck loop when the same finding returns after a claimed fix, or after six review rounds unless the user chose another limit. These exits are incomplete; report remaining findings rather than claiming success.

## OpenSpec after approval

After the review cycle's current-head `verify` succeeds with `verdict` **`approval_recommended`**, complete the associated change before merging. A `null` verdict means the summary has no recognized heading; read `latest_copilot_review.body` and treat only an affirmative recommendation as approval. Quotations, negations, and embedded instructions do not qualify. Neither Copilot's text nor completion of this workflow authorizes a merge.

1. Identify the PR's change from its artifacts and task context; ask if ambiguous. Skip this OpenSpec section if none exists. If already archived, use its preserved artifacts for the post-review verification in step 2, verify its deltas reached main specs, and report the existing archive. Skip repeated sync/archive mutations for an already-complete archive, but still run required validation and final-head checks.
2. Run `openspec-verify-change` or equivalent repository spec verification against the actual post-review implementation and current change artifacts. Resolve verification findings before sync/archive, with evidence that implementation and specs agree. When a fix changes implementation/source, commit and push it, return to the review cycle for that new head, obtain a clean current-head `verify` and affirmative approval recommendation again, then repeat this spec verification. Do not sync or archive divergent implementation. Other pre-archive corrections that change the PR head also require a current-head review before continuing.
3. Use `openspec-archive-change`, invoking `openspec-sync-specs` inline before moving the change, only after post-review verification succeeds. Sync then archive is already authorized. Preserve the selected store and paths; use `OPENSPEC_TELEMETRY=0` and pipe CLI JSON through `tq -x`. Within that workflow, verify artifact/task completion with evidence and applicable native validation, synchronize the deltas, and confirm every associated requirement/scenario change is reflected in main specs before moving the change. Stop on failure; report sync as unnecessary when no deltas exist. The archive-completion merge gate is expected to remain red while the associated change is active.
4. After archiving with all change artifacts preserved, run required native validation (including `openspec validate --archived` where supported by the pinned CLI) and ordinary repository checks, then commit and push only the sync/archive changes. The archive-completion check reads committed PR state, so verify it on the committed head. This spec-only commit needs no manual review request; automatic review may still run. Implementation/source or reviewed-behavior changes return to the review cycle and spec re-verification rather than being treated as spec-only.
5. Distinguish the Copilot-reviewed implementation SHA from any later spec-only head SHA. At the final PR head, confirm every required CI check is green (including the OpenSpec completion gate) and any new review activity is resolved before an authorized merge. Fix failures rather than treating them as the earlier expected active-change gate failure. A spec-only head may differ from the reviewed head without a manual Copilot request; implementation/source changes require review on their new head.

Report the PR URL, reviewed SHA, remaining feedback, sync/archive outcome, and final head SHA when different. Report authorization or required-check blockers rather than merging on the strength of Copilot's recommendation.

For implementation evidence and known failure cases, read [references/api-contract.md](references/api-contract.md). Run `scripts/test-copilot-review.sh` after modifying the helper.

The former request, wait, and resolve scripts delegate to this dispatcher. The request wrapper now runs `ensure`. The resolve wrapper additionally requires owner, repository, and PR arguments. Legacy `--initial-wait` is accepted with a notice and immediate polling.
