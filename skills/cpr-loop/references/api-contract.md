# API contract and regression cases

`scripts/review.sh` defaults to Codex. Explicit `--provider copilot` and the legacy Copilot entry points retain the Copilot contract below. The Codex path paginates PR issue comments in addition to formal reviews and threads. Only a GitHub Bot named `chatgpt-codex-connector` can supply a `codex-review-state:v1` summary. Read the latest visible `code_review` object, match its full SHA, require completed status and boolean finding flags, and inspect the body. Reject ambiguous or incomplete results. Queued or running work, a pending review or a newer request prevents completion. An absent current review can trigger one REST issue comment containing `@codex review` and a hidden head marker. All thread mutations verify provider and PR membership before writing. No provider-specific verdict label is needed for Codex.

The shared dispatcher exposes fixed operations. It takes an explicit owner, repository, PR, and optional expected head. It is not an arbitrary `gh` or GraphQL proxy. REST handles the review-request write and the PR body update. GraphQL handles review state, complete thread pagination, and resolution. No token values or API credentials are managed by the helper.

False-positive explanations are agent-authored replies, not a dispatcher operation. Use `POST /repos/{owner}/{repo}/pulls/{pull_number}/comments/{comment_id}/replies` with the originating REST `comment_id` returned by `threads`. Confirm the posted explanation belongs to that review conversation before calling the helper's `resolve` operation. A failed or unverified reply must leave the thread unresolved.

GraphQL documents remain literal shell strings. Send strings with `-f` and the PR's GraphQL `Int` with `-F`. `RequestedReviewer` is a union, so login fields need `Bot` and `User` fragments. Team slugs are separate. Reject GraphQL `errors`, null repository/PR data, changing heads, and invalid pagination cursors. Failures never trigger a fallback write.

The helper uses `tq -o json` for machine data and `tq -x` for displayed data. API responses immediately pass through `tq -x`; strict structure checks follow before decisions. Its filters avoid `index`, `last`, `del`, and nested user-defined filter calls, which the installed tq runtime did not support during validation. Use explicit output formats with `-c`.

`latest_copilot_review.body` contains the latest eligible current-head Copilot review. Helpers that expose `verdict` classify its first Markdown heading. A `changes_recommended` verdict requires further review. A `needs_closer_look` verdict can return exit 2 even when `unresolved_count` is zero. The agent applies the [OpenSpec review gate](../SKILL.md#openspec-after-review) to the completed review and its full body before sync and archive. Report a later spec-only head separately from the reviewed implementation SHA. Final required CI and merge authorization are independent of the archive decision.

## CI evidence

The dispatcher's `wait` and `verify` establish Copilot review state. The agent applies the [final CI gate](../SKILL.md#final-ci-and-completion) separately on every PR. Use the host's PR and check tools when available. With GitHub CLI, read both the full check list and the required subset between reads of the PR head.

```sh
gh pr view NUMBER --repo OWNER/REPO --json headRefOid,baseRefOid
gh pr checks NUMBER --repo OWNER/REPO --json name,workflow,bucket,state,link
gh pr checks NUMBER --repo OWNER/REPO --required --json name,workflow,bucket,state,link
gh pr view NUMBER --repo OWNER/REPO --json headRefOid,baseRefOid
```

Compare the before and after PR revisions. Inspect the check records and reconcile them with repository requirements and any expected checks GitHub has yet to report. An API failure or empty result is insufficient evidence for completion. GitHub can evaluate status on the synthetic test merge commit. Use the status checks GitHub associates with the current PR revision. [GitHub CLI check fields](https://cli.github.com/manual/gh_pr_checks) · [GitHub required status checks](https://docs.github.com/en/pull-requests/how-tos/merge-and-close-pull-requests/troubleshooting-required-status-checks)

Known cases fixed from the September 4 issue log:

- `gh pr view/list --json baseRepository` is unsupported. The PR URL identifies the base repository. The helper's context command uses supported fields. PR creation emits a URL and has no `--json` option.
- The prior waiter used the latest request from any author. Only a request whose requested reviewer is Copilot now affects the review timestamp comparison.
- `createdAt` does not establish that a review finished or reviewed the current commit. Use `submittedAt`, non-pending/non-dismissed state, and `commit.oid == headRefOid`.
- A last-ten-thread window cannot establish PR cleanliness. Paginate the full connection before filtering, then limit display. Older unresolved threads remain actionable.
- Transport errors are not schema errors. Preserve the original error and correct network permission instead of altering a known-good query or retrying a write blindly.
- `gh pr edit` and bare `gh pr view`/`gh issue view` fail on GitHub CLI releases before 2.72 (fixed upstream in [cli/cli#10942](https://github.com/cli/cli/pull/10942)) because they query the removed Projects (classic) `projectCards` field; the edit exits non-zero before writing. The `body` command sends one REST `PATCH` with only the `body` field, reads the PR back, and exits 1 if GitHub's copy differs from the file. Explicit `--json FIELDS` on `view`/`list` avoids the read failure.

Ideas adapted from the local `elastic/platform-skills/skills/common/copilot-review-loop` skill include a single dispatcher, commit-aware reviews, two stable completion observations, all-commit final verification, and a stuck-loop limit. The implementation is Bash with CLI composition. It waits for automatic triggering before its fallback request. It does not add mandatory per-task reconfirmation or resolve-before-push ordering. The workflow requires an explanatory reply before resolving a false positive; the helper itself does not post collaborator replies.

Read-only live validation and offline fixtures cover behavior; they do not prove that Copilot will execute on every future push. GitHub can queue reviews after an observation, so final verification reports an observed state, not a lock against future events.

Sources:

- [GitHub automatic review configuration](https://docs.github.com/en/copilot/how-tos/copilot-on-github/set-up-copilot/configure-code-review)
- [GitHub GraphQL pull requests](https://docs.github.com/en/graphql/reference/pulls)
- [GitHub requested reviewers REST API](https://docs.github.com/en/rest/pulls/review-requests)
- [GitHub CLI PR view fields](https://cli.github.com/manual/gh_pr_view)
- [GitHub CLI PR creation](https://cli.github.com/manual/gh_pr_create)
- [GitHub pull requests REST API](https://docs.github.com/en/rest/pulls/pulls#update-a-pull-request)
