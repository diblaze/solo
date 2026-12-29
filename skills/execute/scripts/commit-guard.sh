#!/usr/bin/env bash
# PreToolUse hook that /solo:execute registers; it stays on for the rest of the session, in every repo.
# Reads the hook event JSON on stdin. Exits 2 (blocks the Bash call, stderr goes to Claude) only for a
# `git commit` on main or master that carries an approved OpenSpec change folder together with files
# outside openspec/ — an execute slice. The folder counts when it is staged, added in the same command
# (by name, by `git add -A|--all|.` while it has changes, or by `commit -a` while it has tracked edits). A commit of only openspec/
# files (planning) passes, and so does any repo with `git config solo.allowMainCommits true`. Every other case, including any fault, exits 0 or with a non-blocking error.
# The command is read with shell quoting: quoted text, comments and heredoc bodies are not commands, and a
# quoted `cd` or `-C` path may hold spaces. Command substitutions, quoted or not, are read as commands; a
# `cd` inside `( … )` or `$( … )` ends at its `)`, while `{ … }`, `pushd` and `popd` move the directory on.
set -euo pipefail
[ -n "${GIT_WORK_TREE:-}" ] || unset GIT_DIR
( mapfile -d '' -t _p </dev/null && declare -A _a ) 2>/dev/null || { echo "commit-guard.sh: needs Bash 4.4 or newer (mapfile -d, declare -A), this is ${BASH_VERSION}" >&2; exit 127; }

in="$(cat)"
cmd="$(jq -r '.tool_input.command // empty' <<<"$in" 2>/dev/null)" || exit 0
cwd="$(jq -r '.cwd // empty' <<<"$in" 2>/dev/null)" || exit 0
[ -n "$cwd" ] || exit 0

# path <word> <base>: a word as a directory: ~ and $HOME expanded, relative to <base>.
path() {
  local p="$1"
  [[ "$p" == "~"* ]] && p="$HOME${p#\~}"
  [[ "$p" == '$HOME'* ]] && p="$HOME${p#\$HOME}"
  # C:/… and C:\… are absolute too (Git Bash).
  [[ "$p" == /* || "$p" == [A-Za-z]:[/\\]* ]] || p="$2/$p"
  printf '%s' "$p"
}

# split <command>: fills toks with its words, quotes and backslashes removed, and $SEP between simple
# commands (split on ; & | and newlines); a subshell `( … )` is wrapped in $OPEN … $CLOSE. A command
# substitution `$( … )`, quoted or not, is its own $OPEN … $CLOSE group after the command holding it.
# Heredoc bodies and comments are dropped. Returns 1 on an unterminated quote or substitution.
SEP=$'\x1e' OPEN=$'\x1e(' CLOSE=$'\x1e)'
split() {
  local LC_ALL=C line n i c w="" inw="" q="" cont="" d dq hd=() pend=() pd=0 pending=() sq=() sw=() sp=()
  toks=()
  tok() { if [ ${#sq[@]} -gt 0 ]; then pending+=("$1"); else toks+=("$1"); fi; }
  word() { [ -z "$inw" ] || tok "$w"; w="" inw=""; }
  # end <token>: ends the current simple command; at the top level the substitutions it held follow it.
  end() {
    word; tok "$1"
    [ ${#sq[@]} -gt 0 ] || { toks+=(${pending[@]+"${pending[@]}"}); pending=(); }
  }
  # A substitution saves the word and quote around it and returns to them at its matching `)`.
  subst() { sq+=("$q") sw+=("$w") sp+=("$pd"); pd=$((pd + 1)) q="" w="" inw=""; tok "$OPEN"; }
  while IFS= read -r line; do
    # Inside a heredoc body: skip to the line equal to its delimiter (leading tabs cut for <<-).
    if [ ${#hd[@]} -gt 0 ]; then
      d="${hd[0]}"
      [ "${d:0:1}" = - ] && line="${line#"${line%%[!$'\t']*}"}"
      [ "$line" != "${d:1}" ] || hd=("${hd[@]:1}")
      continue
    fi
    n=${#line} i=0
    while [ "$i" -lt "$n" ]; do
      # Quoted text is taken a run at a time: a long string costs no per-character loop.
      if [ "$q" = "'" ]; then c="${line:i}" c="${c%%\'*}"
      elif [ "$q" = '"' ]; then c="${line:i}" c="${c%%[\"\\\$]*}"
      else c=""; fi
      w+="$c" i=$((i + ${#c}))
      [ "$i" -lt "$n" ] || break
      c="${line:i:1}"
      if [ "$q" = "'" ]; then q=""
      elif [ "$q" = '"' ]; then
        if [ "$c" = '"' ]; then q=""
        elif [ "$c" = '\' ] && [[ "${line:i+1:1}" == [\"\\\$\`] ]]; then i=$((i + 1)); w+="${line:i:1}"
        elif [ "$c" = '$' ] && [ "${line:i+1:1}" = '(' ]; then i=$((i + 1)); subst
        else w+="$c"; fi
      else
        case "$c" in
          \\) i=$((i + 1)); if [ "$i" -ge "$n" ]; then cont=1; else w+="${line:i:1}" inw=1; fi ;;
          \' | \") q="$c" inw=1 ;;
          ' ' | $'\t') word ;;
          ';' | '&' | '|') end "$SEP" ;;
          '(') pd=$((pd + 1)); end "$OPEN" ;;
          ')')
            pd=$((pd - 1)); end "$CLOSE"
            if [ ${#sq[@]} -gt 0 ] && [ "$pd" -eq "${sp[-1]}" ]; then
              q="${sq[-1]}" w="${sw[-1]}" inw=1
              unset 'sq[-1]' 'sw[-1]' 'sp[-1]'
            fi ;;
          '$') if [ "${line:i+1:1}" = '(' ]; then i=$((i + 1)); inw=1; subst; else w+="$c"; inw=1; fi ;;
          '#') if [ -z "$inw" ]; then i="$n"; else w+="$c"; fi ;;
          '<')
            if [ "${line:i:3}" = '<<<' ]; then word; i=$((i + 2))
            elif [ "${line:i:2}" = '<<' ]; then
              # The delimiter is one shell word: quotes removed, a quoted space kept.
              word; i=$((i + 2)) d="<" dq=""
              [ "${line:i:1}" = - ] && { d="-"; i=$((i + 1)); }
              while [[ "${line:i:1}" == [\ $'\t'] ]]; do i=$((i + 1)); done
              while [ "$i" -lt "$n" ]; do
                c="${line:i:1}"
                if [ -n "$dq" ]; then if [ "$c" = "$dq" ]; then dq=""; else d+="$c"; fi
                elif [[ "$c" == [\ $'\t'\;\&\|\(\)\<\>] ]]; then break
                elif [[ "$c" == [\'\"] ]]; then dq="$c"
                elif [ "$c" = '\' ]; then i=$((i + 1)); d+="${line:i:1}"
                else d+="$c"; fi
                i=$((i + 1))
              done
              pend+=("$d"); i=$((i - 1))
            else w+="$c"; inw=1; fi ;;
          *) w+="$c"; inw=1 ;;
        esac
      fi
      i=$((i + 1))
    done
    # End of line: a newline inside quotes is text, a trailing backslash joins the next line, else it ends a command.
    if [ -n "$q" ]; then w+=$'\n'
    elif [ -n "$cont" ]; then cont=""
    else end "$SEP"; hd=(${pend[@]+"${pend[@]}"}) pend=(); fi
  done <<<"$1"
  [ -z "$q" ] && [ ${#sq[@]} -eq 0 ] || return 1
  end "$SEP"
}

[[ "$cmd" == *git* ]] || exit 0
split "$cmd" || exit 0
# run_seg: reads one simple command in seg: cd, pushd and popd move dir; git add and git commit are noted.
redir='^([0-9]*|&)(>|>>|<|>&|&>>?)$' redir_word='^([0-9]*|&)[<>]'
run_seg() {
  local a j to="~" opts=1
  while [ ${#seg[@]} -gt 0 ] && [[ "${seg[0]}" =~ ^(env|command|time|\{|!|[A-Za-z_][A-Za-z0-9_]*=.*)$ ]]; do seg=("${seg[@]:1}"); done
  [ ${#seg[@]} -gt 0 ] || return 0
  case "${seg[0]}" in
    cd | pushd)
      # cd [-L|-P|-e|-@]… [--] [dir]; a redirection is not the directory.
      for ((j = 1; j < ${#seg[@]}; j++)); do
        a="${seg[j]}"
        if [ -n "$opts" ] && [ "$a" = -- ]; then opts=""
        elif [ -n "$opts" ] && [[ "$a" =~ ^-[LPe@]+$ ]]; then :
        elif [[ "$a" =~ $redir ]]; then j=$((j + 1))
        elif [[ "$a" =~ $redir_word ]]; then :
        else to="$a"; break; fi
      done
      if [ "${seg[0]}" = pushd ]; then [ "$j" -lt ${#seg[@]} ] || return 0; pushed+=("$dir"); fi
      a="$dir"
      if [ "$to" = - ]; then dir="$old"; else dir="$(path "$to" "$dir")"; fi
      old="$a"
      return 0 ;;
    popd) [ ${#pushed[@]} -eq 0 ] || { old="$dir" dir="${pushed[-1]}"; unset 'pushed[-1]'; }; return 0 ;;
    git) ;;
    *) return 0 ;;
  esac
  # git's own options before the subcommand; -C <dir> moves the repo for this command.
  at="$dir" i=1
  while [ "$i" -lt "${#seg[@]}" ] && [[ "${seg[$i]}" == -* ]]; do
    case "${seg[$i]}" in
      -C) at="$(path "${seg[$((i + 1))]:-.}" "$dir")"; i=$((i + 2)) ;;
      -c | --git-dir | --work-tree | --namespace) i=$((i + 2)) ;;
      *) i=$((i + 1)) ;;
    esac
  done
  sub="${seg[$i]:-}" args=("${seg[@]:$((i + 1))}")
  case "$sub" in
    add)
      for a in "${args[@]}"; do
        case "$a" in -A | --all | . | :/) broad=1 ;; -*) ;; *) names+=("$a") ;; esac
      done ;;
    commit)
      target="$at"
      # -a, --all, or a short-option cluster holding a (-am).
      for a in "${args[@]}"; do case "$a" in --all) tracked=1 ;; --*) ;; -*a*) tracked=1 ;; esac; done ;;
  esac
}

dir="$cwd" old="$cwd" target="" names=() broad="" tracked="" w=() saved=() pushed=()
toks+=("$SEP")
for t in "${toks[@]}"; do
  [[ "$t" == "$SEP"* ]] || { w+=("$t"); continue; }
  seg=(${w[@]+"${w[@]}"}) w=()
  run_seg
  # A subshell or substitution starts in the directory around it and leaves that directory as it was.
  case "$t" in
    "$OPEN") saved+=("$dir") ;;
    "$CLOSE") [ ${#saved[@]} -eq 0 ] || { dir="${saved[-1]}"; unset 'saved[-1]'; } ;;
  esac
done
[ -n "$target" ] || exit 0

branch="$(git -C "$target" symbolic-ref --short -q HEAD 2>/dev/null)" || exit 0
[ "$branch" = main ] || [ "$branch" = master ] || exit 0
root="$(git -C "$target" rev-parse --show-toplevel 2>/dev/null)" || exit 0
# A repository that commits approved changes straight to main opts out: git config solo.allowMainCommits true.
[ "$(git -C "$root" config --type=bool --get solo.allowMainCommits 2>/dev/null)" != true ] || exit 0
staged="$(git -C "$root" diff --cached --name-only 2>/dev/null)" || exit 0
# Code in the commit: staged outside openspec/, or added by this command (named or broad).
code=""
while IFS= read -r f; do [ -n "$f" ] && [[ "$f" != openspec/* ]] && code=1; done <<<"$staged"
for n in "${names[@]}"; do [[ "${n#./}" != openspec* ]] && code=1; done
# changed <pathspec…>: files `git add -A` (untracked too) or `commit -a` (tracked edits only) would take in.
changed() {
  if [ -n "$broad" ]; then git -C "$root" status --porcelain -- "$@" 2>/dev/null
  elif [ -n "$tracked" ]; then git -C "$root" diff --name-only -- "$@" 2>/dev/null
  fi
}
[ -z "$(changed . ':!openspec')" ] || code=1
[ -n "$code" ] || exit 0

for p in "$root"/openspec/changes/*/proposal.md; do
  [ -f "$p" ] || continue
  rg -q '^Status: approved\s*$' "$p" 2>/dev/null || continue
  d="${p#"$root"/}" d="${d%/proposal.md}" slug="${d##*/}" hit=""
  while IFS= read -r f; do [[ "$f" == "$d/"* ]] && hit=1; done <<<"$staged"
  for n in "${names[@]}"; do n="${n#./}" n="${n%/}"; [[ "$n" == "$d" || "$n" == "$d/"* || "$d" == "$n/"* ]] && hit=1; done
  [ -z "$(changed "$d")" ] || hit=1
  [ -z "$hit" ] && continue
  echo "commit-guard: this commit puts approved change $slug and its code on $branch. Branch first in its own call: git switch -c <type>/$slug, then commit." >&2
  exit 2
done
exit 0
