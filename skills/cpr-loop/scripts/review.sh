#!/usr/bin/env bash
# Fixed GitHub operations. Bash 3.2+, gh, tq; RTK preserves machine output.
# GraphQL and tq variables are intentionally literal.
# shellcheck disable=SC2016
set -euo pipefail
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
usage() {
  cat <<'USAGE'
Usage: review.sh [--provider codex|copilot] COMMAND --owner OWNER --repo REPO --pr NUMBER [options]
Default: Codex. Use --provider copilot only for explicit Copilot review.
Commands: status, ensure, wait, verify, threads, resolve, body, context
  ensure   Observe automation for 90s, request once only if still absent.
  wait     Read-only polling, two complete observations before returning.
  verify   Read-only final check including unresolved threads on any commit.
  threads  Show up to 10 unresolved provider threads, newest first.
  resolve  Requires --thread-id ID; verifies PR membership before mutation.
  body     Requires --body-file FILE; REST PATCH of the PR body, then read-back.
  context  Local repository metadata; --owner/--repo optional, --pr optional.
Options: --head SHA --grace SECONDS --interval SECONDS --max-wait SECONDS
         --offset N --thread-id ID [repeatable] --body-file FILE
Exit: 0 success, 1 API/dependency failure, 2 completed with feedback,
      3 incomplete/timeout/draft, 4 head changed, 64 invalid arguments.
USAGE
}
die() { printf '%s\n' "$*" >&2; exit 64; }
provider=codex
if [ "${1:-}" = --provider ]; then
  case "${2:-}" in codex|copilot) provider=$2; shift 2;; *) die 'Expected codex or copilot.';; esac
fi
command=${1:---help}
shift || true
case "$command" in -h|--help) usage; exit 0;; status|ensure|wait|verify|threads|resolve|body|context) ;; *) die "Unknown command: $command";; esac
owner='' repo='' pr='' expected_head='' grace=90 interval=30 max_wait=900 offset=0 body_file=''
thread_ids=()
while [ "$#" -gt 0 ]; do
  case "$1" in -h|--help) usage; exit 0;; esac
  [ "$#" -ge 2 ] || die "Missing value for $1"
  case "$1" in
    --owner) owner=$2;; --repo) repo=$2;; --pr) pr=$2;;
    --head) expected_head=$2;; --grace) grace=$2;; --interval) interval=$2;;
    --max-wait) max_wait=$2;;
    --initial-wait) printf 'Legacy --initial-wait is ignored; polling starts immediately.\n' >&2;;
    --offset) offset=$2;;
    --thread-id) thread_ids+=("$2");; --body-file) body_file=$2;; *) die "Unknown option: $1";;
  esac
  shift 2
done
for value in "$grace" "$interval" "$max_wait" "$offset"; do
  [[ "$value" =~ ^(0|[1-9][0-9]{0,6})$ ]] || die 'Times and offsets must be non-negative integers.'
done
[ "$interval" -gt 0 ] && [ "$interval" -le 60 ] || die 'Interval must be 1..60 seconds.'
for dep in gh tq; do command -v "$dep" >/dev/null || { printf 'Missing dependency: %s\n' "$dep" >&2; exit 1; }; done
gh_raw() {
  if command -v rtk >/dev/null; then rtk proxy gh "$@"; else gh "$@"; fi
}
api() { gh_raw api "$@" | tq -x -o json -c '.'; }
if [ "$command" = context ]; then
  args=()
  if [ -n "$owner$repo" ]; then
    [[ "$owner" =~ ^[A-Za-z0-9-]+$ && "$repo" =~ ^[A-Za-z0-9_.-]+$ ]] || die 'Supply both --owner and --repo.'
    args=("$owner/$repo")
  fi
  gh_raw repo view ${args[@]+"${args[@]}"} --json nameWithOwner,isFork,parent,defaultBranchRef | tq -x
  args=()
  [ -z "$owner" ] || args+=(--repo "$owner/$repo")
  [ -z "$pr" ] || args+=("$pr")
  gh_raw pr view ${args[@]+"${args[@]}"} --json number,url,headRefName,headRefOid,baseRefName,headRepositoryOwner,headRepository,isDraft,state | tq -x
  exit 0
fi
[[ "$owner" =~ ^[A-Za-z0-9-]+$ && "$repo" =~ ^[A-Za-z0-9_.-]+$ ]] || die 'Supply valid --owner and --repo names.'
[[ "$pr" =~ ^[1-9][0-9]{0,8}$ ]] || die 'PR must be a positive integer.'
[ -z "$expected_head" ] || [[ "$expected_head" =~ ^[0-9a-fA-F]{40}$ ]] || die 'Head must be a full 40-character SHA.'
if [ "$command" = resolve ]; then
  [ "${#thread_ids[@]}" -gt 0 ] || die 'Supply --thread-id.'
  for id in "${thread_ids[@]}"; do [[ "$id" =~ ^[A-Za-z0-9_=-]+$ ]] || die 'Invalid thread ID.'; done
fi
if [ "$command" = body ]; then
  [ -n "$body_file" ] || die 'Supply --body-file FILE.'
  [ -f "$body_file" ] && [ -r "$body_file" ] || die "Cannot read body file: $body_file"
  # `gh pr edit` on GitHub CLI releases before 2.72 queries the removed
  # Projects (classic) projectCards field and fails before writing. PATCH only
  # the body over REST, then read it back so the caller verifies GitHub's copy.
  expected=$(cat -- "$body_file")
  api --method PATCH "repos/$owner/$repo/pulls/$pr" -F "body=@$body_file" |
    tq -x '{action:"body_updated",number,url:.html_url,body_length:(.body|length)}'
  actual=$(api "repos/$owner/$repo/pulls/$pr" | tq -r '.body')
  [ "$actual" = "$expected" ] || { printf 'Read-back body differs from %s.\n' "$body_file" >&2; exit 1; }
  exit 0
fi

# Literal GraphQL documents keep $variables out of shell expansion. String
# variables use -f; only the GraphQL Int PR number uses -F.
review_fields='nodes { id author { __typename login } state submittedAt body url isMinimized commit { oid } } pageInfo { hasNextPage endCursor }'
thread_fields='nodes { id isResolved isOutdated path line comments(first:1) { nodes { databaseId createdAt author { __typename login } body url pullRequestReview { state commit { oid } } } } } pageInfo { hasNextPage endCursor }'
request_fields='nodes { requestedReviewer { __typename ... on Bot { login } ... on User { login } ... on Team { slug } } } pageInfo { hasNextPage endCursor }'
timeline_fields='nodes { ... on ReviewRequestedEvent { createdAt requestedReviewer { __typename ... on Bot { login } ... on User { login } ... on Team { slug } } } } pageInfo { hasNextPage endCursor }'
comment_fields='nodes { id author { __typename login } createdAt updatedAt isMinimized body url } pageInfo { hasNextPage endCursor }'
metadata='id headRefOid state isDraft url'
graphql() {
  local result
  result=$(api graphql "$@") || return 1
  if ! printf '%s\n' "$result" | tq -e 'type == "object" and ((.errors // []) | length == 0) and .data != null' >/dev/null; then
    printf '%s\n' "$result" | tq -x >&2
    printf 'GraphQL returned errors or missing data; stopping without mutation.\n' >&2
    return 1
  fi
  printf '%s\n' "$result"
}
pr_query() {
  graphql -f query="$1" -f owner="$owner" -f name="$repo" -F number="$pr" "${@:2}"
}
fetch_state() {
  local query payload connection fields extra cursor page next current_head
  query='query($owner:String!,$name:String!,$number:Int!){repository(owner:$owner,name:$name){pullRequest(number:$number){'
  local connections filter
  query="$query $metadata reviews(first:100){$review_fields} reviewThreads(first:100){$thread_fields}"
  connections=(reviews reviewThreads)
  if [ "$provider" = codex ]; then
    query="$query comments(first:100){$comment_fields} }}}"
    connections+=(comments)
    filter='codex-state.tq'
  else
    query="$query reviewRequests(first:100){$request_fields} timelineItems(first:100,itemTypes:[REVIEW_REQUESTED_EVENT]){$timeline_fields} }}}"
    connections+=(reviewRequests timelineItems)
    filter='review-state.tq'
  fi
  payload=$(pr_query "$query") || return 1
  payload=$(printf '%s\n' "$payload" | tq -e -o json -c '.data.repository.pullRequest // error("PR not found or inaccessible")') || return 1
  current_head=$(printf '%s\n' "$payload" | tq -r '.headRefOid')
  if [ -n "$expected_head" ] && [ "$current_head" != "$expected_head" ]; then
    printf 'PR head changed from %s to %s; rerun preflight.\n' "$expected_head" "$current_head" >&2; return 4
  fi
  expected_head=$current_head
  for connection in "${connections[@]}"; do
    printf '%s\n' "$payload" | tq -e --arg c "$connection" '(.[$c].nodes | type) == "array" and (.[$c].pageInfo.hasNextPage | type) == "boolean"' >/dev/null || return 1
    case "$connection" in
      comments) fields=$comment_fields; extra=;;
      reviews) fields=$review_fields; extra=;; reviewThreads) fields=$thread_fields; extra=;;
      reviewRequests) fields=$request_fields; extra=;; timelineItems) fields=$timeline_fields; extra=',itemTypes:[REVIEW_REQUESTED_EVENT]';;
    esac
    while [ "$(printf '%s\n' "$payload" | tq -r --arg c "$connection" '.[$c].pageInfo.hasNextPage')" = true ]; do
      cursor=$(printf '%s\n' "$payload" | tq -r --arg c "$connection" '.[$c].pageInfo.endCursor')
      [ -n "$cursor" ] && [ "$cursor" != null ] || { printf 'Missing pagination cursor.\n' >&2; return 1; }
      query='query($owner:String!,$name:String!,$number:Int!,$cursor:String!){repository(owner:$owner,name:$name){pullRequest(number:$number){'
      query="$query $metadata $connection(first:100,after:\$cursor$extra){$fields} }}}"
      page=$(pr_query "$query" -f cursor="$cursor") || return 1
      page=$(printf '%s\n' "$page" | tq -e -o json -c '.data.repository.pullRequest // error("PR disappeared")') || return 1
      [ "$(printf '%s\n' "$page" | tq -r '.headRefOid')" = "$expected_head" ] || { printf 'Head changed during pagination.\n' >&2; return 4; }
      printf '%s\n' "$page" | tq -e --arg c "$connection" '(.[$c].nodes | type) == "array" and (.[$c].pageInfo.hasNextPage | type) == "boolean"' >/dev/null || return 1
      next=$(printf '%s\n' "$page" | tq -r --arg c "$connection" '.[$c].pageInfo.endCursor')
      [ "$cursor" != "$next" ] || { printf 'Pagination cursor did not advance.\n' >&2; return 1; }
      payload=$(printf '%s\n%s\n' "$payload" "$page" | tq -s -o json -c --arg c "$connection" '.[0] as $old | .[1] as $new | $old | .[$c].nodes += $new[$c].nodes | .[$c].pageInfo = $new[$c].pageInfo') || return 1
    done
  done
  state=$(printf '%s\n' "$payload" | tq -e -o json -c -f "$script_dir/$filter") || return 1
}
display() {
  if [ "$provider" = codex ]; then
    printf '%s\n' "$state" | tq -x --argjson offset "$offset" '{url,head,reviewable,latest_request_at,in_flight,complete,clean,unresolved_count,latest_codex_review,reviews} + {threads:.threads[$offset:$offset+10], next_offset:(if (.threads | length) > $offset+10 then $offset+10 else null end)}'
    return
  fi
  printf '%s\n' "$state" | tq -x --argjson offset "$offset" '{url,head,reviewable,latest_copilot_request_at,in_flight,complete,clean,verdict,unresolved_count,latest_copilot_review} + {threads: .threads[$offset:$offset+10], next_offset: (if (.threads | length) > $offset+10 then $offset+10 else null end)}'
}
flag() { printf '%s\n' "$state" | tq -e ".$1" >/dev/null; }
check_ready() {
  if flag complete; then
    display
    if flag clean; then return 0; else return 2; fi
  fi
  display; return 3
}
sleep_until() {
  local remaining=$(( $1 - $(date +%s) ))
  [ "$remaining" -gt 0 ] || return 0
  [ "$remaining" -le "$interval" ] || remaining=$interval
  sleep "$remaining"
}
fetch_state
case "$command" in
  status|threads) display;;
  verify) check_ready;;
  ensure)
    deadline=$(( $(date +%s) + grace ))
    while true; do
      if flag complete || flag in_flight; then display; exit 0; fi
      if ! flag reviewable; then display; printf 'PR is draft or not open; no request sent.\n' >&2; exit 3; fi
      [ "$(date +%s)" -lt "$deadline" ] || break
      sleep_until "$deadline"
      fetch_state
    done
    # The last snapshot is the pre-mutation check. A transport error never
    # retries a write: it may already have reached GitHub.
    if [ "$provider" = codex ]; then
      flag requestable || { display; exit 3; }
      body=$(printf '@codex review\n\n<!-- cpr-loop-head: %s -->' "$expected_head")
      api --method POST "repos/$owner/$repo/issues/$pr/comments" -f body="$body" |
        tq -x -e 'select(.id != null) | {action:"requested_once",comment_id:.id}'
      exit 0
    fi
    api --method POST "repos/$owner/$repo/pulls/$pr/requested_reviewers" -f 'reviewers[]=copilot-pull-request-reviewer[bot]' |
      tq -x '{action:"requested_once",number,head:.head.sha,requested_reviewers:[.requested_reviewers[]?.login]}'
    ;;
  wait)
    deadline=$(( $(date +%s) + max_wait ))
    confirmed=
    while true; do
      if flag complete; then
        if [ "$provider" = codex ]; then
          review=$(printf '%s\n' "$state" | tq -r '.latest_codex_review.updatedAt')
        else
          review=$(printf '%s\n' "$state" | tq -r '.latest_copilot_review.id')
        fi
        if [ "$confirmed" = "$review" ]; then check_ready; exit $?; fi
        confirmed=$review
      else confirmed=; fi
      if [ "$(date +%s)" -ge "$deadline" ]; then display; printf 'Review wait timed out; no request sent.\n' >&2; exit 3; fi
      sleep_until "$deadline"
      fetch_state
    done
    ;;
  resolve)
    ids=copilot_thread_ids
    [ "$provider" != codex ] || ids=thread_ids
    # Validate every requested ID before resolving any. Membership includes
    # already-resolved threads so retries remain idempotent.
    for id in "${thread_ids[@]}"; do
      printf '%s\n' "$state" | tq -e --arg id "$id" --arg ids "$ids" 'any(.[$ids][]; . == $id)' >/dev/null || die "Not a $provider thread on this PR: $id"
    done
    for id in "${thread_ids[@]}"; do
      graphql -f query='mutation($threadId:ID!){resolveReviewThread(input:{threadId:$threadId}){thread{id isResolved}}}' -f threadId="$id" |
        tq -x -e '.data.resolveReviewThread.thread | select(.isResolved == true)'
    done
    ;;
esac
