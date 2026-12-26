#!/usr/bin/env bash
# Exercise fork cleanup with local Git remotes and a stubbed GitHub PR.
set -euo pipefail
helper=$(cd "$(dirname "$0")/.." && pwd)/skills/repo-man/scripts/post-pr-merge-cleanup.sh
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_ALLOW_PROTOCOL=file
export GIT_AUTHOR_NAME=Fixture GIT_AUTHOR_EMAIL=test@example.invalid
export GIT_COMMITTER_NAME=$GIT_AUTHOR_NAME GIT_COMMITTER_EMAIL=$GIT_AUTHOR_EMAIL
export PATH="$work:$PATH"
cat > gh <<'MOCK'
#!/usr/bin/env bash
set -eu
[[ $1 == pr && $2 == view ]]
printf '{"state":"MERGED","headRefName":"task","headRefOid":"%s","baseRefName":"main","mergeCommit":{"oid":"%s"},"url":"https://github.com/team/project/pull/7","headRepository":{"name":"project"},"headRepositoryOwner":{"login":"contributor"}}\n' "$PR_HEAD" "$MERGED"
MOCK
chmod +x gh
git init -q --bare upstream
git init -q --bare fork
git init -q --initial-branch=main checkout
cd checkout
git remote add upstream ../upstream
git remote add fork ../fork
git commit -q --allow-empty -m baseline
git switch -qc task
echo change > file
git add file
git commit -qm task
PR_HEAD=$(git rev-parse HEAD)
git push -q upstream task
git push -q fork task
git switch -q main
git merge --squash -q task
git commit -qm squash
MERGED=$(git rev-parse HEAD)
export MERGED PR_HEAD
git push -q upstream main
git switch -q task

refuse() {
  if "$helper" --remote upstream "$@" 7 > "$work/out" 2>&1; then
    echo 'Unexpected cleanup success' >&2
    exit 1
  fi
  [[ $(git symbolic-ref --short HEAD) == task ]]
  [[ $(git --git-dir=../upstream rev-parse refs/heads/task) == "$PR_HEAD" ]]
}
# Neither an unidentified fork nor a redirected push can target the base.
refuse
git remote set-url --push fork ../upstream
refuse --head-remote fork
git config --unset remote.fork.pushurl
"$helper" --remote upstream --head-remote fork --dry-run 7 >/dev/null
[[ $(git symbolic-ref --short HEAD) == task ]]
[[ $(git --git-dir=../fork rev-parse refs/heads/task) == "$PR_HEAD" ]]
"$helper" --remote upstream --head-remote fork 7 >/dev/null
[[ $(git rev-parse HEAD) == "$MERGED" ]]
[[ -z $(git branch --show-current) && -z $(git branch --list task) ]]
[[ -z $(git ls-remote --heads fork refs/heads/task) ]]
[[ $(git --git-dir=../upstream rev-parse refs/heads/task) == "$PR_HEAD" ]]
echo 'PASS: fork selection, redirected push rejection, dry run and squash cleanup'
