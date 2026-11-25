#!/usr/bin/env bash
set -euo pipefail

usage() {
  printf 'Usage: %s [--dry-run] [--remote NAME] PR_NUMBER_OR_URL\n' "${0##*/}" >&2
  exit 2
}

fail() {
  printf 'post-PR-merge cleanup: %s\n' "$*" >&2
  exit 1
}

remote=origin
dry_run=false
pr=
while (($#)); do
  case "$1" in
    --dry-run) dry_run=true; shift ;;
    --remote)
      (($# >= 2)) || usage
      remote=$2
      shift 2
      ;;
    -*) usage ;;
    *)
      [[ -z $pr ]] || usage
      pr=$1
      shift
      ;;
  esac
done
[[ -n $pr && -n $remote ]] || usage

for command_name in git gh tq; do
  command -v "$command_name" >/dev/null 2>&1 || fail "$command_name is required"
done

root=$(git rev-parse --show-toplevel 2>/dev/null) || fail 'run from the PR worktree'
cd "$root"
branch=$(git symbolic-ref --quiet --short HEAD) || fail 'the worktree is already detached'
[[ -z $(git status --porcelain=v1 --untracked-files=all) ]] || fail 'the worktree has uncommitted or untracked files'
head=$(git rev-parse HEAD)
git remote get-url "$remote" >/dev/null || fail "remote $remote does not exist"

pr_json=$(gh pr view "$pr" --json state,headRefName,headRefOid,baseRefName,mergeCommit,url) || fail "cannot read PR $pr"
pr_fields=$(printf '%s\n' "$pr_json" | tq -x -r '[.state, .headRefName, .headRefOid, .baseRefName, .mergeCommit.oid, .url] | @tsv') || fail 'cannot parse PR metadata'
IFS=$'\t' read -r state pr_branch pr_head base merge_commit pr_url <<< "$pr_fields"
[[ $state == MERGED && -n $merge_commit && $merge_commit != null ]] || fail "PR $pr is not merged"
[[ $branch == "$pr_branch" ]] || fail "current branch $branch is not PR head $pr_branch"
[[ $head == "$pr_head" ]] || fail "current HEAD $head differs from PR head $pr_head"
[[ $branch != "$base" ]] || fail 'refusing to delete the base branch'

git fetch --no-tags "$remote" "refs/heads/$base" || fail "cannot fetch $remote/$base"
git cat-file -e "$merge_commit^{commit}" || fail "merge commit $merge_commit is unavailable"
git merge-base --is-ancestor "$merge_commit" FETCH_HEAD || fail "PR merge commit is not on $remote/$base"

remote_line=$(git ls-remote --heads "$remote" "refs/heads/$branch") || fail "cannot inspect $remote/$branch"
remote_head=
if [[ -n $remote_line ]]; then
  IFS=$'\t' read -r remote_head remote_ref <<< "$remote_line"
  [[ $remote_ref == "refs/heads/$branch" && $remote_head == "$pr_head" ]] || fail "remote branch $remote/$branch changed after PR merge"
fi

printf 'Merged PR: %s\n' "$pr_url"
printf 'Detach at: %s\n' "$merge_commit"
printf 'Delete local branch: %s\n' "$branch"
if [[ -n $remote_head ]]; then
  printf 'Delete remote branch: %s/%s\n' "$remote" "$branch"
else
  printf 'Remote branch already absent: %s/%s\n' "$remote" "$branch"
fi
[[ $dry_run == true ]] && exit 0

git switch --detach "$merge_commit" || fail 'could not detach the worktree'
if [[ -n $remote_head ]]; then
  if ! git push --force-with-lease="refs/heads/$branch:$remote_head" "$remote" ":refs/heads/$branch"; then
    remaining=$(git ls-remote --heads "$remote" "refs/heads/$branch") || fail "could not check $remote/$branch after delete failure"
    [[ -z $remaining ]] || fail "could not delete $remote/$branch; local branch remains for recovery"
  fi
fi
git branch -D "$branch" || fail "could not delete local branch $branch"
printf 'Worktree detached at %s; merged branch cleaned up.\n' "$merge_commit"
