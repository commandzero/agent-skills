#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

for tool in tq shellcheck; do
  if ! command -v "$tool" >/dev/null; then
    printf 'Missing dependency: %s\n' "$tool" >&2
    exit 1
  fi
done

frontmatter() {
  awk '
    NR == 1 && $0 != "---" { exit 1 }
    NR == 1 { next }
    $0 == "---" { closed = 1; exit }
    { print }
    END { if (!closed) exit 1 }
  ' "$1"
}

printf 'Checking skill metadata\n'
for skill_dir in skills/*; do
  skill_name=${skill_dir##*/}
  # shellcheck disable=SC2016
  if ! frontmatter "$skill_dir/SKILL.md" | tq -i yaml -s -o json -e --arg name "$skill_name" '
    length == 1 and (.[0] | type == "object" and .name == $name
      and (.description | type == "string" and test("\\S")))
  ' >/dev/null; then
    printf 'Invalid frontmatter in %s/SKILL.md\n' "$skill_dir" >&2
    exit 1
  fi
  if ! tq -i yaml -s -o json -e '
    length == 1 and (.[0] | type == "object"
      and (.interface | type == "object"
        and all(.display_name, .short_description, .default_prompt; type == "string" and test("\\S")))
      and ((has("policy") | not) or (.policy | type == "object"
        and (.allow_implicit_invocation | type == "boolean"))))
  ' "$skill_dir/agents/openai.yaml" >/dev/null; then
    printf 'Invalid agent metadata in %s/agents/openai.yaml\n' "$skill_dir" >&2
    exit 1
  fi
done

printf 'Checking Bash syntax and running ShellCheck\n'
find scripts skills -type f -name '*.sh' -print0 |
  while IFS= read -r -d '' script; do
    bash -n "$script"
    shellcheck --shell=bash "$script"
  done

# Test each packaged skill with no sibling skills available.
isolated=$(mktemp -d)
trap 'rm -rf -- "$isolated"' EXIT
for skill in cpr-loop codex-review; do
  mkdir "$isolated/$skill"
  cp -R "skills/$skill" "$isolated/$skill/"
done
bash "$isolated/cpr-loop/cpr-loop/scripts/copilot-review-test.sh"
bash "$isolated/codex-review/codex-review/scripts/codex-review-test.sh"
bash scripts/post-pr-cleanup-test.sh
