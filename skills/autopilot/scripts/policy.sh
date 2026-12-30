#!/usr/bin/env bash
# Usage: policy.sh check
# Prints the current repository's entry (base, grants, limits) from the user's autopilot policy,
# ${XDG_CONFIG_HOME:-$HOME/.config}/solo/autopilot.json, and never writes that file. Refuses a policy that
# is missing, malformed, a link, writable by another account, inside a repository, silent on the current
# repository, or that holds an unknown field or grant in any entry, the grant publish without draft_notice,
# the user's own text for a draft no person has reviewed, build without limits.builds and runners, or
# remote-check without remote_check.
# The run script sources this file for the same checks.
set -euo pipefail
die() { echo "${0##*/}: $*" >&2; exit 1; }
command -v jq >/dev/null 2>&1 || die "jq is required"
policy="${XDG_CONFIG_HOME:-$HOME/.config}/solo/autopilot.json"

# outside <path>: refuses a path inside a repository, links resolved. The path need not exist yet.
outside() {
  local d="$1"
  [[ $d == /* ]] || die "$1 is not an absolute path"
  while [[ -n $d && ! -d $d ]]; do d="${d%/*}"; done
  d="$(cd -P -- "${d:-/}" && pwd)" || die "cannot read the folder of $1"
  while :; do
    # The second test is a bare repository, which has no .git of its own.
    [[ ! -e $d/.git && ! (-f $d/HEAD && -d $d/objects) ]] || die "$1 is inside the repository ${d:-/}"
    [[ -n ${d%/} ]] || break
    d="${d%/*}"
  done
}

# private <path>: outside every repository, and only this account can change it.
private() {
  local writable
  outside "$1"
  [[ ! -L $1 ]] || die "$1 is a link"
  [[ -f $1 || -d $1 ]] || die "$1 is missing or not a regular file"
  [[ -O $1 ]] || die "$1 belongs to another account"
  writable="$(find "$1" -prune \( -perm -020 -o -perm -002 \))" || die "cannot inspect permissions on $1"
  [[ -z $writable ]] || die "$1 is writable by group or others"
}

# Keep trailing whitespace in the same snapshot used for parsing and hashing.
snapshot() { private "$policy"; jq -Rsc . "$policy"; }
digest() { jq -j . <<<"$1" | git hash-object --stdin; }

repository() {
  local url name
  [[ ${GH_HOST:-github.com} == github.com ]] || die "GH_HOST conflicts with the supported host github.com"
  url="$(unset GH_HOST GH_REPO; gh repo view --json url --jq .url)" || die "gh cannot name the current repository"
  [[ $url =~ ^https://github\.com/([A-Za-z0-9-]+/[A-Za-z0-9._-]+)$ ]] ||
    die "expected a repository URL on host github.com"
  name="${BASH_REMATCH[1]}"
  [[ -z ${GH_REPO:-} || $GH_REPO == "$name" || $GH_REPO == "github.com/$name" ]] ||
    die "GH_REPO conflicts with the current repository github.com/$name"
  echo "$name"
}

# direct <repository>: origin fetches from and pushes to this repository only, never a fork or a second URL.
direct() {
  local push kind url host name
  for push in "" --push; do
    kind="${push:+push}" kind="${kind:-fetch}"
    url="$(git remote get-url --all ${push:+"$push"} origin)" || die "cannot read origin's $kind URL"
    # Like git: without a colon before the first slash it is a local path. The URL can hold a password, so it is not shown.
    [[ $url != *$'\n'* && ${url%%/*} == *:* &&
      $url =~ ^((https|ssh)://)?([^/]*@)?([A-Za-z0-9][A-Za-z0-9.-]*)(:[0-9]+)?[:/]/?([A-Za-z0-9._-]+/[A-Za-z0-9._-]+)/*$ ]] ||
      die "origin needs exactly one $kind URL, and it must name github.com/$1"
    host="${BASH_REMATCH[4]}" name="${BASH_REMATCH[6]%.git}"
    # An SSH host can be an alias, or GitHub's SSH-over-443 host.
    [[ ${BASH_REMATCH[2]} == https ]] || host="$(ssh -G "$host" | sed -n 's/^hostname //p')"
    [[ ${host,,} != ssh.github.com ]] || host=github.com
    [[ "${host,,}/${name,,}" == "github.com/${1,,}" ]] ||
      die "origin's $kind URL names $host/$name; a draft needs github.com/$1 itself, not a fork"
  done
}

# entry <repository> <snapshot>: validate every entry before printing this repository's.
entry() {
  local out base
  out="$(jq -r --arg repo "$1" '
    def refuse: "\(.)\n" | halt_error(1);
    def name: type == "string" and test("\\S") and (test("[\\x00-\\x1f\\x7f]") | not);
    def problem:
      if type != "object" or keys - ["draft_notice", "runners", "remote_check"] != ["base", "grants", "limits"] then
        "needs base, grants and limits; only draft_notice, runners and remote_check may be added"
      elif (.base | type != "string" or test("[\\s\\x00]") or startswith("-") or . == "HEAD" or . == "") then "base is not a branch name"
      elif (.grants | type != "array" or length == 0 or . - ["plan", "publish", "build", "remote-check"] != []) then
        "grants must list plan, publish, build or remote-check and nothing else"
      elif (has("remote_check") or any(.grants[]; . == "remote-check")) and
        (.remote_check | type != "object" or keys != ["tags", "workflow"] or (.workflow | name | not) or
          (.tags | type != "array" or any(.[]; name | not))) then
        "remote_check needs exactly a workflow name and a list of tags"
      elif (has("draft_notice") or any(.grants[]; . == "publish")) and (.draft_notice | type != "string" or (test("\\S") | not)) then
        "the grant publish needs draft_notice, your text for unreviewed drafts"
      elif (.draft_notice // "" | test("\\b(close[sd]?|fix(e[sd])?|resolve[sd]?):?\\s+\\S*(#|gh-|/issues/)[0-9]"; "i")) then
        "draft_notice must not close an issue"
      elif (.limits | type != "object" or keys - ["builds"] != ["attempts", "dispatches", "minutes"]) then
        "limits needs exactly the fields attempts, dispatches and minutes, and builds for the grant build"
      elif any(.limits[]; type != "number" or . != floor or . < 1) then "limits must be whole numbers above 0"
      elif any(.grants[]; . == "build") and (.limits.builds == null or .runners == null) then
        "the grant build needs limits.builds and runners"
      elif has("runners") and (.runners | type != "object" or any(to_entries[];
        (.key | test("\\A[A-Za-z0-9][A-Za-z0-9._-]*\\z") | not) or (.value | type != "array" or length == 0 or
          any(.[]; type != "string" or test("[\\x00-\\x1f]")) or (.[0] | startswith("/") | not)))) then
        "runners must map each platform to a list of an absolute path and its arguments"
      else empty end;
    fromjson
    | if type != "object" then "not a JSON object" | refuse
      elif any(keys[]; test("\\A[A-Za-z0-9-]+/[A-Za-z0-9._-]+\\z") | not) then "expected owner/name keys" | refuse
      elif has($repo) | not then "does not name \($repo)" | refuse else . end
    | (to_entries[] | .key as $name | .value | problem | "\($name): \(.)" | refuse),
      (.[] | .base), (.[$repo] | .limits |= map_values(floor) | tojson)
  ' <<<"$2" 2>&1)" || die "invalid policy $policy: $out"
  while IFS= read -r base; do
    git check-ref-format "refs/heads/$base" || die "invalid policy base branch: $base"
  done <<<"${out%$'\n'*}"
  printf '%s\n' "${out##*$'\n'}"
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
  [[ $# == 1 && $1 == check ]] || { echo "usage: policy.sh check" >&2; exit 2; }
  repo="$(repository)"
  data="$(snapshot)"
  entry "$repo" "$data" | jq -c '{base, grants, limits}'
fi
