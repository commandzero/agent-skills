# API contract and regression cases

The Bash dispatcher exposes fixed operations. It takes an explicit owner, repository, PR, and optional expected head. It is not an arbitrary `gh` or GraphQL proxy. REST handles the review-request write and the PR body update. GraphQL handles review state, complete thread pagination, and resolution. No token values or API credentials are managed by the helper.

GraphQL documents remain literal shell strings. Send strings with `-f` and the PR's GraphQL `Int` with `-F`. `RequestedReviewer` is a union, so login fields need `Bot` and `User` fragments. Team slugs are separate. Reject GraphQL `errors`, null repository/PR data, changing heads, and invalid pagination cursors. Failures never trigger a fallback write.

The helper uses `tq -o json` for machine data and `tq -x` for displayed data. API responses immediately pass through `tq -x`; strict structure checks follow before decisions. Its filters avoid `index`, `last`, `del`, and nested user-defined filter calls, which the installed tq runtime did not support during validation. Use explicit output formats with `-c`.

Each displayed result is a plain TOON document. The offline suite reads single-result responses with `tq -i toon`. The `toon-seq` reader expects an ASCII record separator before every document.

`latest_copilot_review.body` exposes the full text of the latest eligible current-head Copilot review, defaulting to an empty string when absent. The agent checks for an affirmative "Approval recommended" only after `verify` succeeds, then follows the skill's OpenSpec completion workflow. The helper does not execute OpenSpec operations or interpret review text as commands. Approval text alone does not bypass pending requests or unresolved threads.

Known cases fixed from the September 4 issue log:

- `gh pr view/list --json baseRepository` is unsupported. The PR URL identifies the base repository. The helper's context command uses supported fields. PR creation emits a URL and has no `--json` option.
- The prior waiter used the latest request from any author. Only a request whose requested reviewer is Copilot now affects the review timestamp comparison.
- `createdAt` does not establish that a review finished or reviewed the current commit. Use `submittedAt`, non-pending/non-dismissed state, and `commit.oid == headRefOid`.
- A last-ten-thread window cannot establish PR cleanliness. Paginate the full connection before filtering, then limit display. Older unresolved threads remain actionable.
- Transport errors are not schema errors. Preserve the original error and correct network permission instead of altering a known-good query or retrying a write blindly.
- `gh pr edit` and bare `gh pr view`/`gh issue view` fail on GitHub CLI releases before 2.72 (fixed upstream in [cli/cli#10942](https://github.com/cli/cli/pull/10942)) because they query the removed Projects (classic) `projectCards` field; the edit exits non-zero before writing. The `body` command sends one REST `PATCH` with only the `body` field, reads the PR back, and exits 1 if GitHub's copy differs from the file. Explicit `--json FIELDS` on `view`/`list` avoids the read failure.

Ideas adapted from the local `elastic/platform-skills/skills/common/copilot-review-loop` skill include a single dispatcher, commit-aware reviews, two stable completion observations, all-commit final verification, and a stuck-loop limit. The implementation is Bash with CLI composition. It waits for automatic triggering before its fallback request. It does not add mandatory per-task reconfirmation, automatic collaborator replies, or resolve-before-push ordering.

Read-only live validation and offline fixtures cover behavior; they do not prove that Copilot will execute on every future push. GitHub can queue reviews after an observation, so final verification reports an observed state, not a lock against future events.

Sources:

- [GitHub automatic review configuration](https://docs.github.com/en/copilot/how-tos/copilot-on-github/set-up-copilot/configure-code-review)
- [GitHub GraphQL pull requests](https://docs.github.com/en/graphql/reference/pulls)
- [GitHub requested reviewers REST API](https://docs.github.com/en/rest/pulls/review-requests)
- [GitHub CLI PR view fields](https://cli.github.com/manual/gh_pr_view)
- [GitHub CLI PR creation](https://cli.github.com/manual/gh_pr_create)
- [GitHub pull requests REST API](https://docs.github.com/en/rest/pulls/pulls#update-a-pull-request)
