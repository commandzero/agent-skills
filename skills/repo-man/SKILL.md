---
name: repo-man
description: Apply repository standards, audit compliance, maintain shared guidance, or clean up merged PR branches. Use "close out thread" to merge the thread's PR, sync the clone, fork and Wheeljack mirror, and remove temporary branches and unused worktrees.
---

# Repository management

The team's OKF bundle holds shared standards. Personal agent preferences belong in tools such as Kaizen. Promote them to team guidance only through an explicit request or team decision.

## Local artifact root

Store all repo-man local artifacts under `~/.agents/memory/repo-man/`, including recorded findings, audit reports, and locally maintained standards. Use `index.md` as the local standards entry point and `reports/` for transient findings excluded from the OKF bundle. Resolve `~` from the user's home directory, never from the current directory, repository, workspace, or skill installation. This root is shared across repositories. Repository instructions may select applicable standards, but must not redirect local artifacts into a repository. If this root is unavailable, report the access failure; do not fall back to another location.

Repository implementation changes and contributor documentation remain task deliverables in the target repository. Record repo-man's findings about that work in the user-level root.

## Select guidance

1. Read the repository's contributor instructions, then check `AGENTS.md` in parent directories for a standards bundle pointer. Use the nearest applicable pointer or the location supplied by the user to select guidance; without a pointer, read `~/.agents/memory/repo-man/index.md`. Guidance selection does not change the local artifact root. Resolve relative paths from the file containing the pointer, then follow the bundle index to scope and boundaries. If guidance is missing or unreadable, ask the user where it is kept and continue only work that does not depend on it.
2. Match workspace or repository policy selections to the target repository identity. Cloning a bundle or organization membership alone does not establish adoption; ask if selection is unclear. Select standards by deliverables, languages, and fork purpose. Read only applicable concepts and their needed references. Use the team's layout and priorities.
3. Distinguish adopted rules, accepted decisions within drafts, proposals, and repository examples. Identify conflicts before changing policy.

## Contribute or create

For contributions, apply standards to the requested change. Preserve compatibility, licensing, and migration commitments. Report unrelated adoption gaps without expanding the task.

Before starting work in a detached worktree, fetch and update from the base remote's `main` (for example `upstream/main` in a fork workflow, or `origin/main` otherwise) so edits and new branches start from current `main` rather than a stale detached `HEAD`.

For new repositories, establish ownership, role, interfaces, and release model. Create the smallest structure that meets applicable standards, with a validation entry point and contributor guidance pointing to a usable local bundle. Record repo-man decisions under the user-level root, with the affected repository identified in the content. Publishing and organization changes require their own authorization.

Run applicable preflight checks and documentation PR checks. Validate changed OKF bundles as described below. Follow declared boundaries rather than assuming every `docs/` directory is a bundle.

For an OpenSpec-associated contribution, follow the selected bundle's applicable OpenSpec management policy (the local default is linked from that bundle's `standards/index.md`). Distinguish review-phase checks from merge readiness: an unfinished associated change's completion gate need not pass to open or review its PR, but remains required before authorized merge. Establish the results of other required checks independently if that expected failure stops aggregate preflight.

## Proportionality in implementation and review

Apply the selected bundle’s pull request standard when planning, reviewing or auditing a change. For the default bundle, resolve the file from `~/.agents/memory/repo-man/standards/repository/pull-requests.md`. Assess added complexity against the requirement and the failure it prevents. In an audit, give evidence for redundant tests, speculative abstractions or unsupported defensive logic and recommend the smallest effective correction. Retain justified safeguards for serious failures. Respect the selected bundle’s applicability and the user's merge authorization.

## Audit a repository

Select applicable standards using the guidance above. For each requirement, inspect implementation and configuration, then run relevant checks within the task's scope. Report findings as met, unmet, unverified, or not applicable, with evidence and reasons. Distinguish adopted requirements from draft recommendations. State coverage and blocked checks; passing selected checks does not establish whole-repository compliance. Audit findings do not authorize fixes.

## Maintain standards

Update shared guidance for accepted decisions, requested proposals, stale rules, or reusable findings.

1. Search existing concepts before adding one. Edit each rule in its authoritative location and link to it elsewhere. Keep transient reports in `~/.agents/memory/repo-man/reports/`, excluded from the OKF bundle; carry useful findings into standards with enough evidence to stand alone.
2. State scope, required behavior, and completion checks. Explain tradeoffs and scoped exceptions, including review or migration conditions. Judge changes against team priorities and maintenance cost.
3. Apply accepted decisions within the task's scope. Keep proposals and unfinished guidance marked as drafts until review supports adoption. Drafting a policy does not adopt it.
4. Read the local OKF specification before changing structure or metadata. Obtain a missing copy within the task's scope. Preserve unknown fields and update `generated` with the actual actor and timestamp. Sources should be external references, not embedded strings. Link actual documents or artifacts; apply user edits directly without citing the conversation. Omit sources when no source artifact exists. Record only verification that occurred; format validation does not verify policy content. Update indexes, repair incoming links, and maintain existing logs under OKF's reserved-file rules.
5. Preserve imported source bodies and attribution. Routine edits change metadata only. For URL imports or refreshes, read [Retrieving reference URLs](references/retrieving-reference-urls.md). Authorized imports or refreshes retain full guidance with only GitHub-flavored Markdown conversion. Compare content before and after; report missing source material instead of substituting a summary. Put team interpretation in a separate standard.
6. Run the team's validator on the complete declared bundle. Without an entry point, use `okf validate <bundle-root>`. For a partial-directory bundle, stage included paths with their relative layout preserved and validate that directory. Exclude tooling and working material per the boundary. Fix errors and actionable warnings; assess informational findings against team policy.

Finish with discoverable guidance, accurate provenance and adoption status, preserved sources, and reported validation results. Name blocked checks and decisions awaiting review.

## Close out thread

When the user says **close out thread** or **close out this thread** for repository work, follow [Close out thread](references/close-out-thread.md). An explicit request invokes the full workflow for this thread's PR. Respect narrower instructions. Discussing or editing the action does not run it.

## Post-PR merge cleanup

When asked to clean up a merged PR's feature branch while keeping its worktree, run [post-pr-merge-cleanup.sh](scripts/post-pr-merge-cleanup.sh) from that worktree with the PR number or URL. The script checks the merge, current branch and commit, clean worktree, and remote base before detaching at the merge commit and deleting the local and remote feature branches. The helper selects the base and head remotes by GitHub repository identity. For custom aliases, use `--remote NAME` for the base and `--head-remote NAME` for the PR head. Verify both fetch and push destinations before overriding a remote. Use `--dry-run` to preview. It requires Git, GitHub CLI authentication, and `tq`.
