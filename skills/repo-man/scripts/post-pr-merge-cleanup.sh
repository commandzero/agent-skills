#!/usr/bin/env bash
set -euo pipefail

usage() {
  printf 'Usage: %s [--dry-run] [--remote NAME] [--head-remote NAME] PR_NUMBER_OR_URL\n' "${0##*/}" >&2
  exit 2
}

fail() {
  printf 'post-PR-merge cleanup: %s\n' "$*" >&2
  exit 1
}

normalize_github_repo() {
  local raw=$1
  raw=${raw%.git}
  local pattern='^(git@github\.com:|(https://|ssh://git@|git://)github\.com/)([^/]+/[^/]+)$'
  if [[ $raw =~ $pattern ]]; then
    printf '%s\n' "${BASH_REMATCH[3]}" | tr '[:upper:]' '[:lower:]'
    return 0
  fi
  return 1
}

find_remote_for_repo() {
  local want
  want=$(printf '%s\n' "$1" | tr '[:upper:]' '[:lower:]')
  local r url slug
  # Prefer upstream/origin over arbitrary alias remotes when multiple remotes match.
  for r in upstream origin $(git remote); do
    url=$(git remote get-url "$r" 2>/dev/null) || continue
    slug=$(normalize_github_repo "$url") || continue
    if [[ $slug == "$want" ]]; then
      printf '%s\n' "$r"
      return 0
    fi
  done
  return 1
}

base_remote=
head_remote=
dry_run=false
pr=
while (($#)); do
  case "$1" in
    --dry-run) dry_run=true; shift ;;
    --remote)
      (($# >= 2)) || usage
      base_remote=$2
      shift 2
      ;;
    --head-remote)
      (($# >= 2)) || usage
      head_remote=$2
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
[[ -n $pr ]] || usage

for command_name in git gh tq; do
  command -v "$command_name" >/dev/null 2>&1 || fail "$command_name is required"
done

root=$(git rev-parse --show-toplevel 2>/dev/null) || fail 'run from the PR worktree'
cd "$root"
branch=$(git symbolic-ref --quiet --short HEAD) || fail 'the worktree is already detached'
[[ -z $(git status --porcelain=v1 --untracked-files=all) ]] || fail 'the worktree has uncommitted or untracked files'
head=$(git rev-parse HEAD)

pr_json=$(gh pr view "$pr" --json state,headRefName,headRefOid,baseRefName,mergeCommit,url,headRepository,headRepositoryOwner) || fail "cannot read PR $pr"
pr_fields=$(printf '%s\n' "$pr_json" | tq -x -r '[.state, .headRefName, .headRefOid, .baseRefName, .mergeCommit.oid, .url, (.headRepositoryOwner.login // ""), (.headRepository.name // "")] | @tsv') || fail 'cannot parse PR metadata'
IFS=$'\t' read -r state pr_branch pr_head base merge_commit pr_url head_owner head_repo_name <<< "$pr_fields"
[[ $state == MERGED && -n $merge_commit && $merge_commit != null ]] || fail "PR $pr is not merged"
[[ $branch == "$pr_branch" ]] || fail "current branch $branch is not PR head $pr_branch"
[[ $head == "$pr_head" ]] || fail "current HEAD $head differs from PR head $pr_head"
[[ $branch != "$base" ]] || fail 'refusing to delete the base branch'

base_repo=
if [[ $pr_url =~ ^https://github\.com/([^/]+/[^/]+)/pull/ ]]; then
  base_repo=${BASH_REMATCH[1]}
fi
head_repo=
if [[ -n $head_owner && -n $head_repo_name ]]; then
  head_repo="$head_owner/$head_repo_name"
fi

[[ -n $base_repo && -n $head_repo ]] || fail 'cannot identify both PR repositories'
if [[ -z $base_remote ]]; then
  base_remote=$(find_remote_for_repo "$base_repo") || fail 'cannot identify the PR base remote; specify --remote'
fi
base_url=$(git remote get-url "$base_remote") || fail "unknown base remote $base_remote"

# A same-named branch on the base repository may belong to someone else.
# Never substitute the base for a missing fork.
if [[ -z $head_remote ]]; then
  if [[ $head_repo == "$base_repo" ]]; then
    head_remote=$base_remote
  else
    head_remote=$(find_remote_for_repo "$head_repo") || fail "no remote for $head_repo; specify --head-remote"
  fi
fi
head_url=$(git remote get-url "$head_remote") || fail "unknown head remote $head_remote"
push_url=$(git remote get-url --push --all "$head_remote") || fail 'cannot inspect push URL'
[[ $push_url != *$'\n'* ]] || fail 'multiple push URLs for head remote'
[[ $head_url != "$base_url" || $head_repo == "$base_repo" ]] || fail 'fork requires a distinct head remote'

# Explicit aliases can use a custom transport. Reject known mismatches and
# never inspect a different repository from the one receiving the deletion.
check_identity() {
  local slug
  if slug=$(normalize_github_repo "$1"); then
    [[ $slug == "$(printf '%s' "$2" | tr '[:upper:]' '[:lower:]')" ]] || fail "remote does not match $2"
  fi
}
check_identity "$base_url" "$base_repo"
check_identity "$head_url" "$head_repo"
if [[ $push_url != "$head_url" ]]; then
  if ! normalize_github_repo "$head_url" >/dev/null || ! normalize_github_repo "$push_url" >/dev/null; then
    fail 'cannot verify different fetch and push URLs'
  fi
  check_identity "$push_url" "$head_repo"
fi

git fetch --no-tags "$base_remote" "refs/heads/$base" || fail "cannot fetch $base_remote/$base"
git cat-file -e "$merge_commit^{commit}" || fail "merge commit $merge_commit is unavailable"
git merge-base --is-ancestor "$merge_commit" FETCH_HEAD || fail "PR merge commit is not on $base_remote/$base"

remote_line=$(git ls-remote --heads "$head_remote" "refs/heads/$branch") || fail "cannot inspect $head_remote/$branch"
remote_head=
if [[ -n $remote_line ]]; then
  IFS=$'\t' read -r remote_head remote_ref <<< "$remote_line"
  [[ $remote_ref == "refs/heads/$branch" && $remote_head == "$pr_head" ]] || fail "remote branch $head_remote/$branch changed after PR merge"
fi

printf 'Merged PR: %s\n' "$pr_url"
printf 'Base remote: %s (%s)\n' "$base_remote" "$base"
printf 'Head remote: %s (%s)\n' "$head_remote" "$branch"
printf 'Detach at: %s\n' "$merge_commit"
printf 'Delete local branch: %s\n' "$branch"
if [[ -n $remote_head ]]; then
  printf 'Delete remote branch: %s/%s\n' "$head_remote" "$branch"
else
  printf 'Remote branch already absent: %s/%s\n' "$head_remote" "$branch"
fi
[[ $dry_run == true ]] && exit 0

git switch --detach "$merge_commit" || fail 'could not detach the worktree'
if [[ -n $remote_head ]]; then
  if ! git push --force-with-lease="refs/heads/$branch:$remote_head" "$head_remote" ":refs/heads/$branch"; then
    remaining=$(git ls-remote --heads "$head_remote" "refs/heads/$branch") || fail "could not check $head_remote/$branch after delete failure"
    [[ -z $remaining ]] || fail "could not delete $head_remote/$branch; local branch remains for recovery"
  fi
fi
[[ $(git rev-parse "refs/heads/$branch") == "$pr_head" ]] || fail "local branch changed during cleanup"
git branch -D -- "$branch" || fail "could not delete local branch $branch"
printf 'Worktree detached at %s; merged branch cleaned up.\n' "$merge_commit"
