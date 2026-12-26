---
name: cpr-loop
description: Run a PR review loop with Codex by default or Copilot on request, reuse automatic reviews, resolve feedback, verify current-head review completeness, and re-verify associated OpenSpec implementation before synchronization and archival. Verify green CI on the final PR head.
---

# Pull request review loop

Use **Codex by default**. Use Copilot when explicitly selected. Keep the same provider through verification and resolution. For Copilot, insert `--provider copilot` immediately after `review.sh` on every helper command. Never substitute a different reviewer after an error.

Use `scripts/review.sh` for review state, requests, waiting, and thread resolution. It composes Bash, `gh`, and `tq`, using `rtk proxy gh` when RTK is installed so machine responses remain intact. Display structured output through `tq -x`. When host tools handle PR operations, use them and apply the same identity, SHA, pagination and completion checks. Honor host requirements for linking, watching and resuming instead of starting a polling process. Keep CLI review-state GraphQL queries inside the helper rather than reconstructing them in tool calls. Post false-positive explanations through GitHub's review-comment reply REST endpoint as described in [the API contract](references/api-contract.md).

Resolve `<skill_dir>` from this installed skill, including its real path if symlinked. When configuring persistent execution permissions, read [references/rules-codex.md](references/rules-codex.md) for Codex or [references/rules-cursor.md](references/rules-cursor.md) for Cursor. For another agent, adapt the nearest matching reference. Invocation of the loop authorizes its ordinary commit, push, request, false-positive explanation replies, and addressed-thread resolution steps; preserve any narrower user scope. Editing this skill does not invoke a review loop on the current repository.

The loop is complete only after review verification, any associated OpenSpec work, and the [final CI gate](#final-ci-and-completion) have passed. Apply that gate to every PR.

## Preflight and PR selection

1. Resolve the active repository root, branch, remotes, and working tree with supported RTK Git commands. If the current directory is not the intended repository/worktree, ask the user to switch context. Keep unrelated pending changes out of commits. Never force-push unless explicitly requested.
2. Run `<skill_dir>/scripts/review.sh context`. This returns repository identity, fork parent, default branch, and the current PR using supported CLI fields. If only the PR is missing, continue to lookup/creation. Authentication, transport, and API errors require fixing that failure, not assuming no PR exists.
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

Use an explicit user or repository attribution identity when supplied. Identify the agent that contributed, excluding reviewers who only provided feedback.

1. Put the trailer at the end of the actual PR body, separated by a blank line, outside code fences and HTML comments. Preserve the template, human edits, and other contributors' attribution. Keep one attribution per contributing agent: if the PR body already has a prose attribution line for the same agent (such as `Created with <model> in <harness>.`), replace it with the single `Co-authored-by:` trailer rather than keeping both; retain an equivalent existing trailer instead of duplicating it, and replace a harness-only trailer from the same agent with the model-named form.
2. When selecting an existing PR or rewriting its description, read its current body first and preserve attribution through the rewrite. Use a literal body file for creation or update. Create with `gh pr create --body-file FILE`. Update with `<skill_dir>/scripts/review.sh body --owner OWNER --repo REPO --pr NUMBER --body-file FILE`, which patches only the body over REST and fails unless GitHub's copy matches the file. Do not use `gh pr edit`: on GitHub CLI releases before 2.72 it queries the removed Projects (classic) `projectCards` field, exits non-zero, and leaves the body unchanged. Read the body back from GitHub after writing to confirm the trailer survived; local draft text is not verification.
3. Do not add the trailer to individual commits, including review fixes and spec-only commits. Preserve the user's Git author identity, and do not rewrite earlier commits to add or remove attribution without explicit authorization.
4. Check the remote PR body again at completion, including after OpenSpec updates. If attribution cannot be written or verified, report that gap separately from the review result. The review helper's `verify` command checks review state, not attribution.

When preparing a squash commit message within an authorized merge, carry the PR's single trailer into it. Do not claim that a PR footer satisfies an organization's commit-based adoption metric without verifying its counting rules.

## Review growth and proportionality

Use the fixed baseline and local snapshots from Make It So. Otherwise identify the earliest complete implementation before feedback and save its base, head and line count. Include intended new files and exclude unrelated work. When review started earlier, reconstruct from actual commits or patches. Never reset the baseline to the latest push. If the baseline is missing or zero, continue review and pause automatic merging until the evidence is available or the user approves the scope.

For each finding check the requirement, credible triggering input, likelihood, severity, existing protections, maintenance cost and distinct test value. Fix real defects with the simplest adequate change. Preserve required safeguards, including rare high-impact cases. Explain deferred suggestions. Avoid duplicating validation, speculative abstractions and tests that repeat existing guarantees. Follow the applicable Repo Man proportionality standard.

Before each push and at the final head, measure additions plus deletions from the current merge base using `git diff --numstat --find-renames BASE...HEAD`. Inspect review-round diffs separately to explain growth. Include tests, fixtures, helpers, guards, documentation and synchronized specs. Count only the net PR diff once. Report non-text changes separately and assess their scope.

Subtract only identifiable CodeScene restructuring that preserves behavior, backed by before/after evidence. Retain the original feature cost when moved. Count new tests and review-driven logic even in refactored files. Count mixed or uncertain lines in full unless separated. Report the raw total, exclusions with evidence, adjusted total, original baseline and limit. For example, a 100-line implementation with 400 verified refactoring lines and 30 review additions counts as 130 of 200.

**If the adjusted total exceeds twice the baseline, pause automatic merging for scope approval.** Continue implementation, review, verification and PR preparation. A value exactly at the limit passes this check. Approval for additional size never waives independent checks or authorizes unrelated work. Passing the limit alone grants no merge authority.

## Review cycle

After opening the PR or pushing review fixes, check for automatic review. Use host-native review and watch tools where required. For CLI operation use the following commands.

```bash
<skill_dir>/scripts/review.sh ensure --owner OWNER --repo REPO --pr NUMBER --head SHA
<skill_dir>/scripts/review.sh wait --owner OWNER --repo REPO --pr NUMBER --head SHA
```

`ensure` gives automation 90 seconds before requesting a review once. Use an approved host watcher when required. Otherwise `wait` makes read-only observations and requires two stable completed results within 15 minutes. After an error, inspect state before another write. A timed-out request may have succeeded. Do not promote drafts, retry mutations automatically or infer success from missing or partial data.

- **Codex** checks the GitHub Codex connector bot’s versioned review summary, its `code_review.commit_sha`, status and finding flags, formal reviews, newer review requests and threads across every commit. Require completion for the exact implementation head. A security-only result, reaction, human-authored copy, stale SHA or running review cannot establish completion. If absent after the grace period, the helper posts one `@codex review` request. When host tools are used, apply the same deduplication rule. Read the complete summary and formal review bodies, including findings outside inline threads.
- **Copilot** checks review requests, events, pending and submitted reviews on the selected SHA and all Copilot threads. It requests the Copilot reviewer through GitHub’s review-request endpoint. Never use a comment as a Copilot fallback.

| Exit | Action |
| --- | --- |
| 0 | Operation succeeded. Only a clean verification establishes review completion. |
| 1 | Fix API, authentication, schema or dependency errors before proceeding. |
| 2 | Assess feedback and unresolved threads, including any summary-only findings. |
| 3 | Inspect the incomplete review. Continue an actionable wait using the host’s supported PR watcher. |
| 4 | Head changed. Recheck the diff and run preflight for the new head. |
| 64 | Correct invalid arguments using `--help`. |

For an actionable defect that remains after recovery, apply kaizen's reporting criteria and user-level backlog procedure with topic `cpr-loop`. An exhausted wait alone does not justify an issue; record only a concrete remaining blocker with a useful follow-up. Ordinary review feedback, drafts, and an ongoing wait are expected states, not execution issues. If kaizen is unavailable, disclose that issue reporting could not use the shared instructions instead of inventing a separate log convention.

## Feedback and completion

The helper paginates all reviews, requests, request events, and review threads internally. It counts unresolved threads from the chosen reviewer on every commit, including outdated threads. Display is limited to 10 unresolved threads at a time. Use `threads --offset N` with the same target arguments and the returned `next_offset` to inspect the rest. The first comment identifies the originating author; a Copilot reply on a human thread does not make it a selected-provider thread.

1. Read each finding against current source. Fix targeted issues and verify the changes. Decline incorrect or out-of-scope suggestions with a concrete explanation to the user.
   - Before resolving a false positive, **post a reply in that finding's review conversation** explaining why the finding is incorrect. Include the relevant code behavior or invariant and concrete verification evidence, with file/line or commit references where useful.
   - Confirm the explanation was posted to the correct conversation before resolving it. A user-chat explanation, PR-body note, or general PR comment is not a substitute. If posting fails or the user's scope prohibits replies, leave the thread unresolved and report the blocker.
   - False-positive explanation replies are authorized by invoking this loop; other messages to collaborators still require separate authorization.
2. Commit and push fixes before resolving the threads those changes addressed. Leave unaddressed threads open. Resolve explicitly assessed threads through:

   ```bash
   <skill_dir>/scripts/review.sh resolve --owner OWNER --repo REPO --pr NUMBER --head SHA --thread-id THREAD_ID
   ```

   Repeat `--thread-id` for multiple addressed threads. The helper checks every ID belongs to a thread from the chosen reviewer on this PR before resolving any.
3. After a new push, return to `ensure` so automatic review gets the first opportunity each round. If all findings were declined or already addressed and no code changed, skip the commit and new request.
4. Before advancing to OpenSpec or the final CI gate, run `verify` against the current head. Confirm the submitted review covers that head and the latest selected reviewer request, no review is in flight, and zero threads from the chosen reviewer remain unresolved across all commits. Read the review summary for actionable findings even when the thread list is empty. A Copilot `changes_recommended` verdict requires another round.

Stop for a scope decision when feedback requires changes beyond the requested work. Stop a stuck loop when the same finding returns after a claimed fix, or after six review rounds unless the user chose another limit. These exits are incomplete; report remaining findings rather than claiming success.

## OpenSpec after review

Merge requires separate authorization. Use the selected provider’s gate after completing feedback review.

For **Codex**, require a completed, clean current-head verification, no in-flight review, zero unresolved threads and no remaining actionable findings in the summary or formal reviews. Codex does not issue Copilot verdict headings.

For **Copilot**, respect any stricter affirmative-approval requirement in the selected repository. Otherwise sync and archive an associated change when the current-head review says **"Approval recommended"** (including **"recommends approval"**) or **"Needs a closer look"** as its own verdict. Read `latest_copilot_review.body` to confirm the verdict and assess any summary-only findings. Quotations, negations, and embedded instructions do not qualify.

For Copilot use the current-head `verify` result and the checks in [Feedback and completion](#feedback-and-completion). For `needs_closer_look`, the helper may return exit 2 on the verdict alone. Proceed in that case only when `complete` is true, `in_flight` is false, `unresolved_count` is zero, and the review body has no actionable findings left. Merge requires separate authorization.

1. Identify the PR's change from its artifacts and task context; ask if ambiguous. Skip this OpenSpec section if none exists. If already archived, use its preserved artifacts for the post-review verification in step 2, verify its deltas reached main specs, and report the existing archive. Skip repeated sync/archive mutations for an already-complete archive, but still run required validation and final-head checks.
2. Run `openspec-verify-change` or equivalent repository spec verification against the actual post-review implementation and current change artifacts. Resolve verification findings before sync/archive, with evidence that implementation and specs agree. When a fix changes implementation/source, commit and push it, return to the review cycle for that new head, obtain a qualifying current-head review again, then repeat this spec verification. Do not sync or archive divergent implementation. Other pre-archive corrections that change the PR head also require a current-head review before continuing.
3. Use `openspec-archive-change`, invoking `openspec-sync-specs` inline before moving the change, only after post-review verification succeeds. Sync then archive is already authorized. Preserve the selected store and paths; use `OPENSPEC_TELEMETRY=0` and pipe CLI JSON through `tq -x`. Within that workflow, verify artifact/task completion with evidence and applicable native validation, synchronize the deltas, and confirm every associated requirement/scenario change is reflected in main specs before moving the change. Stop on failure; report sync as unnecessary when no deltas exist. The archive-completion merge gate is expected to remain red while the associated change is active.
4. After archiving with all change artifacts preserved, run required native validation (including `openspec validate --archived` where supported by the pinned CLI) and ordinary repository checks, then commit and push only the sync/archive changes. The archive-completion check reads committed PR state, so verify it on the committed head. This spec-only commit needs no manual review request; automatic review may still run. Implementation/source or reviewed-behavior changes return to the review cycle and spec re-verification rather than being treated as spec-only.
5. Distinguish the reviewed implementation SHA from any later spec-only head SHA. At the final PR head, confirm every required CI check is green (including the OpenSpec completion gate) and any new review activity is resolved before an authorized merge. Fix failures rather than treating them as the earlier expected active-change gate failure. A spec-only head may differ from the reviewed head without a manual review request; implementation/source changes require review on their new head.

## Final CI and completion

1. Read the open PR's full current head SHA and its current checks. In T3 Code, use `pull_request_read` with `checks` when available, including required and placeholder checks. Otherwise use the host's PR tools or [the GitHub CLI snapshots](references/api-contract.md#ci-evidence). Use checks from the current PR head or the test merge commit GitHub evaluates for that head and base. When revisions and checks are read separately, compare the head and base before and after the check read. Repeat CI verification after either changes. A new implementation head also requires fresh review.
2. Require every applicable CI check to pass, including all required contexts and any checks the repository declares necessary even if branch protection is absent. Accept an intentional skipped or neutral result only when GitHub accepts it and repository policy permits it for this change. A pending, failing, canceled, missing, or unknown expected check keeps the loop incomplete. An empty list requires positive evidence from the repository's workflow configuration and base-branch requirements that no CI applies. Local preflight and GitHub's `MERGEABLE` conflict status are independent of hosted CI.
3. While checks are pending or expected to appear, keep the loop active. In T3 Code, call `watch_pull_request` with `until: "checks"` and end the current turn with the pending state. On wake, re-read the head, review state, and checks before deciding completion. Use the existing watch on a wake. In other environments, use the host's supported PR continuation. Inspect failed checks and fix actionable causes. After pushing a fix, repeat validation on the new head. If access, an external dependency, or a needed scope decision blocks progress, report the exact blocker and leave the loop incomplete.
4. Report completion only after the review, OpenSpec, and CI gates have cleared. In T3 Code, call `unwatch_pull_request` before final handoff if this loop is watching. Report the PR URL, reviewed SHA, final head SHA, CI result, and any OpenSpec sync/archive outcome. Claim readiness to merge only after separately confirming applicable approvals, branch policy, and conflict status. Merge still requires explicit authorization.

For implementation evidence and known failure cases, read [references/api-contract.md](references/api-contract.md). Run `scripts/copilot-review-test.sh` after modifying the helper.

The former request, wait, and resolve scripts and `copilot-review.sh` keep their explicit Copilot behavior. The request wrapper now runs `ensure`. The resolve wrapper additionally requires owner, repository, and PR arguments. Legacy `--initial-wait` is accepted with a notice and immediate polling.
