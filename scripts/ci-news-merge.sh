#!/usr/bin/env bash
# Says whether a pull request's new commit can skip the test suite because all it does is
# merge main into the branch, where git's only conflict was NEWS.md and it was resolved by
# keeping every entry. CI's `changes` job runs it when scripts/ci-changes.sh said the suite
# is needed. It prints false to skip and true to run, and says why on standard error.
#
#   scripts/ci-news-merge.sh <event> <base commit> <head commit>
#
# Every pull request adds an entry at the top of NEWS.md, so each merge to main leaves the
# others conflicting there and nowhere else. Resolving that makes a new commit, and the
# suite ran again on it although nothing it tests changed. Main's branch protection doesn't
# require a branch to be up to date, so a pull request with no conflict merges without its
# combination with main being tested either: main's own run tests that. This skips no more.
#
# All of this must hold, and anything it can't be sure of runs the suite:
#   - the event is a pull request, and the head commit H has exactly two parents: P1, not
#     on the base branch, and P2, on it (a commit of main);
#   - P1 and P2 have one merge base, and redoing the merge with git merge-tree conflicts in
#     NEWS.md and nothing else. A merge with no conflict at all runs the suite: nothing made
#     it necessary, so it was made to test the branch with main;
#   - H's tree is the redone merge's in every path but NEWS.md, counting modes, deletions
#     and submodules, and H's NEWS.md is a plain file with no conflict markers that has
#     every "## " entry heading P1's and P2's have;
#   - P1 passed: on P1, every check GitHub Actions ran has finished, none failed, and
#     changes, lint and both required smoke checks passed. The required smoke checks pass
#     only when the whole workflow did, or when P1 itself needed no suite by these rules
#     or scripts/ci-changes.sh. Read with `gh api`, which needs checks: read.
# CI's lint job runs the suite's News section on every change, so H's NEWS.md is still
# checked for what the suite checks it for.
set -euo pipefail

# The checks P1 must have passed. smoke-result's name, for each system, is what branch
# protection requires; tests/smoke.sh checks this list against .github/workflows/ci.yml.
REQUIRED="changes
lint
smoke (ubuntu-latest)
smoke (macos-latest)"
# What gh api prints for each check run GitHub Actions made: name, status and conclusion.
JQ='.check_runs[] | select(.app.slug == "github-actions") | [.name, .status, (.conclusion // "")] | @tsv'

run() {
  printf 'news merge: %s, so the suite runs.\n' "$1" >&2
  echo true
  exit 0
}

event="${1:-}" base="${2:-}" head="${3:-}"
[ "$event" = pull_request ] || run "not a pull request"
[ -n "$base" ] && [ -n "$head" ] || run "no base or head commit was given"
git cat-file -e "$base^{commit}" 2>/dev/null || run "the base commit isn't here"
git cat-file -e "$head^{commit}" 2>/dev/null || run "the head commit isn't here"

parents="$(git rev-list --parents -n 1 "$head" 2>/dev/null)" || run "the head commit's parents can't be read"
read -r _ p1 p2 more <<EOF
$parents
EOF
[ -n "${p2:-}" ] || run "the head commit is not a merge"
[ -z "${more:-}" ] || run "the head commit merges more than two commits"

# 0 is yes and 1 is no. Anything else is an error, and neither.
rc=0; git merge-base --is-ancestor "$p2" "$base" 2>/dev/null || rc=$?
[ "$rc" = 0 ] || run "its second parent is not on the base branch"
rc=0; git merge-base --is-ancestor "$p1" "$base" 2>/dev/null || rc=$?
[ "$rc" = 1 ] || run "its first parent is on the base branch, or that can't be told"
bases="$(git merge-base --all "$p1" "$p2" 2>/dev/null)" || run "its parents have no merge base"
[ "$(printf '%s\n' "$bases" | grep -c .)" = 1 ] || run "its parents have more than one merge base"

# Exit 1 is a conflict, and also some errors, such as a commit it can't find: what it
# printed has to be a tree and a list of conflicted files as well.
rc=0
redone="$(git merge-tree --write-tree --name-only --no-messages "$p1" "$p2" 2>/dev/null)" || rc=$?
[ "$rc" != 0 ] || run "merging main into the branch had no conflict"
[ "$rc" = 1 ] || run "git merge-tree failed (exit $rc)"
tree="$(printf '%s\n' "$redone" | sed -n 1p)"
conflicted="$(printf '%s\n' "$redone" | sed 1d)"
[ -n "$tree" ] && git cat-file -e "$tree^{tree}" 2>/dev/null || run "git merge-tree wrote no tree"
[ "$conflicted" = NEWS.md ] || run "the merge's conflicts are not NEWS.md alone: $(printf '%s' "$conflicted" | tr '\n' ' ')"

# Every path but NEWS.md as git merged it. A submodule counts whatever the config says.
changed="$(git diff --name-only --no-renames --ignore-submodules=none "$tree" "$head" 2>/dev/null)" || run "the merge can't be compared with the head commit"
[ "$changed" = NEWS.md ] || run "the head commit differs from git's merge in more than NEWS.md: $(printf '%s' "$changed" | tr '\n' ' ')"

[ "$(git ls-tree "$head" -- NEWS.md | cut -c 1-11)" = "100644 blob" ] || run "NEWS.md in the head commit is not a plain file"
news="$(git show "$head:NEWS.md" 2>/dev/null)" || run "NEWS.md in the head commit can't be read"
# Here-documents, not pipes into grep -q: with pipefail, a grep that stops at the first
# match can fail the pipe, and a match would read as none.
! grep -qE '^(<<<<<<<|=======|>>>>>>>|[|]{7})' <<EOF || run "NEWS.md in the head commit has a conflict marker"
$news
EOF
theirs="$( { git show "$p1:NEWS.md" && git show "$p2:NEWS.md"; } 2>/dev/null)" || run "NEWS.md can't be read in both parents"
missing=""
while IFS= read -r h; do
  grep -qxF -- "$h" <<EON || missing="$missing $h;"
$news
EON
done <<EOF
$(printf '%s\n' "$theirs" | grep '^## ' || true)
EOF
[ -z "$missing" ] || run "NEWS.md in the head commit lost entries:$missing"

[ -n "${GH_REPO:-}" ] || run "GH_REPO is not set"
checks="$(gh api --paginate "repos/$GH_REPO/commits/$p1/check-runs?filter=latest&per_page=100" --jq "$JQ" 2>/dev/null)" || run "the checks on $p1 can't be read"
[ -n "$checks" ] || run "$p1 has no checks yet"
TAB="$(printf '\t')"
while IFS="$TAB" read -r name status conclusion; do
  [ -n "$name" ] || continue
  [ "$status" = completed ] || run "the check \"$name\" on $p1 hasn't finished"
  case "$conclusion" in success | skipped) ;; *) run "the check \"$name\" on $p1 ended $conclusion" ;; esac
done <<EOF
$checks
EOF
while IFS= read -r want; do
  grep -qxF -- "$want${TAB}completed${TAB}success" <<EOC || run "the check \"$want\" on $p1 didn't pass"
$checks
EOC
done <<EOF
$REQUIRED
EOF

printf 'news merge: %s only merges %s, where the one conflict was NEWS.md, into %s, which passed, so the suite is skipped.\n' "$head" "$p2" "$p1" >&2
echo false
