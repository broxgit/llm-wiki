#!/usr/bin/env bash
# llm-wiki's release version, and the checks before a release. Run it in a checkout.
#
#   scripts/release.sh lint
#       The version in .claude-plugin/plugin.json is MAJOR.MINOR.PATCH and not lower than
#       the newest release tag. CI's lint job runs it on every change. It doesn't ask for a
#       new version: main may be ahead of the last release with the same one.
#   scripts/release.sh check [--tag v<version>] [--main <ref>] [--stable <ref>]
#       Whether the commit (HEAD, or the tag's) may be released, and if so its release notes
#       on standard output. A person runs it before tagging, and the release workflow runs it
#       with --tag on the tag that was pushed. Each problem is a line on standard error.
#       main is origin/main when there is one, and the branch main otherwise. stable is
#       origin/stable: where it exists, the previous release is the newest one it holds.
#   scripts/release.sh tested --commit <40-hex commit>
#       Whether CI already tested the commit as a push to main, so a release of it needn't
#       test it again. Prints true or false on standard output, and why on standard error,
#       in one line. Exit 0 either way, 2 called wrongly. The release workflow's check job
#       runs it on the tag's commit; it reads GitHub with gh, in GH_REPO, and needs
#       actions: read. Anything it can't be sure of is false, and the release tests as before.
#       True only when all of these hold:
#         - GitHub has a run of .github/workflows/ci.yml for the commit, a push to main in
#           GH_REPO itself, completed and successful. A run started by hand or for a pull
#           request is not one;
#         - in that run's latest attempt the jobs lint, go, helper and release passed, and
#           the smoke parts that passed are exactly the ones ci.yml's matrix names, read from
#           the commit. A job that was skipped, as the suite is for a change to the guides
#           alone, didn't pass;
#         - the helper release the commit's helper.lock names is published: CI's release job
#           publishes it, and the release workflow then has no build of its own to publish.
#
# The version is set in one place, .claude-plugin/plugin.json, and a release is a tag
# v<version> on a commit of main. Claude Code installs a plugin again only when its version
# changes, and keeps the files it cached for a version it has seen, so check refuses:
#   - a version that isn't MAJOR.MINOR.PATCH, or a tag that doesn't name it;
#   - a version that already has a tag, or isn't above every release tag;
#   - a commit that isn't on main's own line (its first parents), the line people who follow
#     main install from;
#   - a commit that didn't set the version, or a version an earlier commit of main's line
#     already had (set, taken back, set again): people who follow main took that earlier
#     commit as this version, and would never be given this one under it;
#   - NEWS.md with no entry since the previous release;
#   - a shallow clone, in both modes: the history and tags it reads aren't all there.
# The notes are the NEWS.md entries since the previous release: the "## " sections whose heading
# NEWS.md didn't have at its tag. The previous release is the newest release tag below this
# version that stable holds, so a tag whose release failed is not one; with no stable, the
# newest tag below it. For the first release, every entry.
#
# A release tag is v and three numbers. Other tags, such as helper-<hash>, are not releases.
# Bash 3.2 and on. Exit 0 yes, 1 no, 2 called wrongly.
set -euo pipefail
export LC_ALL=C

MANIFEST=.claude-plugin/plugin.json
NUM='(0|[1-9][0-9]{0,8})'
SEMVER="^$NUM\\.$NUM\\.$NUM\$"
NL='
'

usage() {
  echo "usage: scripts/release.sh lint | check [--tag v<version>] [--main <ref>] [--stable <ref>] | tested --commit <40-hex commit>" >&2
  exit 2
}

PROBLEMS=0
problem() {
  printf 'error: %s\n' "$1" >&2
  PROBLEMS=$((PROBLEMS + 1))
}

# version_in <text of plugin.json>: the version on its top-level "version" line, as wiki.sh
# reads it. Empty when there is none. No early exit in the pipe: pipefail would end the script.
version_in() {
  printf '%s\n' "$1" | sed -n 's/^  "version": *"\([^"]*\)",*$/\1/p' | sed -n 1p
}

# json_version <text of plugin.json>: the version as a JSON parser reads it, or nothing.
json_version() {
  printf '%s' "$1" | python3 -c '
import json, sys
v = json.load(sys.stdin).get("version")
print(v if isinstance(v, str) else "")' 2>/dev/null || true
}

is_semver() { [[ "$1" =~ $SEMVER ]]; }

# vcmp <a> <b>: lt, eq or gt, for two versions is_semver accepts.
vcmp() {
  local a1 a2 a3 b1 b2 b3 r
  a1="${1%%.*}"; r="${1#*.}"; a2="${r%%.*}"; a3="${r#*.}"
  b1="${2%%.*}"; r="${2#*.}"; b2="${r%%.*}"; b3="${r#*.}"
  if [ "$a1" -ne "$b1" ]; then [ "$a1" -lt "$b1" ] && echo lt || echo gt
  elif [ "$a2" -ne "$b2" ]; then [ "$a2" -lt "$b2" ] && echo lt || echo gt
  elif [ "$a3" -ne "$b3" ]; then [ "$a3" -lt "$b3" ] && echo lt || echo gt
  else echo eq; fi
}

# releases [<tag to leave out>]: the release tags here, one version a line, highest first.
releases() {
  local t
  git tag -l 'v*' | while IFS= read -r t; do
    [ "$t" != "${1:-}" ] || continue
    if is_semver "${t#v}"; then printf '%s\n' "${t#v}"; fi
  done | sort -t . -k 1,1nr -k 2,2nr -k 3,3nr
}

# at <commit> <path>: the file as the commit has it, or nothing.
at() { git show "$1:$2" 2>/dev/null || true; }

# manifest_version <text of plugin.json> <where>: its version, or a problem on stderr and 1.
manifest_version() {
  local v j
  if [ -z "$1" ]; then
    printf 'error: %s has no %s. Do: run this in an llm-wiki checkout.\n' "$2" "$MANIFEST" >&2
    return 1
  fi
  v="$(version_in "$1")"
  if [ -z "$v" ]; then
    printf 'error: %s has no "version" line. Do: add one under "name", two spaces in: "version": "1.0.0",\n' "$MANIFEST" >&2
    return 1
  fi
  if ! is_semver "$v"; then
    printf 'error: %s says version "%s", which isn'"'"'t MAJOR.MINOR.PATCH. Do: set it to three numbers, such as 1.2.0.\n' "$MANIFEST" "$v" >&2
    return 1
  fi
  if command -v python3 >/dev/null 2>&1; then
    j="$(json_version "$1")"
    if [ "$j" != "$v" ]; then
      printf 'error: %s'"'"'s "version" line says %s, but as JSON its version is "%s". wiki.sh reads the line. Do: keep one top-level "version", on a line of its own.\n' "$MANIFEST" "$v" "$j" >&2
      return 1
    fi
  fi
  printf '%s' "$v"
}

# What gh prints for each run of ci.yml, for each job of a run, and for a release: a line each,
# tab-separated. A field GitHub left out is empty, and then the line matches nothing.
RUNS_JQ='.workflow_runs[] | [(.id | tostring), .head_sha, .event, .head_branch, .status, .conclusion, .path, .head_repository.full_name, .repository.full_name] | @tsv'
JOBS_JQ='.jobs[] | [.name, .status, .conclusion, (.run_id | tostring), .head_sha] | @tsv'
RELEASE_JQ='[.tagName, (.isDraft | tostring)] | @tsv'
# The jobs of ci.yml that must have passed besides the smoke parts. tests/smoke.sh checks each
# is a job of ci.yml.
TESTED_JOBS="lint go helper release"
SHA_RE='^[0-9a-f]{40}$'
REPO_RE='^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$'
SYSTEMS_RE='^[a-z0-9.-]+(, *[a-z0-9.-]+)*$'
PARTS_RE='^[0-9]+(, *[0-9]+)*$'

# untested <why>: the answer false, and why, in one line.
untested() {
  printf 'tested: %s, so the release runs the tests itself.\n' "$1" >&2
  echo false
  exit 0
}

# tested --commit <sha>: true when CI's run for a push of the commit to main passed every job
# the release would run, and the helper release it names is published; otherwise false. What
# GitHub says is compared, never run, and a gh that fails is a no.
tested() {
  local commit="" repo ci src systems parts want p s runs run="" n=0 joblist passed="" j c got short
  local id sha event branch status conclusion path head base more name rid
  local TAB
  TAB="$(printf '\t')"
  while [ $# -gt 0 ]; do
    case "$1" in
      --commit) [ $# -ge 2 ] && [ -n "$2" ] || usage; commit="$2"; shift 2 ;;
      *) usage ;;
    esac
  done
  [ -n "$commit" ] || usage
  if ! [[ "$commit" =~ $SHA_RE ]]; then
    echo "error: --commit takes a commit's whole id, 40 hex digits, as git rev-parse prints it. Do: give that." >&2
    exit 2
  fi
  short="${commit:0:12}"
  repo="${GH_REPO:-}"
  [[ "$repo" =~ $REPO_RE ]] || untested "GH_REPO doesn't name a repository as owner/name"
  command -v gh >/dev/null 2>&1 || untested "gh isn't installed"
  git rev-parse -q --verify "$commit^{commit}" >/dev/null 2>&1 || untested "$short isn't a commit here"

  # The smoke parts ci.yml's matrix runs, as the commit has it, each by its job's name.
  ci="$(at "$commit" .github/workflows/ci.yml)"
  systems="$(printf '%s\n' "$ci" | sed -n '/^  smoke:$/,/^  [a-z]/p' | sed -n 's/^        os: \[\(.*\)\]$/\1/p')"
  parts="$(printf '%s\n' "$ci" | sed -n '/^  smoke:$/,/^  [a-z]/p' | sed -n 's/^        part: \[\(.*\)\]$/\1/p')"
  [[ "$systems" =~ $SYSTEMS_RE ]] && [[ "$parts" =~ $PARTS_RE ]] \
    || untested "ci.yml at $short has no smoke matrix of systems and parts that this can read"
  want=""
  for p in $(printf '%s' "$parts" | tr -d ' ' | tr ',' ' '); do
    for s in $(printf '%s' "$systems" | tr -d ' ' | tr ',' ' '); do
      want="${want}smoke part $p ($s)$NL"
    done
  done
  want="$(printf '%s' "$want" | sort -u)"

  src="$(at "$commit" helper.lock | sed -n 's/^source //p')"
  [[ "$src" =~ ^[0-9a-f]+$ ]] || untested "helper.lock at $short names no source hash"

  runs="$(gh api --paginate "repos/$repo/actions/workflows/ci.yml/runs?head_sha=$commit&event=push&branch=main&status=success&per_page=100" --jq "$RUNS_JQ" 2>/dev/null)" \
    || untested "GitHub's runs of ci.yml for $short can't be read"
  while IFS="$TAB" read -r id sha event branch status conclusion path head base more; do
    if [[ "$id" =~ ^[1-9][0-9]*$ ]] && [ "$sha" = "$commit" ] && [ "$event" = push ] && [ "$branch" = main ] \
      && [ "$status" = completed ] && [ "$conclusion" = success ] && [ "$path" = .github/workflows/ci.yml ] \
      && [ "$head" = "$repo" ] && [ "$base" = "$repo" ] && [ -z "$more" ]; then
      run="$id"
      n=$((n + 1))
    fi
  done <<EOF
$runs
EOF
  [ "$n" -gt 0 ] || untested "GitHub has no run of ci.yml that passed on $short as a push to main of $repo"
  [ "$n" = 1 ] || untested "GitHub has $n runs of ci.yml that passed on $short as a push to main, and one was expected"

  joblist="$(gh api --paginate "repos/$repo/actions/runs/$run/jobs?filter=latest&per_page=100" --jq "$JOBS_JQ" 2>/dev/null)" \
    || untested "the jobs of CI run $run can't be read"
  while IFS="$TAB" read -r name status conclusion rid sha more; do
    [ -n "$name$status$conclusion$rid$sha$more" ] || continue
    { [ "$rid" = "$run" ] && [ "$sha" = "$commit" ] && [ -z "$more" ]; } || untested "CI run $run lists a job that isn't its own"
    if [ "$status" = completed ] && [ "$conclusion" = success ]; then passed="$passed$name$NL"; fi
  done <<EOF
$joblist
EOF
  for j in $TESTED_JOBS; do
    c="$(printf '%s' "$passed" | grep -cxF -- "$j" || true)"
    [ "$c" = 1 ] || untested "the job $j didn't pass in CI run $run"
  done
  got="$(printf '%s' "$passed" | grep '^smoke part ' | sort || true)"
  [ -n "$want" ] && [ "$got" = "$want" ] || untested "the smoke parts that passed in CI run $run aren't the $(printf '%s\n' "$want" | grep -c .) ci.yml names"

  got="$(gh release view "helper-$src" --json tagName,isDraft --jq "$RELEASE_JQ" 2>/dev/null)" \
    || untested "the helper release helper-$src isn't published"
  [ "$got" = "helper-$src${TAB}false" ] || untested "helper-$src is there, but not as a published release"

  printf 'tested: CI run %s passed every job the release would run on %s, as a push to main, and helper-%s is published, so the release doesn'"'"'t test it again.\n' "$run" "$short" "$src" >&2
  echo true
}

[ $# -ge 1 ] || usage
mode="$1"
shift
# tested reads files from the commit and the rest from GitHub, so a shallow clone is no matter.
if [ "$mode" = tested ]; then
  tested "$@"
  exit 0
fi
top="$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "error: this isn't a git checkout. Do: run it in an llm-wiki checkout." >&2; exit 1; }
cd "$top"
# A shallow clone has neither the history nor, often, the tags: every check would pass on
# what is missing.
if [ "$(git rev-parse --is-shallow-repository 2>/dev/null)" = true ] || [ -f "$(git rev-parse --git-common-dir 2>/dev/null)/shallow" ]; then
  echo "error: this is a shallow clone, so the history and tags this checks aren't all here. Do: git fetch --unshallow --tags, then run this again. In CI, check out with fetch-depth: 0." >&2
  exit 1
fi

case "$mode" in
  lint)
    [ $# -eq 0 ] || usage
    v="$(manifest_version "$(cat "$MANIFEST" 2>/dev/null || true)" "This checkout")" || exit 1
    newest="$(releases | sed -n 1p)"
    if [ -n "$newest" ] && [ "$(vcmp "$v" "$newest")" = lt ]; then
      echo "error: $MANIFEST says $v, lower than the newest release tag, v$newest. Do: if v$newest was tagged by mistake, delete it (git push origin :refs/tags/v$newest, then git tag -d v$newest); otherwise set the version to $newest, or higher for a new release." >&2
      exit 1
    fi
    if [ -n "$newest" ]; then echo "version $v, newest release v$newest"; else echo "version $v, no release yet"; fi
    exit 0
    ;;
  check) ;;
  *) usage ;;
esac

tag="" main="" stable=""
while [ $# -gt 0 ]; do
  case "$1" in
    --tag) [ $# -ge 2 ] && [ -n "$2" ] || usage; tag="$2"; shift 2 ;;
    --main) [ $# -ge 2 ] && [ -n "$2" ] || usage; main="$2"; shift 2 ;;
    --stable) [ $# -ge 2 ] && [ -n "$2" ] || usage; stable="$2"; shift 2 ;;
    *) usage ;;
  esac
done

if [ -n "$tag" ]; then
  commit="$(git rev-parse -q --verify "refs/tags/$tag^{commit}" 2>/dev/null || true)"
  [ -n "$commit" ] || { echo "error: there is no tag $tag here. Do: git fetch --tags, then run this again." >&2; exit 1; }
else
  commit="$(git rev-parse -q --verify 'HEAD^{commit}' 2>/dev/null || true)"
  [ -n "$commit" ] || { echo "error: this checkout has no commit yet." >&2; exit 1; }
fi
short="$(git rev-parse --short "$commit")"
if [ -z "$main" ]; then
  if git rev-parse -q --verify refs/remotes/origin/main >/dev/null; then main=refs/remotes/origin/main; else main=refs/heads/main; fi
fi
main_commit="$(git rev-parse -q --verify "$main^{commit}" 2>/dev/null || true)"
if [ -n "$stable" ]; then
  stable_commit="$(git rev-parse -q --verify "$stable^{commit}" 2>/dev/null || true)"
  [ -n "$stable_commit" ] || { echo "error: there is no $stable here. Do: name a ref that exists, or leave --stable out." >&2; exit 1; }
else
  stable_commit="$(git rev-parse -q --verify 'refs/remotes/origin/stable^{commit}' 2>/dev/null || true)"
fi

v="$(manifest_version "$(at "$commit" "$MANIFEST")" "Commit $short")" || { PROBLEMS=$((PROBLEMS + 1)); v=""; }

newest=""
if [ -n "$v" ]; then
  if [ -n "$tag" ] && [ "$tag" != "v$v" ]; then
    problem "the tag is $tag, but $MANIFEST at $short says $v. Do: delete the tag (git push origin :refs/tags/$tag), and tag the commit whose $MANIFEST says the version you mean."
  fi
  if [ -z "$tag" ] && git rev-parse -q --verify "refs/tags/v$v" >/dev/null; then
    problem "v$v is already a release. A version is never used twice: Claude Code keeps the files it has for a version it has seen. Do: raise the version in $MANIFEST."
  fi
  newest="$(releases "$tag" | sed -n 1p)"
  if [ -n "$newest" ] && [ "$(vcmp "$v" "$newest")" != gt ]; then
    problem "$v isn't above the newest release tag, v$newest. A number is never used twice, even one whose release failed. Do: set $MANIFEST's version higher than $newest; or, if v$newest was tagged by mistake and never released, delete that tag."
  fi
fi

if [ -z "$main_commit" ]; then
  problem "there is no $main here, so it can't be told whether $short is on main. Do: git fetch origin main, then run this again."
else
  # Read whole, not into grep -q, whose early exit would fail the pipe.
  line="$NL$(git rev-list --first-parent "$main_commit")$NL"
  case "$line" in
    *"$NL$commit$NL"*) ;;
    *) problem "$short isn't on main's own line, the commits people who follow main install. Do: tag a commit of main: the merge into it, not a commit of the branch." ;;
  esac
fi

if [ -n "$v" ]; then
  # The commits of main's own line that changed plugin.json, newest first, each read for the
  # version it left. The first run of this version is the one that reaches this commit, and
  # its oldest commit set it. Past a commit with another version, this version again is an
  # earlier time main had it: set, taken back, and set again.
  set_at="" earlier="" state=run
  while IFS= read -r c; do
    [ -n "$c" ] || continue
    cv="$(version_in "$(at "$c" "$MANIFEST")")"
    case "$state" in
      run) if [ "$cv" = "$v" ]; then set_at="$c"; else state=gap; fi ;;
      gap) if [ "$cv" = "$v" ]; then earlier="$c"; state=found; fi ;;
      found) if [ "$cv" = "$v" ]; then earlier="$c"; else break; fi ;;
    esac
  done <<EOF
$(git rev-list --first-parent "$commit" -- "$MANIFEST")
EOF
  if [ -n "$set_at" ] && [ "$set_at" != "$commit" ]; then
    first="$(git rev-parse --short "$set_at")"
    problem "$MANIFEST already said $v before $short. People who follow main installed $first as $v, and Claude Code won't give them another commit under the same number. Do: tag $first, the commit that set $v, or raise the version."
  fi
  if [ -n "$earlier" ]; then
    first="$(git rev-parse --short "$earlier")"
    problem "an earlier commit of main, $first, already set $v, before the version changed away from it. People who follow main may have installed it as $v, and Claude Code won't give them another commit under the same number. Do: raise the version above $v."
  fi
fi

# The notes: NEWS.md's entries whose heading the previous release's NEWS.md didn't have. The
# previous release is the newest release tag below this version that stable holds, so a tag
# whose release failed doesn't count; with no stable, the newest tag below it.
prev=""
if [ -n "$v" ]; then
  while IFS= read -r r; do
    [ -n "$r" ] || continue
    [ "$(vcmp "$r" "$v")" = lt ] || continue
    if [ -n "$stable_commit" ] && ! git merge-base --is-ancestor "refs/tags/v$r" "$stable_commit" 2>/dev/null; then continue; fi
    prev="$r"
    break
  done <<EOF
$(releases "$tag")
EOF
fi
# The headings go through a file: NEWS.md grows past what one environment variable may hold
# (128 KiB on Linux), and awk's -v would read a backslash in a heading as an escape.
tmp="$(mktemp -d)" || exit 2
trap 'rm -rf "$tmp"' EXIT
: > "$tmp/old"
if [ -n "$prev" ]; then at "refs/tags/v$prev" NEWS.md | grep '^## ' > "$tmp/old" || true; fi
notes="$(at "$commit" NEWS.md | HEADS="$tmp/old" awk '
  BEGIN { f = ENVIRON["HEADS"]; while ((getline l < f) > 0) seen[l] = 1; close(f) }
  /^## / { keep = !($0 in seen) }
  keep {
    if ($0 == "") { blank++; next }
    if (printed) for (; blank > 0; blank--) print ""
    blank = 0; printed = 1; print
  }')"
if [ -z "$notes" ]; then
  problem "NEWS.md at $short has no entry since ${prev:+v}${prev:-the first commit}. Do: add an entry to NEWS.md for what this release brings."
fi

if [ "$PROBLEMS" -gt 0 ]; then
  echo "Not a release: $PROBLEMS problem(s) above, at $short." >&2
  exit 1
fi
printf '%s\n' "$notes"
echo "v$v at $short may be released${prev:+, after v$prev}. Its notes are above." >&2
