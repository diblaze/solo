# shellcheck shell=bash
# Sourced by every change script: needs rg and Bash 4.4, works from the git root, validates input.
command -v rg >/dev/null 2>&1 || { echo "${0##*/}: ripgrep (rg) is required" >&2; exit 127; }
( mapfile -d '' -t _p </dev/null && declare -A _a ) 2>/dev/null || { echo "${0##*/}: needs Bash 4.4 or newer (mapfile -d, declare -A), this is ${BASH_VERSION}" >&2; exit 127; }
# An inherited GIT_DIR (git rebase --exec in a worktree) makes --show-toplevel return the cwd.
[ -n "${GIT_WORK_TREE:-}" ] || unset GIT_DIR
root="$(git rev-parse --show-toplevel)"
cd "$root" || exit
ISSUE_RE='[A-Za-z0-9._-]+/[A-Za-z0-9._-]+#[0-9]+'
# issue_of <proposal>: the owner/repo#n it names, nothing for none; refuses unless exactly one valid Issue: line.
issue_of() {
  [ "$(rg -c '^Issue:' "$1" || echo 0)" -eq 1 ] && rg -q "^Issue: ($ISSUE_RE|none)\s*$" "$1" \
    || { echo "${0##*/}: $1 needs exactly one 'Issue: owner/repo#n' or 'Issue: none' line" >&2; exit 1; }
  rg -o -r '$1' "^Issue: ($ISSUE_RE)\s*$" "$1" || true
}
slug_ok() { [[ "$1" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] || { echo "${0##*/}: slug must be kebab-case: $1" >&2; exit 2; }; }
# tracked_clean: no staged or unstaged change to a tracked file; untracked files do not count.
tracked_clean() { git diff --quiet && git diff --cached --quiet; }
# write <cmd…>: run a remote write, or print it instead when $dry is set (--dry-run).
write() { if [ -n "${dry:-}" ]; then printf '%q ' "$@"; echo; else "$@" >/dev/null; fi; }
# ensure_label <feat|bug|chore>: create the type:<kind> label when the repository lacks it.
ensure_label() {
  local label="type:$1" color
  # rg reads all of gh's output (no -q): an early exit could SIGPIPE gh and read as "label missing".
  if gh label list --search "$label" --json name --jq '.[].name' | rg -xF "$label" >/dev/null; then return; fi
  case "$1" in feat) color=0052CC ;; bug) color=0E8A16 ;; chore) color=E99695 ;; esac
  write gh label create "$label" --color "$color" --description "Conventional commit type: $1"
}
# added_lines: reads a `git diff -U0 --no-prefix` on stdin and prints `path:line: text` per added line; r counts
# the hunk's new-side lines left (added and context), so content that starts with +++ is not read as a file
# header. A header path loses git's trailing tab and, when C-quoted, its quotes and escapes.
added_lines() {
  LC_ALL=C awk '
    function unquote(s,   out, c, i) {
      if (s !~ /^".*"$/) return s
      s = substr(s, 2, length(s) - 2); out = ""
      for (i = 1; i <= length(s); i++) {
        c = substr(s, i, 1)
        if (c != "\\") { out = out c; continue }
        c = substr(s, ++i, 1)
        if (c ~ /[0-7]/) { out = out sprintf("%c", (c * 64) + (substr(s, i + 1, 1) * 8) + substr(s, i + 2, 1)); i += 2 }
        else if (c == "t") out = out "\t"
        else if (c == "n") out = out "\n"
        else out = out c
      }
      return out
    }
    r > 0 && /^\+/ { print f ":" n ": " substr($0, 2); n++; r--; next }
    r > 0 && /^ / { n++; r--; next }
    /^\+\+\+ / { f = substr($0, 5); sub(/\t$/, "", f); f = unquote(f); next }
    /^@@ / { match($0, /\+[0-9]+(,[0-9]+)?/); split(substr($0, RSTART + 1, RLENGTH - 1), a, ","); n = a[1]; r = (2 in a) ? a[2] : 1 }'
}
