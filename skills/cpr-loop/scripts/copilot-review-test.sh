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
  if [[ "$*" = *'issues/1/comments'* ]]; then printf '{"id":23}\n'; exit 0; fi
  printf '{"number":1,"head":{"sha":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"},"requested_reviewers":[{"login":"copilot-pull-request-reviewer[bot]"}]}\n'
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
tq -n -o json '{data:{repository:{pullRequest:{id:"PR1",headRefOid:"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",state:"OPEN",isDraft:false,url:"https://github.com/owner/repo/pull/1",reviews:{nodes:[{id:"REVIEW1",author:{login:"Copilot"},state:"COMMENTED",submittedAt:"2026-09-05T03:54:44Z",body:"Approval recommended",url:"review-url",isMinimized:false,commit:{oid:"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}}],pageInfo:{hasNextPage:false,endCursor:"R1"}},reviewThreads:{nodes:[],pageInfo:{hasNextPage:false,endCursor:"T1"}},reviewRequests:{nodes:[],pageInfo:{hasNextPage:false,endCursor:"Q1"}},timelineItems:{nodes:[{createdAt:"2026-09-05T03:49:07Z",requestedReviewer:{login:"copilot-pull-request-reviewer"}}],pageInfo:{hasNextPage:false,endCursor:"E1"}}}}}}' > "$work/base.json"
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
  run_helper "$expected" copilot-review.sh "$action" --owner owner --repo repo --pr 1 "$@"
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

reset_case
run_case 0 verify
assert_output '.clean and .latest_copilot_review.id == "REVIEW1" and .latest_copilot_review.body == "Approval recommended"'
no_writes

reset_case
fixture '.data.repository.pullRequest.timelineItems.nodes += [{createdAt:"2026-09-06T00:00:00Z",requestedReviewer:{login:"human"}}]'
run_case 0 verify
assert_output '.clean'

reset_case
run_helper 0 review.sh --provider copilot verify --owner owner --repo repo --pr 1
assert_output '.clean and .latest_copilot_review.id == "REVIEW1"'
run_helper 64 review.sh --provider unknown ensure --owner owner --repo repo --pr 1
no_writes

reset_case
run_helper 0 request-copilot-review.sh --owner owner --repo repo --pr 1 --grace 0
assert_output '.clean and .latest_copilot_review.id == "REVIEW1"'
no_writes

reset_case
fixture '.data.repository.pullRequest.reviews.nodes[0].commit.oid = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"'
run_case 3 verify
assert_output '.complete == false'
run_case 0 ensure --grace 0
assert_output '.action == "requested_once" and .number == 1 and .head == "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"'
[ "$(< "$work/writes")" = write ]

reset_case
fixture '.data.repository.pullRequest.reviewRequests.nodes = [{requestedReviewer:{login:"Copilot"}}]'
run_case 0 ensure --grace 0
assert_output '.in_flight and (.complete | not)'
no_writes
run_helper 3 wait-copilot-review.sh --owner owner --repo repo --pr 1 --max-wait 0
no_writes

reset_case
fixture '.data.repository.pullRequest.reviews.nodes[0].state = "PENDING"'
run_case 0 ensure --grace 0
assert_output '.in_flight'
no_writes

reset_case
fixture '.data.repository.pullRequest.reviews.nodes = [] | .data.repository.pullRequest.timelineItems.nodes = []' 1
fixture '.data.repository.pullRequest.reviews.nodes = [] | .data.repository.pullRequest.reviewRequests.nodes = [{requestedReviewer:{login:"Copilot"}}]'
run_case 0 ensure --grace 2 --interval 1
assert_output '.in_flight'
no_writes

reset_case
fixture '.data.repository.pullRequest.reviews.nodes = [] | .data.repository.pullRequest.timelineItems.nodes = [] | .data.repository.pullRequest.isDraft = true'
run_case 3 ensure --grace 0
no_writes

reset_case
run_case 0 wait --interval 1 --max-wait 3
[ "$(< "$work/count")" -ge 2 ]
assert_output '.clean'
no_writes

reset_case
run_case 4 ensure --head bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb --grace 0
no_writes

reset_case
fixture '.data.repository.pullRequest.reviewThreads.pageInfo = {hasNextPage:true,endCursor:"PAGE1"}' 1
fixture '.data.repository.pullRequest.reviewThreads = {nodes:[{id:"THREAD1",isResolved:false,isOutdated:true,path:"old.rs",line:3,comments:{nodes:[{databaseId:42,createdAt:"2026-01-01T00:00:00Z",author:{login:"copilot-pull-request-reviewer[bot]"},body:"Old unresolved issue",url:"thread-url",pullRequestReview:{state:"COMMENTED",commit:{oid:"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"}}}]}}],pageInfo:{hasNextPage:false,endCursor:"PAGE2"}}'
run_case 2 verify
assert_output '.unresolved_count == 1 and .threads[0].id == "THREAD1"'
no_writes
run_helper 0 resolve-review-thread.sh --owner owner --repo repo --pr 1 --thread-id THREAD1
assert_output '.id == "THREAD1" and .isResolved'
[ "$(< "$work/writes")" = write ]

reset_case
run_case 64 resolve --thread-id OTHER_REPO_THREAD
no_writes

reset_case
fixture '. + {errors:[{message:"Partial response"}]}'
run_case 1 ensure --grace 0
no_writes

reset_case
fixture '.data.repository.pullRequest = null'
run_case 1 ensure --grace 0
no_writes

reset_case
touch "$work/fail-read"
run_case 1 ensure --grace 0
no_writes

reset_case
fixture '.data.repository.pullRequest.reviews.nodes = [] | .data.repository.pullRequest.timelineItems.nodes = []'
touch "$work/fail-write"
run_case 1 ensure --grace 0
[ "$(< "$work/writes")" = write ]

reset_case
run_case 64 ensure --pr 0
no_writes
run_case 64 wait --interval 0
no_writes

reset_case
fixture '.data.repository.pullRequest.reviews.nodes = []'
run_case 0 ensure --grace 0
assert_output '.in_flight'
no_writes

reset_case
fixture '.data.repository.pullRequest.timelineItems.nodes[0].createdAt = "2026-09-06T00:00:00Z"'
run_case 3 verify
assert_output '.in_flight and (.complete | not)'
no_writes

reset_case
fixture '.data.repository.pullRequest.reviews.pageInfo = {hasNextPage:true,endCursor:"PAGE1"} | .data.repository.pullRequest.reviews.nodes = []' 1
fixture '.data.repository.pullRequest.reviews.pageInfo.endCursor = "PAGE2"'
run_case 0 verify
assert_output '.clean'

reset_case
fixture '.data.repository.pullRequest.reviewThreads.pageInfo = {hasNextPage:true,endCursor:"PAGE1"}'
run_case 1 ensure --grace 0
no_writes

reset_case
fixture '.data.repository.pullRequest.reviewThreads.pageInfo = {hasNextPage:true,endCursor:"PAGE1"}' 1
fixture '.data.repository.pullRequest.headRefOid = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"'
run_case 4 ensure --grace 0
no_writes

reset_case
fixture '.data.repository.pullRequest.reviewThreads.nodes = [range(0;12) | {id:("THREAD" + tostring),isResolved:false,path:"file.rs",line:1,comments:{nodes:[{createdAt:"2026-01-01T00:00:00Z",author:{login:"Copilot"},body:"Finding"}]}}]'
run_case 2 verify
assert_output '.unresolved_count == 12 and (.threads | length == 10) and .next_offset == 10'
run_case 0 threads --offset 10
assert_output '.unresolved_count == 12 and (.threads | length == 2) and .next_offset == null'
no_writes

reset_case
fixture '.data.repository.pullRequest.reviews.nodes[0].isMinimized = true'
run_case 3 verify
no_writes

reset_case
fixture '.data.repository.pullRequest.reviewThreads.nodes = [{id:"HUMAN",isResolved:false,comments:{nodes:[{author:{login:"human"}},{author:{login:"Copilot"}}]}}]'
run_case 0 verify
assert_output '.clean'
no_writes
# Preserve the latest eligible review text, without treating recommendation text
# as a substitute for the existing completion and unresolved-thread checks.
reset_case
fixture '.data.repository.pullRequest.reviews.nodes[0].body = null'
run_case 0 verify
assert_output '.clean and .latest_copilot_review.body == ""'
no_writes

reset_case
fixture '.data.repository.pullRequest.reviews.nodes += [{id:"REVIEW2",author:{login:"Copilot"},state:"COMMENTED",submittedAt:"2026-09-06T00:00:00Z",body:"Changes requested",isMinimized:false,commit:{oid:"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}}]'
run_case 0 verify
assert_output '.latest_copilot_review.id == "REVIEW2" and .latest_copilot_review.body == "Changes requested"'
no_writes

reset_case
fixture '.data.repository.pullRequest.reviews.nodes[0].commit.oid = "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"'
run_case 3 verify
assert_output '.latest_copilot_review == null'
no_writes

# A summary-only finding has no thread, so the verdict alone keeps the review
# from counting as clean.
reset_case
fixture '.data.repository.pullRequest.reviews.nodes[0].body = "### 🟢 Approval recommended\nNo active review issues."'
run_case 0 verify
assert_output '.verdict == "approval_recommended" and .clean'
fixture '.data.repository.pullRequest.reviews.nodes[0].body = "### 🔵 Needs a closer look\nThe guard misses parent segments.\n**No open issues**"'
run_case 2 verify
assert_output '.verdict == "needs_closer_look" and (.clean | not) and .complete and .unresolved_count == 0'
run_case 2 wait --interval 1 --max-wait 3
fixture '.data.repository.pullRequest.reviews.nodes[0].body = "### 🟡 Changes recommended\nGuard the index."'
run_case 2 verify
assert_output '.verdict == "changes_recommended" and (.clean | not)'
fixture '.data.repository.pullRequest.reviews.nodes[0].body = "Summary\n\nAn earlier round said \"Needs a closer look\"."'
run_case 0 verify
assert_output '.verdict == null and .clean'
no_writes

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
# Use the default provider through the shared dispatcher.
codex_case() {
  local expected=$1 action=$2
  shift 2
  run_helper "$expected" review.sh "$action" --owner owner --repo repo --pr 1 "$@"
}
codex_fixture() {
  reset_case
  fixture '.data.repository.pullRequest.comments = {nodes:[{id:"SUMMARY",author:{__typename:"Bot",login:"chatgpt-codex-connector"},updatedAt:"2026-10-02T00:00:00Z",body:"<!-- codex-pull-request-review-summary -->\n<!-- codex-review-state:v1 {\"code_review\":{\"commit_sha\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"status\":\"completed\",\"has_any_findings\":false,\"has_unresolved_findings\":false}} -->"}],pageInfo:{hasNextPage:false}}'
}
codex_fixture
codex_case 0 verify
assert_output '.clean and .complete'
codex_case 0 ensure --grace 0
codex_case 4 verify --head bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
no_writes
sed 's/completed/running/' "$work/default.json" > "$work/1.json"
cp "$work/1.json" "$work/default.json"
codex_case 3 verify
codex_case 0 ensure --grace 0
no_writes
codex_fixture
sed 's/"Bot"/"User"/' "$work/default.json" > "$work/1.json"
codex_case 3 verify
no_writes
codex_fixture
sed 's/has_unresolved_findings\\":false/has_unresolved_findings\\":true/' "$work/default.json" > "$work/1.json"
codex_case 2 verify
no_writes
codex_fixture
sed 's/commit_sha\\":\\"aaaa/commit_sha\\":\\"bbbb/' "$work/default.json" > "$work/1.json"
cp "$work/1.json" "$work/default.json"
codex_case 3 verify
codex_case 0 ensure --grace 0
[ "$(< "$work/writes")" = write ]
grep -q 'issues/1/comments.*@codex review' "$work/calls"
codex_fixture
tq -o json '.data.repository.pullRequest.reviewThreads.nodes = [{id:"THREAD1",isResolved:false,isOutdated:true,comments:{nodes:[{author:{__typename:"Bot",login:"chatgpt-codex-connector"}}]}}]' "$work/default.json" > "$work/1.json"
cp "$work/1.json" "$work/default.json"
codex_case 2 verify
assert_output '.unresolved_count == 1'
codex_case 64 resolve --thread-id OTHER
no_writes
codex_case 0 resolve --thread-id THREAD1
[ "$(< "$work/writes")" = write ]
codex_fixture
tq -o json '.data.repository.pullRequest.comments.nodes += [{author:{login:"dev"},body:"@codex review",createdAt:"2026-10-03T00:00:00Z"}]' "$work/default.json" > "$work/1.json"
cp "$work/1.json" "$work/default.json"
codex_case 3 verify
codex_case 0 ensure --grace 0
no_writes
reset_case
codex_case 1 ensure --grace 0
no_writes
printf 'PASS: %s offline helper regression checks\n' "$tests"
