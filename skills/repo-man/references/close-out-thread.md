# Close out thread

An explicit **close out thread** request authorizes the merge, synchronization and cleanup below for the identified PR. Keep the repository's checks, review requirements and merge protections in effect. Resume from verified state on a retry.

## 1. Identify the work

- Resolve the PR from the user's link, thread or exact head repository and branch. Record its URL, base and head repositories, branch names and full head SHA. If missing or ambiguous, clarify before writing. Never infer a successful merge from a closed PR or a missing branch.
- Inspect `git remote -v`, fetch and push URLs, `git branch -vv` and `git worktree list --porcelain`. Map the PR base, the user's fork if applicable, the primary clone and the configured Wheeljack mirror by repository identity. For example, `github` may be the PR base and `origin` may be Wheeljack. Never guess a push URL or treat a contributor's fork as the user's fork.

## 2. Merge once

For an open PR, verify readiness on the exact current head and target, including required reviews, checks, resolved feedback, and applicable OpenSpec completion. Wait for pending checks or a merge queue using the host's workflow. Report blockers and retain the branch and worktrees while the PR is unmerged. Recheck readiness if the head or base changes.

Follow the repository's merge preference. Otherwise prefer squash when enabled, then an allowed merge method. Preserve required attribution in the squash message. Use an expected-head guard and defer branch deletion until merge confirmation.

For both new and prior merges, verify the host reports **merged** for the intended head. Fetch the actual base branch and verify the resulting merge, squash or final rebased commit is on it with `git merge-base --is-ancestor`. Save the fetched base tip as the sync target. Squash and rebase can change commit IDs, so track the original PR head separately for cleanup.

## 3. Synchronize the merged branch

- Return a clean primary checkout on the completed branch to the base, or detach it at the verified tip if another worktree owns the base. Update the local base in its clean checkout with `git merge --ff-only <target-sha>`. For an unchecked-out base, verify fast-forward ancestry and use `git update-ref refs/heads/<base> <target-sha> <old-sha>`. Preserve other active checkouts and any local work.
- For the user's fork and Wheeljack, fetch each corresponding branch, check that its tip is an ancestor of the target, then push only the verified commit with `git push "$remote" "${target}:refs/heads/$base"`. Skip identical tips. Never force an update, mirror all refs, or propagate unrelated local commits.
- Compare the local base and live remote tips before cleanup. If the base advanced, fetch again and use the new verified tip. If a required destination is missing, ambiguous, inaccessible or divergent, preserve its history, finish independent safe steps and report the gap. Retain the thread's branches and worktrees until synchronization is verified.

## 4. Remove unused worktrees and temporary branches

After verification, move execution to a retained checkout. Check the thread's temporary worktrees for active users, locks, pending operations, tracked changes, untracked or valuable ignored files, and unmerged work. Remove only unused linked worktrees whose contents are accounted for, using `git worktree remove <path>` without force. Preserve primary, shared, dirty, unrelated and still-active worktrees. Avoid blanket pruning.

Delete the thread's temporary branches locally and on their verified remotes, including confirmed copies on the fork or mirror. Check each ref still equals the recorded PR head and is unused by retained worktrees, open PRs or dependent stack layers. Protect base, default and long-lived branches. Treat already absent refs as complete.

- For remote deletion, guard against concurrent pushes with `git push --force-with-lease="refs/heads/${branch}:$head_sha" "$remote" ":refs/heads/$branch"` using the original PR head SHA. Stop if the lease fails.
- Prefer `git branch -d` locally. If squash or rebase prevents that, delete only the verified unchanged local ref with `git update-ref -d refs/heads/<branch> <head-sha>` after confirming it is no longer checked out.

## 5. Verify and report

Compare the local base SHA and fresh `git ls-remote` results for the upstream base, applicable fork and Wheeljack. Confirm branch removal and remaining worktrees from fresh inventories. Report the PR link, merge method and commit, synchronized tips, deletions, and anything retained or blocked with reasons. Only report full synchronization when all applicable tips match.
