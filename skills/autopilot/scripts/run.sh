#!/usr/bin/env bash
# The record of one unattended run. Every command works only from the run's own work tree and branch.
#   start <base> [--output draft [--output remote-check] [--output build:<platform> --views <a,b>]]
#                            records a run for the request on stdin; needs a fresh branch and a clean tree
#   allow <run> plan <slug>  validates the plan, creates or reuses its issue and records approval
#   allow <run> publish --base-id <id> --head-id <id> --body-file <f> --writes <f>
#                            grants the writes in open-pr.sh's saved dry run once, when they are exactly the push
#                            of the verified head and this run's own draft with the text from body
#   use <run> publish        for open-pr.sh --autopilot, right before each write: checks everything again, spends
#                            that grant on the first of the writes still to come on stdin and prints the granted text
#   check <run> [<slug>]     checks a live run and, for execution, its plan without spending an attempt
#   spend <run> dispatch     counts one agent dispatch, before it starts
#   pause <run> <reason>     stops the run for the user
#   resume <run>             on the user's request: new deadline, current policy, counters kept
#   status [<run>]           prints the state line, then what a new session needs; changes nothing
#   verify <run> -- <check…> runs the check at every commit on origin's base and records the base and head
#   mark <run> review independent
#                            records the settled review of the verified head; any other result pauses
#   mark <run> pr <url>      records the draft, after reading it and its text back from GitHub
#   body <run>               prints the draft's text
#   allow <run> remote-check spends one attempt and prints the published commit, workflow and tags
#   remote <run> <task> <commit> <workflow> <status>
#                            binds one queued task, then records the result for that task only
#   build <run>              runs the policy's runner at the published head and proves what it left (build.sh)
#   finish <run>             ends the run on verified, reviewed commits and, when asked for, their live draft and
#                            passed outputs, and prints where the private package is; on a finished run it only
#                            prints that report again
# Exit 0 is the only yes. 3: refused and paused. 1: refused or failed. 2: bad arguments.
# State lives in ${XDG_STATE_HOME:-$HOME/.local/state}/solo/autopilot/<run>/, for this account only.
set -euo pipefail
unset CDPATH GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_COMMON_DIR GIT_PREFIX
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
plan="$(cd "$here/../../plan/scripts" && pwd)"
. "$plan/common.sh"
root="$PWD" # common.sh moved here
. "$here/policy.sh"
. "$here/build.sh"
command -v flock >/dev/null 2>&1 || die "flock is required"
mask="$(umask)"
umask 077
runs="${XDG_STATE_HOME:-$HOME/.local/state}/solo/autopilot"
branch="$(git symbolic-ref -q HEAD)" || branch=""
branch="${branch#refs/heads/}"
usage() {
  echo "usage: ${0##*/} start <base> [--output draft [--output remote-check] [--output build:<platform> --views <a,b>]] | allow <run> plan <slug> | allow <run> publish --base-id <id> --head-id <id> --body-file <f> --writes <f> | use <run> publish | check <run> [<slug>] | spend <run> dispatch | verify <run> -- <check…> | mark <run> review <result> | mark <run> pr <url> | body <run> | allow <run> remote-check | remote <run> <task> <commit> <workflow> <status> | build <run> | pause <run> <reason> | resume <run> | status [<run>] | finish <run>" >&2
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
# What a recorded output is worth at a given revision.
results='def result($output; $at): if $at and $output.head == $at then $output.result
  elif ($output.result // "not run") == "not run" then "not run" else "stale" end; '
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
  local base="$1" draft="" fleet="" platform="" views="" request data content repo allowed revision remote value name live="" dir
  local word='[A-Za-z0-9][A-Za-z0-9._-]*'
  shift
  while (($#)); do
    case "$1 ${2:-}" in
      "--output draft") draft=draft ;;
      "--output remote-check") fleet="remote-check" ;;
      "--output build:"?*) [[ -z $platform ]] || usage; platform="${2#build:}" ;;
      "--views "?*) [[ -z $views ]] || usage; views="$2" ;;
      *) usage ;;
    esac
    shift 2
  done
  [[ -z $platform$views || ($platform =~ ^$word$ && $views =~ ^$word(,$word)*$) ]] || usage
  [[ -z "$(tr , '\n' <<<"$views" | sort | uniq -d)" ]] || usage
  request="$(cat)"
  [[ $request == *[![:space:]]* ]] || die "no request on stdin"
  vacant
  data="$(snapshot)"
  content="$(digest "$data")"
  repo="$(repository)"
  allowed="$(entry "$repo" "$data")"
  [[ "$(jq -r .base <<<"$allowed")" == "$base" ]] || die "$base is not the policy's base for $repo"
  for name in plan ${draft:+publish} ${fleet:+remote-check}; do
    jq -e --arg step "$name" 'any(.grants[]; . == $step)' <<<"$allowed" >/dev/null ||
      die "the policy does not grant $name, which ${draft:+the output draft of }a run needs"
  done
  if [[ -n $fleet ]]; then
    [[ -n $draft ]] || die "the output remote-check needs the output draft"
    jq -e '.limits.attempts >= 2' <<<"$allowed" >/dev/null ||
      die "remote-check needs at least 2 publish attempts to update the draft after the check"
  fi
  [[ -z $draft ]] || direct "$repo"
  [[ -z $platform ]] || deliverable "$allowed" "$platform" "$draft"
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
    --arg base "$base" --arg revision "$revision" --arg policy "$content" --arg draft "$draft" \
    --arg platform "$platform" --arg views "$views" --arg fleet "$fleet" \
    --argjson allowed "$allowed" --argjson now "$(date +%s)" '
      {$run, $repository, $worktree, $branch, $base, $revision, request: rtrimstr("\n"), $policy,
       outputs: [$draft, $fleet | select(. != "")], notice: $allowed.draft_notice,
       grants: $allowed.grants, limits: $allowed.limits, used: {}, started: $now,
       deadline: ($now + $allowed.limits.minutes * 60), state: "running", step: "start"}
      | if $fleet == "" then . else .remote_check = $allowed.remote_check end
      | if $platform == "" then . else .outputs += ["build:" + $platform] | .platform = $platform
          | .views = ($views / ",") | .runner = $allowed.runners[$platform] end' \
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

# granted <step>: the policy names the step and its attempts, or for a build its builds, are not used up.
granted() {
  local limit=attempts
  if [[ $1 == build ]]; then
    limit=builds
    require_remote
  fi
  is --arg step "$1" 'any(.grants[]; . == $step)' || halt "the policy does not grant the step $1"
  is --arg step "$1" --arg limit "$limit" '(.used[$step] // 0) < .limits[$limit]' ||
    halt "the step $1 reached its limit of $(get --arg limit "$limit" '.limits[$limit]') $limit"
}

allow() {
  local step="$2" slug="${3:-}" why scope prop status issue repo recorded current
  [[ $step =~ ^[a-z]+(-[a-z]+)*$ ]] || usage
  if [[ $step == remote-check && $# == 2 ]]; then remote "$1"; return; fi
  active "$1" "$step"
  granted "$step"
  [[ $step == plan ]] || usage
  slug_ok "$slug"
  is --arg slug "$slug" '(.slug // $slug) == $slug' || halt "the $step grant belongs to $(get .slug), not to $slug"
  scope="$(plan_digest "$slug")" || halt "cannot read plan $slug"
  prop="openspec/changes/$slug/proposal.md"
  status="$(rg '^Status:' "$prop")" && [[ $status == 'Status: draft' || $status == 'Status: approved' ]] ||
    halt "invalid plan status"
  issue="$(issue_of "$prop")" || halt "invalid plan issue"
  why="$(plan_problem "$slug" 9>&-)" || halt "cannot validate plan $slug"
  [[ -z $why ]] || halt "$why"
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

# ready <run>: an active run on the plan it was approved for.
ready() { active "$1"; check_plan "$(get .slug)"; }
live_base() {
  local ref="refs/remotes/origin/$1"
  git fetch -q origin "+refs/heads/$1:$ref" 9>&- 2>/dev/null && git rev-parse "$ref"
}

# Everything known about a revision sits in .verified, so one that moved takes its review, grant and draft along.
verify() {
  local base head passed=""
  ready "$1"
  is '.remote.pending == null' || halt "reconcile the pending remote check before verifying again"
  put 'del(.verified) | .step = "verify"'
  clean || halt "changed or untracked files; verify needs a clean work tree"
  base="$(live_base "$(get .base)")" || halt "cannot read $(get .base) from origin"
  head="$(git rev-parse HEAD)"
  exec 9>&- # a long check must not hold up other runs or the user's pause
  if (umask "$mask" && "$plan/verify-commits.sh" "$base" -- "${@:3}"); then passed=1; fi
  ready "$1"
  [[ -n $passed && "$(git rev-parse HEAD)" == "$head" ]] || halt "the check did not pass at every commit of $base..$head"
  put --arg base "$base" --arg head "$head" '.verified = {$base, $head}'
  line
}

# proven [review]: origin's base and HEAD are still the verified pair, with its independent review when asked.
proven() {
  local base head
  clean || halt "changed or untracked files; a verified revision needs a clean work tree"
  base="$(live_base "$(get .base)")" || halt "cannot read $(get .base) from origin"
  head="$(git rev-parse HEAD)"
  if ! is --arg base "$base" --arg head "$head" '.verified | .base == $base and .head == $head'; then
    put 'del(.verified)'
    halt "head $head on base $base is not verified"
  fi
  [[ -z ${1:-} ]] || is '.verified.review == "independent"' || halt "no independent review is recorded for $head"
}

wants_draft() { is 'any(.outputs[]?; . == "draft")'; }
# .sent is what the last spent grant wrote: base, head, the head or nothing it replaced, text and labels. It
# outlives .verified, because an interrupted write can only be told from someone else's by it.
pr_json() {
  gh pr view "$1" --repo "github.com/$(get .repository)" \
    --json url,state,isDraft,isCrossRepository,headRefName,headRefOid,baseRefName,body 9>&-
}
norm='def text: gsub("\r\n?"; "\n") | sub("\\s+\\z"; "");' # GitHub may change line endings
# live_draft <url>: GitHub shows it as the open draft of this run's own branch at the verified head, text included.
live_draft() {
  local repo data
  repo="$(get .repository)"
  [[ $1 =~ ^https://github\.com/"$repo"/pull/[1-9][0-9]*$ ]] || halt "$1 is not a pull request of $repo, so not this run's draft"
  data="$(pr_json "${1##*/}")" || halt "cannot read the draft $1"
  is --arg url "$1" --argjson pr "$data" "$norm"'
    ($pr | [.url, .state, .isDraft, .isCrossRepository, .headRefName, .headRefOid, .baseRefName, (.body | text)])
    == [$url, "OPEN", true, false, .branch, .verified.head, .base, (.sent.text | text)]' ||
    halt "$1 is not the open draft of $branch at the verified head with the text this run sent"
}
# origin_tip: the commit origin's branch holds, or nothing. ls-remote also lists longer refs that end in its name.
origin_tip() {
  git ls-remote origin "refs/heads/$branch" 2>/dev/null 9>&- | awk -v ref="refs/heads/$branch" '$2 == ref {print $1}'
}
# pulls: every pull request of origin's branch, in any state, as one JSON list; a fork's branch of that name is
# another one. Without the head, which GitHub updates some time after a push: origin_tip reads that.
pulls() {
  local list n
  list="$(gh pr list --repo "github.com/$(get .repository)" --head "$branch" --state all --limit 1000 \
    --json number,isCrossRepository --jq '.[] | select(.isCrossRepository | not) | .number' 9>&-)" || return
  for n in $list; do pr_json "$n" || return; done | jq -cs 'map(del(.headRefOid))'
}
# adopt <pulls>: a create cut off before its mark left a pull request with exactly the text this run sent. Record
# it, in any state, so the next grant can only edit it. Without that text any other one can be it, edited since.
adopt() {
  local url
  is '.pr == null and .sent != null' && [[ $1 != '[]' ]] || return 0
  url="$(get --argjson pulls "$1" "$norm"'(.sent.text | text) as $sent |
    [$pulls[] | select((.body | text) == $sent) | .url] | if length == 1 then .[0] else empty end')"
  [[ -n $url ]] || halt "the history of $branch is ambiguous: no single pull request there holds the text this run sent"
  put --arg url "$url" '.pr = $url'
}
# current: the text this run last sent is the one body prints now, all results included.
current() { is --arg text "$(draft_text)" '.sent.text == $text'; }
# published: origin's branch and the recorded live draft both hold the verified head. A failed build changes the
# text but not the revision, so a retry does not need current.
published() {
  local remote
  is '.verified.draft == true' || halt "no draft with the current text is published for this revision"
  remote="$(origin_tip)" || halt "cannot read $branch from origin"
  [[ $remote == "$(get .verified.head)" ]] || halt "origin does not hold $branch at the verified head"
  live_draft "$(get .pr)"
}

require_remote() {
  if is .remote_check && ! is "$results"'result(.remote; .verified.head) == "passed"'; then
    halt "the remote check is $(get "$results"'result(.remote; .verified.head)') at this revision"
  fi
}

# Helmshift belongs to the session. Recheck the publication at grant, queue and result.
remote() {
  local why
  ready "$1"
  is .remote_check || halt "the request did not ask for a remote check"
  if (($# > 1)); then
    is '.remote.pending == true and .remote.head == .verified.head and .verified.draft == true and
      .verified.review == "independent"' || halt "no live remote-check grant for this head"
    is --arg head "$3" '.remote.head == $head' && [[ $(git rev-parse HEAD) == "$3" ]] || halt "remote check revision mismatch"
    is --arg workflow "$4" '.remote_check.workflow == $workflow' || halt "remote check workflow mismatch"
    [[ $2 == *[![:space:]]* && $2 != *[[:cntrl:]]* ]] || halt "invalid remote task identifier"
    if [[ $5 == queued ]]; then
      is --arg task "$2" '.remote.task == null and all(.tasks[]?; . != $task)' || halt "remote task already queued or reused"
      put --arg task "$2" '.remote.task = $task | .tasks += [$task]'
    else
      is --arg task "$2" '.remote.task == $task' || halt "remote result does not match the queued task"
      # A moved base or unavailable draft blocks progress, not the result for this commit.
      put --arg status "$5" 'del(.remote.pending, .verified.grant) |
        .remote.result = (if $status == "succeeded" then "passed" else "failed" end)'
      [[ $5 == succeeded ]] || halt "remote check returned $5; reconcile the task before retrying"
    fi
  fi
  proven review
  why="$(direct "$(get .repository)" 2>&1)" || halt "$why"
  published
  gate
  clean && [[ $(git rev-parse HEAD) == "$(get .verified.head)" ]] || halt "work tree or head changed during the remote check"
  if (($# == 1)); then
    granted remote-check
    is '.remote.pending == null' || halt "a remote check is already pending; reconcile the task before retrying"
    is "$results"'result(.remote; .verified.head) != "passed"' || halt "the remote check already passed for this head"
    put '.used["remote-check"] += 1 | .step = "remote-check" | del(.verified.grant) |
      .remote = {pending: true, head: .verified.head, result: "not run"}'
    line
    get -c '.remote_check + {commit: .verified.head}'
    return
  fi
  line
}

mark() {
  ready "$1"
  if [[ $2 == review ]]; then
    put 'del(.verified.review, .verified.grant) | .step = "review"'
    [[ $3 == independent ]] || halt "the review is not settled as independent: $3"
    proven
    put '.verified.review = "independent"'
  else
    proven review
    is '.sent != null and .sent.base == .verified.base and .sent.head == .verified.head' ||
      halt "no publish grant was used for a draft of this revision"
    is --arg url "$3" '(.pr // $url) == $url' || halt "this run's draft is $(get .pr), not $3"
    current || halt "the text of the draft is out of date; publish it again"
    live_draft "$3"
    put --arg url "$3" '.pr = $url | .sent.from = .sent.head | .verified.draft = true | .step = "draft"'
  fi
  line
}

draft_text() {
  get "$results"'"This draft comes from an unattended autopilot run. No person has reviewed, tested or approved it.", "", .notice, "",
    "- Change: `openspec/changes/\(.slug)/`",
    "- Verified revision: `\(.verified.head)`, checked at every commit on `\(.verified.base)`",
    "- Review: \(.verified.review), by an agent",
    "- Requested output: this draft pull request, at the verified revision",
    (select(.remote_check) | "- Requested output: remote check: \(result(.remote; .verified.head)) at the verified revision"),
    (select(.platform) | "- Requested output: playable build for `\(.platform)`, views \(.views | map("`\(.)`") | join(", ")): \(result(.build; .verified.head)) at the verified revision"),
    "- Pending for a person: review of this draft, the open `[user]` tasks in `tasks.md` with any appearance approval, completing the change and folding its specs, the ready mark and the merge",
    "", "Refs \(.issue)"'
}
body() { ready "$1"; proven review; draft_text; }

# enclosed <file>: a regular file outside every repository, in a folder only this account can enter.
enclosed() {
  local folder="${1%/*}" open
  private "$folder"
  open="$(find "$folder" -prune \( -perm -010 -o -perm -001 \))" || die "cannot inspect permissions on $folder"
  [[ -z $open ]] || die "other accounts can enter $folder"
  [[ -f $1 && ! -L $1 ]] || die "$1 is missing or not a regular file"
}

# same <expected> <found>: both lists of writes are equal, else pause naming the first write that differs.
same() {
  [[ $2 == "$1" ]] ||
    halt "a pending write is not the push of this head or its own draft: $(rg -avxFm1 -f <(printf '%s\n' "$1") - <<<"$2" || echo "one is missing or repeated")"
}

# publish <run> <base-id> <head-id> <body-file> <writes>: the title, label and commands are worked out here, so
# the saved dry run is compared with them and never parsed.
publish() {
  local file why from data old stale subjects kind label title pr target draft pending
  ready "$1"
  put 'del(.verified.grant)'
  granted publish
  wants_draft || halt "the request did not ask for a draft"
  is '.remote.pending == null' || halt "reconcile the pending remote check before publishing again"
  proven review
  is --arg base "$2" --arg head "$3" '.verified | .base == $base and .head == $head' ||
    halt "base $2 and head $3 are not the verified pair"
  for file in "$4" "$5"; do why="$(enclosed "$file" 2>&1)" || halt "$why"; done
  draft_text | cmp -s -- "$4" - || halt "the body in $4 is not the text this run prints for its draft"
  why="$(direct "$(get .repository)" 2>&1)" || halt "$why"
  from="$(origin_tip)" || halt "cannot read $branch from origin"
  # An interrupted push leaves either head there. Any other commit, or none after the first push, is not this run's.
  is --arg from "$from" 'any(if .sent then .sent.from, .sent.head else "" end; . == $from)' ||
    halt "$branch on origin is at ${from:-no commit}, which this run did not leave there"
  data="$(pulls)" || halt "cannot read the pull requests of $branch"
  adopt "$data"
  is --argjson pulls "$data" '.base as $base | [.pr // empty | [., true, $base]] ==
    [$pulls[] | select(.state == "OPEN") | [.url, .isDraft, .baseRefName]]' ||
    halt "the open pull requests of $branch are not exactly this run's own draft"
  subjects="$(git log --format=%s "$2..$3")"
  if rg -q '^feat(\([^)]*\))?!?:' <<<"$subjects"; then kind=feat label=type:feat
  elif rg -q '^fix(\([^)]*\))?!?:' <<<"$subjects"; then kind=fix label=type:bug
  else kind=chore label=type:chore; fi
  title="$kind: $(get .slug)" pr="$(get '.pr // empty')" target="$(get .base)"
  if [[ -n $pr ]]; then
    draft=(edit "${pr##*/}" --base "$target" --title "$title" --body-file - --add-label "$label")
    stale="$(gh pr view "${pr##*/}" --repo "github.com/$(get .repository)" --json labels --jq '.labels[].name' 9>&-)" ||
      halt "cannot read the labels of $pr"
    # A type label this run did not set stays out, so its removal in the dry run is refused below.
    while IFS= read -r old; do
      [[ $old == "$label" ]] || ! is --arg old "$old" 'any(.sent.labels[]?; . == $old)' || draft+=(--remove-label "$old")
    done <<<"$stale"
    draft+=(--add-assignee @me)
  else
    draft=(create --base "$target" --head "$branch" --title "$title" --body-file - --label "$label" --assignee @me --draft)
  fi
  pending="$(dry=1 write git push -q --no-follow-tags --recurse-submodules=no "--force-with-lease=refs/heads/$branch:$from" \
    origin "$3:refs/heads/$branch"; dry=1 write gh pr "${draft[@]}")"
  same "$pending" "$(<"$5")"
  put --arg writes "$pending" --argjson pulls "$data" --arg text "$(draft_text)" --arg from "$from" --arg label "$label" '
    .used.publish += 1 | .verified.grant = {writes: ($writes / "\n"), $pulls, $text, $from, $label} | .step = "publish"'
  line
}

# use <run> publish: the last yes right before each write, the push and then the draft, once per grant. The record
# is written first, so an interrupted write is always recoverable and never repeated on the old grant.
use() {
  local pending why from data
  pending="$(cat)"
  ready "$1"
  proven review
  is '.verified.grant != null' || halt "no unused publish grant covers this revision"
  why="$(direct "$(get .repository)" 2>&1)" || halt "$why"
  same "$(get '.verified.grant.writes[]')" "$pending"
  from="$(origin_tip)" || halt "cannot read $branch from origin"
  data="$(pulls)" || halt "cannot read the pull requests of $branch"
  is --arg from "$from" --argjson pulls "$data" '.verified.grant | .from == $from and .pulls == $pulls' ||
    halt "$branch on origin or its draft pull request changed after the grant"
  gate
  put '.sent = (.verified | {base, head} + (.grant | {from, text})) + {labels: ((.sent.labels // []) + [.verified.grant.label] | unique)}
    | .verified.grant.from = .verified.head | del(.verified.grant.writes[0], .verified.draft)
    | if .verified.grant.writes == [] then del(.verified.grant) else . end'
  line >&2
  get .sent.text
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
  is --argjson allowed "$allowed" '.remote_check == null or
    (.remote_check == $allowed.remote_check and any($allowed.grants[]; . == "remote-check"))' ||
    die "the remote-check grant, workflow or tags no longer match this run"
  check_history
  if is '.step == "issue"'; then
    plan_digest "$(get .slug)" >/dev/null || halt "cannot read plan to reconcile the issue"
    issue="$(issue_of "openspec/changes/$(get .slug)/proposal.md")" && [[ ${issue%#*} == "$repo" ]] ||
      halt "reconcile the issue for $repo in proposal.md before resuming"
  fi
  put --arg content "$content" --argjson allowed "$allowed" --argjson now "$(date +%s)" '
    .state = "running" | .reason = null | .policy = $content | .grants = $allowed.grants | .notice = $allowed.draft_notice
    | .limits = $allowed.limits | .deadline = $now + $allowed.limits.minutes * 60 | del(.verified.grant, .remote.pending)
    | if .platform then .runner = $allowed.runners[.platform] else . end'
  line
}

status() {
  local run="${1:-}"
  [[ -n $run ]] || run="$(own)"
  [[ -n $run ]] || die "no run recorded for this work tree"
  load "$run"
  line
  get --argjson now "$(date +%s)" --arg head "$(git rev-parse HEAD)" --arg text "$(draft_text)" "$results"'
    def left($n): [$n, 0] | max;
    "repository: \(.repository)", "work tree: \(.worktree)", "branch: \(.branch)",
    "base: \(.base) \(.revision)", "head: \($head)", "plan: \(.slug // "none")",
    "recorded approval: \(if .approval then .slug else "none" end)",
    "outputs: \(["verified local commits"] + .outputs | join(", "))",
    "verified: \(if .verified.head == $head then "\(.verified.base)..\($head)" else "none" end)",
    "review: \(if .verified.head == $head then .verified.review else null end // "none")",
    "draft: \(.pr // "none")\(if .pr and (.verified.head != $head or .verified.draft != true) then ", to be published again" elif .pr and .sent.text != $text then ", text out of date" else "" end)",
    (select(.remote_check) | "remote-check: \(result(.remote; $head)), workflow \(.remote_check.workflow)\(if .remote.pending then (if .remote.task then ", queued" else ", submission unconfirmed" end) else "" end)\(if .remote.task then ", task \(.remote.task)" else "" end)"),
    (select(.platform) | "build: \(.platform) with views \(.views | join(", ")): \(result(.build; $head))\(if .build.head == $head and .build.reason then ", \(.build.reason)" else "" end)"),
    "left: \(left(.deadline - $now) / 60 | floor) minutes, \(left(.limits.attempts - (.used.plan // 0))) plan attempts, \(left(.limits.attempts - (.used.publish // 0))) publish attempts, \(left(.limits.dispatches - (.used.dispatch // 0))) agent dispatches\(if .platform then ", \(left((.limits.builds // 0) - (.used.build // 0))) builds" else "" end)",
    (select(.remote_check) | "remote-check attempts left: \(left(.limits.attempts - (.used["remote-check"] // 0)))"),
    (.reason // empty | "reason: \(.)"),
    "request:", (.request | split("\n")[] | "  \(.)")'
}

report() {
  line
  get '(.pr // empty | "draft: \(.)"),
    (.build.package // empty | "package: \(.locator)", "sha256: \(.sha256)", "launch: \(.launch)")'
}

finish() {
  local revision
  load "$1"
  if is '.state == "finished"'; then report; return; fi # for a session that lost it; reads the record only
  ready "$1"
  revision="$(get .revision)"
  [[ "$(git rev-parse HEAD)" != "$revision" ]] || halt "$branch holds no commit on top of $revision"
  proven review
  if wants_draft; then published; fi
  require_remote
  if is .platform && ! is "$results"'result(.build; .verified.head) == "passed"'; then
    halt "the build for $(get .platform) is $(get "$results"'result(.build; .verified.head)') at this revision"
  fi
  if wants_draft && ! current; then
    put 'del(.verified.draft)' # status then asks for it to be published again
    halt "the text of the draft is out of date; publish it again"
  fi
  put '.state = "finished"'
  report
}

case "$#:${1:-}" in
  6:remote) "$@" ;;
  2:resume | 2:body | 2:build | 2:finish | 1:status | 2:status | 2:check | 3:check | 3:allow | 4:allow | 3:pause) "$@" ;;
  *:start) [[ $# -ge 2 ]] || usage; "$@" ;;
  11:allow)
    [[ $3 == publish && $4 == --base-id && $6 == --head-id && $8 == --body-file && ${10} == --writes ]] || usage
    publish "$2" "$5" "$7" "$9" "${11}" ;;
  4:mark) [[ $3 == review || $3 == pr ]] || usage; "$@" ;;
  *:verify) [[ $# -gt 3 && $3 == -- ]] || usage; "$@" ;;
  3:spend) [[ $3 == dispatch ]] || usage; spend "$2" ;;
  3:use) [[ $3 == publish ]] || usage; use "$2" ;;
  *) usage ;;
esac
