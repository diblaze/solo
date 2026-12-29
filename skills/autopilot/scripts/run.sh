#!/usr/bin/env bash
# The record of one unattended run. Every command works only from the run's own work tree and branch.
#   start <base>             records a run for the request on stdin; needs a fresh branch and a clean tree
#   allow <run> plan <slug>  validates the plan, creates or reuses its issue and records approval
#   check <run> [<slug>]     checks a live run and, for execution, its plan without spending an attempt
#   spend <run> dispatch     counts one agent dispatch, before it starts
#   pause <run> <reason>     stops the run for the user
#   resume <run>             on the user's request: new deadline, current policy, counters kept
#   status [<run>]           prints the state line, then what a new session needs; changes nothing
#   finish <run>             ends the run on clean local commits
# Exit 0 is the only yes. 3: refused and paused. 1: refused or failed. 2: bad arguments.
# State lives in ${XDG_STATE_HOME:-$HOME/.local/state}/solo/autopilot/<run>/, for this account only.
set -euo pipefail
unset CDPATH GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_COMMON_DIR GIT_PREFIX
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
plan="$(cd "$here/../../plan/scripts" && pwd)"
. "$plan/common.sh"
root="$PWD" # common.sh moved here
. "$here/policy.sh"
command -v flock >/dev/null 2>&1 || die "flock is required"
umask 077
runs="${XDG_STATE_HOME:-$HOME/.local/state}/solo/autopilot"
branch="$(git symbolic-ref -q HEAD)" || branch=""
branch="${branch#refs/heads/}"
usage() {
  echo "usage: ${0##*/} start <base> | allow <run> plan <slug> | check <run> [<slug>] | spend <run> dispatch | pause <run> <reason> | resume <run> | status [<run>] | finish <run>" >&2
  exit 2
}

# get, is and put run jq on the loaded run's state: print a value, test one, replace the file in one move.
get() { jq -r "$@" "$dir/state.json"; }
is() { jq -e "$@" "$dir/state.json" >/dev/null; }
put() {
  local new
  new="$(mktemp "$dir/new.XXXXXX")" && jq "$@" "$dir/state.json" >"$new" && mv -f -- "$new" "$dir/state.json" ||
    die "cannot write $dir"
}
# Held until exit. Close fd 9 in helpers that may start a daemon.
lock() { exec 9>>"$runs/lock" && flock 9 || die "cannot lock $runs"; }
line() {
  get --argjson now "$(date +%s)" '
    (if .state != "finished" and $now >= .deadline then "expired" else .state end) as $state
    | "autopilot \(.run): \($state) step=\(.step)"'
}
stop() { put --arg why "$1" '.state = "paused" | .reason = ($why | gsub("\\s+"; " "))'; line; }
halt() { stop "$1"; echo "${0##*/}: paused: $1" >&2; exit 3; }

# own: this work tree's unfinished run, else its last finished one, else nothing.
own() {
  local files=("$runs"/run-*/state.json)
  [[ -e ${files[0]} ]] || return 0
  jq -rs --arg root "$root" '
    map(select(.worktree == $root)) | sort_by(.state != "finished", .started) | last | .run // empty' "${files[@]}"
}
vacant() {
  local prior
  prior="$(own)"
  [[ -z $prior || "$(jq -r .state "$runs/$prior/state.json")" == finished ]] ||
    die "$prior already belongs to this work tree; resume or finish it. Only the user may drop it, by deleting $runs/$prior"
}
load() {
  local path
  [[ $1 =~ ^run-[A-Za-z0-9]{8}$ ]] || die "not a run: $1"
  id="$1" dir="$runs/$1"
  for path in "$runs" "$dir" "$dir/state.json"; do private "$path"; done
  is --arg root "$root" --arg branch "$branch" '.worktree == $root and .branch == $branch' ||
    die "$id belongs to $(get .worktree) on $(get .branch), not to $root on ${branch:-a detached HEAD}"
}
check_history() {
  [[ "$(git symbolic-ref -q HEAD)" == "refs/heads/$branch" ]] || halt "the branch changed from $branch"
  git merge-base --is-ancestor "$(get .revision)" HEAD || halt "$branch no longer descends from the recorded revision"
}
clean() {
  local changes
  changes="$(git status --porcelain --untracked-files=normal --ignore-submodules=none)" && [[ -z $changes ]]
}
# Recheck after potentially slow validation, too, before any issue write.
gate() {
  local content data repo
  repo="$(repository 9>&- 2>&1)" || halt "$repo"
  is --arg repo "$repo" '.repository == $repo' || halt "the current repository is not $(get .repository)"
  check_history
  data="$(snapshot 2>&1)" || halt "$data"
  content="$(digest "$data")" || halt "cannot hash the policy"
  is --arg content "$content" '.policy == $content' || halt "the policy changed since the run recorded it"
  is --argjson now "$(date +%s)" '$now < .deadline' || halt "the deadline passed, the run is expired"
}
active() {
  load "$1"
  lock
  if is '.state == "paused"'; then line; echo "${0##*/}: already paused: $(get .reason)" >&2; exit 3; fi
  is '.state == "running"' || die "$id is $(get .state)"
  if [[ ${2:-} == plan ]]; then put 'del(.approval)'; fi
  gate
}

start() {
  local base="$1" request data content repo allowed revision remote value name live="" dir
  request="$(cat)"
  [[ $request == *[![:space:]]* ]] || die "no request on stdin"
  vacant
  data="$(snapshot)"
  content="$(digest "$data")"
  repo="$(repository)"
  allowed="$(entry "$repo" "$data")"
  [[ "$(jq -r .base <<<"$allowed")" == "$base" ]] || die "$base is not the policy's base for $repo"
  [[ -n $branch ]] || die "detached HEAD; a run needs its own branch"
  [[ $branch != "$base" && $branch != main && $branch != master ]] || die "on the base branch $branch; a run needs its own branch"
  clean || die "changed or untracked files; a run needs a clean work tree"
  remote="$(git ls-remote origin "refs/heads/$base" "refs/heads/$branch" 2>/dev/null)" || die "cannot read origin"
  while IFS=$'\t' read -r value name; do
    [[ $name != "refs/heads/$branch" ]] || die "origin already holds $branch; a run needs a fresh branch"
    [[ $name != "refs/heads/$base" ]] || live="$value"
  done <<<"$remote"
  [[ -n $live ]] || die "origin has no branch $base"
  git cat-file -e "$live^{commit}" 2>/dev/null || die "$base is $live on origin, which is not here yet; fetch it first"
  revision="$(git rev-parse HEAD)"
  git merge-base --is-ancestor "$revision" "$live" || die "$branch holds commits beyond $base on origin; a run needs a fresh branch"

  outside "$runs"
  mkdir -p -- "$runs"
  private "$runs"
  lock
  vacant
  dir="$(mktemp -d "$runs/run-XXXXXXXX")"
  jq -Rs --arg run "${dir##*/}" --arg repository "$repo" --arg worktree "$root" --arg branch "$branch" \
    --arg base "$base" --arg revision "$revision" --arg policy "$content" --argjson allowed "$allowed" \
    --argjson now "$(date +%s)" '
      {$run, $repository, $worktree, $branch, $base, $revision, request: rtrimstr("\n"), $policy,
       grants: $allowed.grants, limits: $allowed.limits, used: {}, started: $now,
       deadline: ($now + $allowed.limits.minutes * 60), state: "running", step: "start"}' \
    <<<"$request" >"$dir/new" && mv -- "$dir/new" "$dir/state.json" ||
    { rm -rf -- "$dir"; die "cannot record the run"; }
  line
}

# plan_problem <slug>: why the grant cannot approve this plan, nothing when it can.
plan_problem() {
  local change="openspec/changes/$1" question
  "$plan/validate-change.sh" "$1" >&2 || { echo "the plan $1 does not pass validation"; return; }
  rg -q '^## Open Questions\s*$' "$change/design.md" || { echo "the plan $1 has no Open Questions section"; return; }
  question="$(awk '/^## / {on = /^## Open Questions/; next}
    on && NF && tolower($0) !~ /^[-* ]*none\.?[[:space:]]*$/ {print; exit}' "$change/design.md")"
  if [[ -n $question ]]; then echo "the plan $1 lists an open question: $question"
  elif rg -q '^## .*\(PR [0-9]' "$change/tasks.md"; then echo "the plan $1 is split into several pull requests"
  elif ! awk '/^## / {user = /\[user\]/} user && /^[[:space:]]*- \[ ?\]/ {found = 1} END {exit !found}' "$change/tasks.md"; then
    echo "the plan $1 has no open task in a [user] group"
  fi
}

# The issue helper owns two headers. Check their values separately from the approved contents.
plan_headers() {
  [[ $(rg '^Status:' "$1") == "Status: $2" && $(rg '^Issue:' "$1") == "Issue: ${3:-none}" ]]
}
plan_digest() (
  [[ ! -L openspec && ! -L openspec/changes && ! -L openspec/changes/$1 ]] || exit 1
  cd "$root/openspec/changes/$1" || exit 1
  [[ -f proposal.md && -f design.md && -f tasks.md ]] || exit 1
  find . ! -type d -print0 | LC_ALL=C sort -z | while IFS= read -r -d '' file; do
    [[ ! -L $file && -f $file ]] || exit 1
    printf '%s\0' "$file"
    case "$file" in
      ./proposal.md)
        sed -E "s/^Status: (draft|approved)$/Status:/; s,^Issue: (none|$ISSUE_RE)$,Issue:," "$file" ;;
      ./tasks.md)
        sed -E '/^## /h
          /^[[:blank:]]*- \[[xX]\]/ {
            x
            /\[user\]/ { x; b; }
            x
            s/\[[xX]\]/[ ]/
          }' "$file" ;;
      *) cat "$file" ;;
    esac | git hash-object --stdin || exit 1
  done | git hash-object --stdin
)

check_plan() {
  local slug scope
  slug="$(get '.slug // empty')"
  [[ -n $slug || $# != 0 ]] || return 0 # Planner dispatches precede approval.
  is '.step != "issue"' || halt "reconcile the issue for $slug before plan approval"
  [[ -n $slug && ${1-$slug} == "$slug" ]] && is '.approval != null' || halt "no matching plan approval"
  if ! scope="$(plan_digest "$slug")" || ! is --arg scope "$scope" '.approval == $scope' ||
     ! plan_headers "openspec/changes/$slug/proposal.md" approved "$(get .issue)"; then
    put 'del(.approval)'
    halt "plan $slug changed; approval required"
  fi
}

check() {
  active "$1"
  shift
  check_plan "$@"
  line
}

allow() {
  local step="$2" slug="${3:-}" why scope prop status issue repo recorded current
  [[ $step =~ ^[a-z]+(-[a-z]+)*$ ]] || usage
  active "$1" "$step"
  is --arg step "$step" 'any(.grants[]; . == $step)' || halt "the policy does not grant the step $step"
  slug_ok "$slug"
  is --arg slug "$slug" '(.slug // $slug) == $slug' || halt "the $step grant belongs to $(get .slug), not to $slug"
  scope="$(plan_digest "$slug")" || halt "cannot read plan $slug"
  prop="openspec/changes/$slug/proposal.md"
  status="$(rg '^Status:' "$prop")" && [[ $status == 'Status: draft' || $status == 'Status: approved' ]] ||
    halt "invalid plan status"
  issue="$(issue_of "$prop")" || halt "invalid plan issue"
  why="$(plan_problem "$slug" 9>&-)" || halt "cannot validate plan $slug"
  [[ -z $why ]] || halt "$why"
  is --arg step "$step" '(.used[$step] // 0) < .limits.attempts' ||
    halt "the step $step reached its limit of $(get .limits.attempts) attempts"
  repo="$(get .repository)"
  [[ -z $issue || ${issue%#*} == "$repo" ]] || halt "plan issue must belong to $repo"
  is --arg issue "$issue" '.slug == null or ($issue != "" and (.issue // $issue) == $issue)' ||
    halt "reconcile the previously requested issue in $prop"
  gate
  current="$(plan_digest "$slug")" && [[ $current == "$scope" ]] &&
    plan_headers "$prop" "${status#Status: }" "$issue" || halt "plan changed during validation"
  # A crash anywhere after this write requires explicit recovery, never a second create.
  put --arg slug "$slug" '.used.plan += 1 | .slug = $slug | .step = "issue" |
    .state = "paused" | .reason = "reconcile the issue in proposal.md before resuming"'
  GH_REPO="github.com/$repo" "$plan/create-issue.sh" "$slug" 9>&- >&2 || halt "issue result unknown; reconcile $prop"
  gate
  current="$(plan_digest "$slug")" && [[ $current == "$scope" ]] || halt "plan changed during issue creation"
  recorded="$(issue_of "$prop")" && [[ ${recorded%#*} == "$repo" && ${issue:-$recorded} == "$recorded" ]] &&
    plan_headers "$prop" approved "$recorded" || halt "reconcile the issue for $repo in $prop"
  put --arg scope "$scope" --arg issue "$recorded" '.approval = $scope | .issue = $issue |
    .step = "plan" | .state = "running" | .reason = null'
  line
}

spend() {
  active "$1"
  check_plan
  is '(.used.dispatch // 0) < .limits.dispatches' || halt "the budget of $(get .limits.dispatches) agent dispatches is spent"
  put '.used.dispatch += 1'
  line
}

pause() {
  [[ $2 == *[![:space:]]* ]] || usage
  load "$1"
  lock
  is '.state != "finished"' || die "$id is finished"
  stop "$2"
}

resume() {
  local data content repo allowed issue
  load "$1"
  lock
  data="$(snapshot)"
  content="$(digest "$data")"
  repo="$(repository 9>&-)"
  allowed="$(entry "$repo" "$data")"
  is --arg repo "$repo" --argjson allowed "$allowed" '.repository == $repo and .base == $allowed.base' ||
    die "$id is bound to $(get .repository) on base $(get .base), and the policy or the repository no longer matches"
  is --argjson now "$(date +%s)" '.state == "paused" or (.state == "running" and $now >= .deadline)' ||
    die "$id is $(get .state); only a paused or expired run resumes"
  check_history
  if is '.step == "issue"'; then
    plan_digest "$(get .slug)" >/dev/null || halt "cannot read plan to reconcile the issue"
    issue="$(issue_of "openspec/changes/$(get .slug)/proposal.md")" && [[ ${issue%#*} == "$repo" ]] ||
      halt "reconcile the issue for $repo in proposal.md before resuming"
  fi
  put --arg content "$content" --argjson allowed "$allowed" --argjson now "$(date +%s)" '
    .state = "running" | .reason = null | .policy = $content | .grants = $allowed.grants
    | .limits = $allowed.limits | .deadline = $now + $allowed.limits.minutes * 60'
  line
}

status() {
  local run="${1:-}"
  [[ -n $run ]] || run="$(own)"
  [[ -n $run ]] || die "no run recorded for this work tree"
  load "$run"
  line
  get --argjson now "$(date +%s)" --arg head "$(git rev-parse HEAD)" '
    def left($n): [$n, 0] | max;
    "repository: \(.repository)", "work tree: \(.worktree)", "branch: \(.branch)",
    "base: \(.base) \(.revision)", "head: \($head)", "plan: \(.slug // "none")",
    "recorded approval: \(if .approval then .slug else "none" end)",
    "outputs: verified local commits",
    "left: \(left(.deadline - $now) / 60 | floor) minutes, \(left(.limits.attempts - (.used.plan // 0))) plan attempts, \(left(.limits.dispatches - (.used.dispatch // 0))) agent dispatches",
    (.reason // empty | "reason: \(.)"),
    "request:", (.request | split("\n")[] | "  \(.)")'
}

finish() {
  local revision
  active "$1"
  check_plan "$(get .slug)"
  revision="$(get .revision)"
  [[ "$(git rev-parse HEAD)" != "$revision" ]] || halt "$branch holds no commit on top of $revision"
  clean || halt "changed or untracked files; finish needs a clean work tree"
  put '.state = "finished"'
  line
}

case "$#:${1:-}" in
  2:start | 2:resume | 2:finish | 1:status | 2:status | 2:check | 3:check | 3:allow | 4:allow | 3:pause) "$@" ;;
  3:spend) [[ $3 == dispatch ]] || usage; spend "$2" ;;
  *) usage ;;
esac
