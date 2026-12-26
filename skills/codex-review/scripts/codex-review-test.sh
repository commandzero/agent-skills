#!/usr/bin/env bash
# Offline regression tests. No GitHub credentials or network required.
# shellcheck disable=SC2016
set -euo pipefail
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin"
export CPR_TEST_DIR="$work"
export PATH="$work/bin:$PATH"
cat > "$work/bin/rtk" <<'MOCK'
#!/usr/bin/env bash
[ "$1" = proxy ] || exit 90
shift
exec "$@"
MOCK
cat > "$work/bin/gh" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$CPR_TEST_DIR/calls"
if [[ "$*" = *'--method POST'* ]]; then
  printf 'write\n' >> "$CPR_TEST_DIR/writes"
  [ ! -f "$CPR_TEST_DIR/fail-write" ] || { printf 'connection lost\n' >&2; exit 1; }
  [[ "$*" = *'repos/owner/repo/issues/1/comments'*'@codex review'* ]] || exit 92
  printf '{"id":23}\n'
elif [[ "$*" = *'--method PATCH repos/owner/repo/pulls/1 '*'body=@'* ]]; then
  # Body writes are REST-only; store the file GitHub would receive.
  printf 'write\n' >> "$CPR_TEST_DIR/writes"
  args="$*"
  file=${args##*body=@}
  cp "$file" "$CPR_TEST_DIR/body"
  tq -n -o json --arg body "$(cat "$file")" '{number:1,html_url:"https://github.com/owner/repo/pull/1",body:$body}'
elif [ "$*" = 'api repos/owner/repo/pulls/1' ]; then
  [ ! -f "$CPR_TEST_DIR/fail-readback" ] || { printf '{"number":1,"body":"stale body"}\n'; exit 0; }
  tq -n -o json --arg body "$(cat "$CPR_TEST_DIR/body")" '{number:1,body:$body}'
elif [[ "$*" = *'mutation('* ]]; then
  printf 'write\n' >> "$CPR_TEST_DIR/writes"
  printf '{"data":{"resolveReviewThread":{"thread":{"id":"THREAD1","isResolved":true}}}}\n'
else
  [[ "$*" = *'-F number=1'* && "$*" = *'-f owner=owner'* ]] || exit 91
  [ ! -f "$CPR_TEST_DIR/fail-read" ] || { printf 'connection lost\n' >&2; exit 1; }
  count=$(< "$CPR_TEST_DIR/count")
  count=$((count+1))
  printf '%s\n' "$count" > "$CPR_TEST_DIR/count"
  fixture="$CPR_TEST_DIR/$count.json"
  [ -f "$fixture" ] || fixture="$CPR_TEST_DIR/default.json"
  cat "$fixture"
fi
MOCK
chmod +x "$work/bin/rtk" "$work/bin/gh"
tq -n -o json '{data:{repository:{pullRequest:{id:"PR1",headRefOid:"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",state:"OPEN",isDraft:false,url:"https://github.com/owner/repo/pull/1",reviews:{nodes:[],pageInfo:{hasNextPage:false}},reviewThreads:{nodes:[],pageInfo:{hasNextPage:false}}}}}}' > "$work/base.json"
tests=0
reset_case() {
  rm -f "$work/1.json" "$work/2.json" "$work/3.json" "$work/fail-read" "$work/fail-write" "$work/fail-readback" "$work/body"
  cp "$work/base.json" "$work/default.json"
  printf '0\n' > "$work/count"
  : > "$work/writes"
  : > "$work/calls"
}
fixture() { tq -o json "$1" "$work/base.json" > "$work/${2:-default}.json"; }
run_case() {
  local expected=$1 action=$2
  shift 2
  run_helper "$expected" review.sh "$action" --owner owner --repo repo --pr 1 "$@"
}
run_helper() {
  local expected=$1 script=$2 actual=0
  shift 2
  "$script_dir/$script" "$@" > "$work/out" 2> "$work/err" || actual=$?
  if [ "$actual" != "$expected" ]; then
    printf 'FAIL expected %s, got %s: %s %s\n' "$expected" "$actual" "$script" "$*" >&2
    cat "$work/out" "$work/err" >&2
    exit 1
  fi
  tests=$((tests+1))
}
# tq -x displays records as plain TOON.
assert_output() { tq -i toon -e "$1" "$work/out" >/dev/null; }
no_writes() { [ ! -s "$work/writes" ] || { printf 'Unexpected write\n' >&2; exit 1; }; }

# Body updates bypass `gh pr edit` (broken on GitHub CLI < 2.72) with one REST
# PATCH, then compare GitHub's copy against the file before reporting success.
reset_case
printf '## Summary\n\nMultiline body with `code`.\n\nAssisted by: Cursor with Claude Fable 5.1\n' > "$work/body.md"
run_case 0 body --body-file "$work/body.md"
assert_output '.action == "body_updated" and .number == 1 and .url == "https://github.com/owner/repo/pull/1" and .body_length > 0'
[ "$(< "$work/writes")" = write ]
cmp -s "$work/body" "$work/body.md"
if grep -Fq 'pr edit' "$work/calls"; then printf 'Unexpected gh pr edit call\n' >&2; exit 1; fi

reset_case
touch "$work/fail-readback"
run_case 1 body --body-file "$work/body.md"
grep -Fq 'Read-back body differs' "$work/err"

reset_case
run_case 64 body
no_writes
run_case 64 body --body-file "$work/missing.md"
no_writes
codex_fixture() {
  reset_case
  fixture '.data.repository.pullRequest.comments = {nodes:[{id:"SUMMARY",author:{__typename:"Bot",login:"chatgpt-codex-connector"},updatedAt:"2026-10-02T00:00:00Z",body:"<!-- codex-pull-request-review-summary -->\n<!-- codex-review-state:v1 {\"code_review\":{\"commit_sha\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"status\":\"completed\",\"has_any_findings\":false,\"has_unresolved_findings\":false}} -->"}],pageInfo:{hasNextPage:false}}'
}
codex_fixture
run_helper 64 review.sh --provider copilot ensure --owner owner --repo repo --pr 1 --grace 0
run_case 0 verify
assert_output '.clean and .complete'
run_case 0 ensure --grace 0
run_case 4 verify --head bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
no_writes
sed 's/completed/running/' "$work/default.json" > "$work/1.json"
cp "$work/1.json" "$work/default.json"
run_case 3 verify
run_case 0 ensure --grace 0
no_writes
codex_fixture
sed 's/"Bot"/"User"/' "$work/default.json" > "$work/1.json"
run_case 3 verify
no_writes
codex_fixture
sed 's/has_unresolved_findings\\":false/has_unresolved_findings\\":true/' "$work/default.json" > "$work/1.json"
run_case 2 verify
no_writes
codex_fixture
sed 's/commit_sha\\":\\"aaaa/commit_sha\\":\\"bbbb/' "$work/default.json" > "$work/1.json"
cp "$work/1.json" "$work/default.json"
run_case 3 verify
run_case 0 ensure --grace 0
[ "$(< "$work/writes")" = write ]
grep -q 'issues/1/comments.*@codex review' "$work/calls"
codex_fixture
tq -o json '.data.repository.pullRequest.reviewThreads.nodes = [{id:"THREAD1",isResolved:false,isOutdated:true,comments:{nodes:[{author:{__typename:"Bot",login:"chatgpt-codex-connector"}}]}}]' "$work/default.json" > "$work/1.json"
cp "$work/1.json" "$work/default.json"
run_case 2 verify
assert_output '.unresolved_count == 1'
run_case 64 resolve --thread-id OTHER
no_writes
run_case 0 resolve --thread-id THREAD1
[ "$(< "$work/writes")" = write ]
codex_fixture
tq -o json '.data.repository.pullRequest.comments.nodes += [{author:{login:"dev"},body:"@codex review",createdAt:"2026-10-03T00:00:00Z"}]' "$work/default.json" > "$work/1.json"
cp "$work/1.json" "$work/default.json"
run_case 3 verify
run_case 0 ensure --grace 0
no_writes
reset_case
run_case 1 ensure --grace 0
no_writes
codex_fixture
run_case 0 wait --interval 1 --max-wait 3
no_writes
for marker in cpr-loop-head codex-review-head; do
  codex_fixture
  tq -o json --arg marker "$marker" '.data.repository.pullRequest.comments.nodes += [{body:("@codex review\n\n<!-- " + $marker + ": bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb -->"),createdAt:"2026-10-03T00:00:00Z"}]' "$work/default.json" > "$work/1.json"
  run_case 0 verify
  no_writes
done
codex_fixture
tq -o json '.data.repository.pullRequest.comments.pageInfo = {hasNextPage:true,endCursor:"MORE"} | .data.repository.pullRequest.comments.nodes = []' "$work/default.json" > "$work/1.json"
run_case 0 verify
assert_output '.clean'
no_writes
codex_fixture
tq -o json '.data.repository.pullRequest.reviewThreads.nodes = [{id:"OTHER",isResolved:false,comments:{nodes:[{author:{__typename:"Bot",login:"copilot-pull-request-reviewer"}}]}}]' "$work/default.json" > "$work/1.json"
run_case 64 resolve --thread-id OTHER
no_writes
printf 'PASS: %s offline Codex regression checks\n' "$tests"
