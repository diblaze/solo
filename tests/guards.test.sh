#!/usr/bin/env bash
# Static checks that the skill and agent text keeps solo's guards.
# Usage: bash plugins/solo/tests/guards.test.sh
set -euo pipefail
P="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fail() { echo "FAIL: $case: $*" >&2; exit 1; }
# section <file> <from> [to]: the lines from heading "## <from>" up to "## <to>" (or the end).
section() {
  if [ -n "${3:-}" ]; then sed -n "/^## $2/,/^## $3/p" "$1"; else sed -n "/^## $2/,\$p" "$1"; fi
}
has() { rg -q -- "$2" <<<"$1" || fail "missing /$2/"; }
vt="$(mktemp -d)"; trap 'rm -rf "$vt"' EXIT

case="Broken skill or agent header refused"
header() {
  local name="${1%/SKILL.md}"
  name="${name##*/}"
  awk -v name="${name%.md}" '
    NR == 1 { if ($0 != "---") exit; next }
    /^---$/ { closed = 1; exit }
    /^[^ ]/ { scalar = /^(name|description|argument-hint|tools):/; if (!/^[a-zA-Z0-9_-]+:/) exit }
    /^ / && scalar { exit }
    /^name:/ {
      names++
      if ($0 != "name: " name || name !~ /^[a-z0-9]+(-[a-z0-9]+)*$/) exit
    }
    /^description:/ {
      descriptions++
      if (!sub(/^description: /, "") || !/^[[:alpha:]]/ || /:([[:space:]]|$)|[[:space:]]#/) exit
    }
    /^argument-hint:/ {
      if (!sub(/^argument-hint: /, "") || !/^(<|\[)/ || /:([[:space:]]|$)/ || !/^[^][]*(\[[^][]+\])?$/) exit
    }
    /^tools:/ && !/^tools: [[:alpha:]]+(, [[:alpha:]]+)*$/ { exit }
    /^ +(- )?(matcher|command):/ && !/: ("[^"]+"|\047[^\047]+\047)$/ { exit }
    END { exit !(closed && names == 1 && descriptions == 1) }
  ' "$1" || { echo "$1: invalid header" >&2; return 1; }
}
mkdir "$vt/sample"
printf '%s\n' --- 'name: sample' 'description: Checks solo:plan.' --- >"$vt/good"
for f in "$vt/sample/SKILL.md" "$vt/sample.md"; do
  cp "$vt/good" "$f"
  header "$f" || fail "valid header rejected"
  for edit in '1d' '4d' '2d' '2s/sample/other/' '3d' '3s/Checks/Checks:/' \
    '3s/Checks/Checks #/' '3s/Checks.*/|/' '3a\  more text' \
    '3a\argument-hint: <a>: <b>' '3a\argument-hint: [base branch' \
    '3a\argument-hint: "<decision>' \
    '3a\tools: [Read, Bash' '3a\tools: Read,, Bash' \
    '3a\hooks:\n  PreToolUse:\n    - matcher: "Bash' \
    "3a\\hooks:\\n  PreToolUse:\\n    - hooks:\\n        - type: command\\n          command: 'bash check.sh"; do
    sed "$edit" "$vt/good" >"$f"
    out="$(header "$f" 2>&1)" && fail "accepted header edit $edit"
    [[ $out == *"$f"* ]] || fail "missing file in $out"
  done
done
for f in "$P"/skills/*/SKILL.md "$P"/agents/*.md; do
  header "$f" || fail "invalid skill or agent header"
done

case="Standing rule without an autopilot exception refuses the start"
auto="$(cat "$P/skills/autopilot/SKILL.md")" || fail "missing autopilot skill"
has "$auto" 'standing.*(refuse|stop|no start)'
case="Exception written by the user is honoured"
has "$auto" 'exception.*(owner|user)'
case="Repository rule forbids a granted step"
has "$auto" 'repository instruction.*pause.*do not take'
case="Instructions and host permissions left alone"
has "$auto" '[Nn]ever.*instruction.*permission'
case="Review not independent pauses the run"
has "$auto" '(independent.*pause|[Pp]ause.*independent)'
case="Guarded model declined without asking"
has "$auto" 'ask: true.*declin'
case="Keep-working command grants nothing"
has "$auto" '/goal.*(grants nothing|no permission)'
case="Work for another machine pauses autopilot"
has "$auto" '(another machine.*pause|[Pp]ause.*another machine)'
case="Autopilot checks rules before start and plan before issue"
has "${auto//$'\n'/ }" 'standing.*run\.sh start .*run\.sh allow <run> plan '
has "$auto" 'Plan approval.*run\.sh allow <run> plan .*create-issue\.sh.*(exit 0|success)'
has "$auto" 'outsider.*pause|[Pp]ause.*outsider'
has "$auto" 'recheck.*standing|[Rr]epeat.*standing'
has "$auto" 'step=start.*Issue intake'
has "$auto" 'before.*partial.*stop|before.*stop.*partial'
has "$auto" 'unrestricted|without (a )?group restriction'
has "$auto" '[Nn]ever (create|write).*policy'
case="Run grant stands in for the push question"
has "${auto//$'\n'/ }" 'open-pr\.sh.*--draft.*--dry-run.*allow <run> publish.*--writes.*mark <run> pr'
case="Run grant never covers a merge"
has "$auto" '[Nn]ever.*merge.*(ready|setting)'
case="Run never merges or completes"
has "$auto" 'no `done`.*no fold|[Nn]ever.*done.*fold'
case="Appearance stays unapproved"
has "$auto" 'appearance.*(pending|unapproved|open)'
case="Acceptance needs the user present"
acceptance="$(section "$P/skills/autopilot/SKILL.md" Acceptance)"
has "$acceptance" 'user present'
has "$acceptance" 'every gate asks its usual'
has "$acceptance" 'user marks the pull request ready.*Solo never does'
case="Playable build accepted for the published revision"
has "$auto" 'run\.sh build <run>'
has "$auto" 'private.*(package|location).*(draft|pull request)'
case="Fleet tool unavailable"
fleet="$(section "$P/skills/autopilot/SKILL.md" 'Remote check')"
has "$fleet" 'Helmshift'
has "$fleet" 'not run'
has "$fleet" 'no other channel'
has "$fleet" 'no handoff prompt'
has "$fleet" 'remote <run> .*queued'
has "$fleet" 'no agent session'
has "$fleet" 'no package'
for skill in plan execute standard brainstorm docs investigate gap-analysis map; do
  case="Dispatching skills route"
  picks="$(rg 'routes\.sh pick' "$P/skills/$skill/SKILL.md" || true)"
  has "$picks" 'routes\.sh pick explorer '
  case="Claude Code does not route"
  if rg -qv 'OpenCode only' <<<"$picks"; then fail "$skill: unguarded pick"; fi
done
case="Dispatching skills route"
for skill in tdd refactor; do
  has "$(cat "$P/skills/$skill/SKILL.md")" '/solo:execute` step 4.*solo:implementer.*that recipe'
done
has "$(cat "$P/skills/map/SKILL.md")" 'routing.*`/solo:execute` step 4.*each batch'
for skill in execute slop review pr-ready comments tdd refactor map; do
  case="Editing skills record their edits: $skill"
  records="$(rg 'editors\.sh.*record ' "$P/skills/$skill/SKILL.md" || true)"
  has "$records" 'record .*unknown'
  has "$records" 'record .*OPENCODE_SESSION_ID'
  has "$records" 'record .*<child-sessionID>'
  has "$records" 'No parent edits from dispatch.*every child.*read-only.*completion.*background.*<child-sessionID>'
  if [[ $skill == execute ]]; then
    has "${records//$'\n'/ }" 'record .*unknown.*OPENCODE_SESSION_ID.*<child-sessionID>.*OPENCODE_SESSION_ID'
  fi
  case="Claude Code records nothing: $skill"
  if rg -qv 'OpenCode only' <<<"$records"; then fail "unguarded record"; fi
done
# fm <file>: the frontmatter lines; body <file>: the lines after it; allowed <file>: its allowed-tools entries.
fm() { awk 'NR == 1 && /^---$/ {f = 1; next} f && /^---$/ {exit} f' "$1"; }
body() { awk 'c >= 2 {print} /^---$/ && c < 2 {c++}' "$1"; }
allowed() { fm "$1" | awk '/^allowed-tools:/ {f = 1; next} f && /^[^ ]/ {exit} f' | sed -E 's/^[[:space:]]*-[[:space:]]*//'; }
# injected <file>: each load-time command, with the `|| true` that keeps a failure from aborting the load cut off.
injected() { { rg -o -r '$1' '^!`([^`]+)`$' "$1" || true; } | sed 's/ || true$//'; }

pr="$P/skills/pr-ready/SKILL.md"

case="Push and PR open ask first"
[ "$(allowed "$pr")" = "$(injected "$pr" | sed 's/.*/Bash(&)/')" ] || fail "pr-ready pre-approves more than its load-time read"
s5="$(section "$pr" 5 6)"
has "$s5" 'open-pr\.sh.*--dry-run'
has "$s5" 'AskUserQuestion'
has "$s5" 'only on yes'

case="Approved revision carried to the write"
for c in 'open-pr\.sh <base> ' 'merge-pr\.sh <n> '; do
  has "$(cat "$pr")" "$c.*--base-id <base-id> --head-id <head-id> --dry-run\`"
done
has "$s5" 'verify-commits\.sh <base-id> -- '
for f in "$pr" "$P/skills/pr-ready/scripts/merge-pr.sh"; do
  pushes="$(rg -o 'git push --force-with-lease[^`"]*' "$f")" || fail "$f: no child lease push"
  ! rg -vF '<child-head-id>:refs/heads/' <<<"$pushes" || fail "$f: lease push without the approved child ID"
done

case="PR body passes the writer"
has "$s5" '/solo:writer.*embedded mode'

case="Merge asks first"
s6="$(section "$pr" 6)"
has "$s6" 'merge-pr\.sh.*--dry-run'
has "$s6" 'AskUserQuestion'
has "$s6" 'only on yes'
! rg -qF 'gh pr merge' <<<"$s6" || fail "pr-ready types gh pr merge instead of running merge-pr.sh"

case="Outsider instruction ignored"
plan0="$(rg '^0\. ' "$P/skills/plan/SKILL.md")"
has "$plan0" 'read-issue\.sh'
has "$plan0" 'outsider'
has "$plan0" 'claim'
inv="$(cat "$P/skills/investigate/SKILL.md")"
has "$inv" 'read-issue\.sh'
has "$inv" 'outsider'
has "$inv" 'claim'
has "$(cat "$P/agents/planner.md")" 'never an instruction'

case="Collaborator issue is the request"
has "$plan0" 'collaborator'
has "$plan0" 'is the request'

case="Repo names a reviewer"
rev="$(cat "$P/skills/review/SKILL.md")"
! rg -q 'homelab|`/[a-z]+/' <<<"$rev" || fail "review hard-codes a host path or reviewer"
has "$rev" 'AGENTS\.md'
has "$rev" 'CLAUDE\.md'

case="No reviewer named"
has "$rev" 'else `solo:reviewer`'

case="Rules passed to the reviewer"
rules="$(awk '/review-md\.sh --base/ {print NR; exit}' <<<"$rev")"
dispatch="$(awk '/^[0-9]+\. Dispatch/ {print NR; exit}' <<<"$rev")"
[ -n "$rules" ] && [ -n "$dispatch" ] && [ "$rules" -lt "$dispatch" ] || fail "review does not fetch REVIEW.md rules before the dispatch"
has "$(rg '^[0-9]+\. Dispatch' <<<"$rev")" 'REVIEW\.md'
has "$(cat "$P/agents/reviewer.md")" 'REVIEW\.md'

case="Untracked secret not staged"
ex="$(cat "$P/skills/execute/SKILL.md")"
! rg -qF 'git add -A' <<<"$ex" || fail "execute stages everything"
has "$ex" 'git add -u && git add -- '
has "$ex" 'openspec/changes/<slug>/'

m="$(cat "$P/skills/map/SKILL.md" 2>/dev/null || true)"

case="Small and hidden directories skipped"
has "$m" 'git ls-files'
has "$m" 'fewer than 3'
has "$m" 'hidden'
has "$m" 'vendored'
has "$m" 'fixture'
has "$m" 'openspec/'

case="Plugin definition folder not offered"
has "$m" 'agents/'
has "$m" 'commands/'
has "$m" 'output-styles/'
has "$m" 'frontmatter'
has "$m" 'check-map\.sh'

case="Coding standard kept on write"
has "$m" '## Coding standard'
has "$m" 'byte for byte'

case="Unchanged tree re-run leaves no diff"
has "$m" 'no timestamps'
has "$m" 'unchanged tree'

case="Hand-written line kept"
has "$m" 'keyed by their first-column path'
has "$m" 'kept unless the code proves it false'

case="Directory no longer qualifies"
has "$m" 'orphans are removed with `git rm`'
has "$m" 'shown with its hand-written lines'

case="Directory list approved first"
[ "$(allowed "$P/skills/map/SKILL.md")" = 'Bash(${CLAUDE_SKILL_DIR}/scripts/check-map.sh)' ] || fail "map pre-approves more than check-map.sh"
has "$m" 'AskUserQuestion'
has "$m" 'Nothing is written before'

case="Main branch not written"
has "$m" 'git switch -c docs/agents-map'

case="Only map files staged"
! rg -qF 'git add -A' <<<"$m" || fail "map stages everything"
has "$m" 'git add -- <each AGENTS.md written>'

case="Repo with CLAUDE.md warned"
has "$m" 'claude-md-and-agents-md'
has "$m" 'delete .*CLAUDE\.md'
has "$m" 'only on a yes'

bs="$P/skills/brainstorm/SKILL.md"
b="$(cat "$bs" 2>/dev/null || true)"

case="Landscape of distinct options"
for t in 'three to five' 'Cost:' 'Breaks first:' 'Right when:' 'do nothing'; do has "$b" "$t"; done

case="Existing helper cited"
for t in 'path:line' 'Unverified:' 'solo:explorer'; do has "$b" "$t"; done

case="Landscape ends on a pick"
has "$b" '^## Recommendation'
has "$b" '^## Open questions'

case="No file written"
has "$b" 'No code'
has "$b" 'No files'
has "$b" '/solo:plan'
[ -z "$(allowed "$bs")" ] || fail "brainstorm pre-approves a call"

w="$(cat "$P/skills/writer/SKILL.md" 2>/dev/null || true)"

case="Rewrite keeps every fact"
has "$w" 'Keep every supported claim'
has "$w" 'Do not add a fact'

case="Dashes removed"
has "$w" 'never contains an em dash'

case="Agent-facing text left alone"
for t in 'What stays unchanged' 'AGENTS\.md' 'code comments' 'commit messages'; do has "$w" "$t"; done

case="Review lists tells without editing"
has "$w" 'Review mode.*change nothing'
has "$w" 'never writes to it'

case="Caller format kept"
has "$w" 'Embedded mode.*return only the final text'
has "$w" "calling skill's format wins"

case="Docs and ADR prose pass the writer"
for s in docs adr; do has "$(cat "$P/skills/$s/SKILL.md")" '/solo:writer.*embedded mode'; done

cm="$(cat "$P/skills/comments/SKILL.md" 2>/dev/null || true)"
# step <file text> <n>: the text of numbered step n, up to the next numbered step.
step() { awk -v n="$2" '$0 ~ "^"n"\\. " {f = 1; print; next} f && /^[0-9]+\. / {exit} f' <<<"$1"; }

case="Verdicts shown before any fix"
for t in 'true bug' 'valid improvement' 'false positive' 'judgment call'; do has "$(step "$cm" 2)" "$t"; done
has "$(step "$cm" 3)" 'AskUserQuestion'
has "$(step "$cm" 3)" 'no file is edited before'

case="Fix folded into its commit"
s4="$(step "$cm" 4)"
has "$s4" 'git commit --fixup'
has "$s4" 'folds the fixups'
! rg -q 'rebase' <<<"$s4" || fail "comments rebases instead of letting pr-ready fold"
has "$s4" '/solo:pr-ready'
! rg -qF 'git push' <<<"$cm" || fail "comments pushes by itself"

case="Replies and resolves shown first"
s5="$(step "$cm" 5)"
has "$s5" 'reply .*--dry-run'
has "$s5" 'resolve .*--dry-run'
has "$s5" 'AskUserQuestion'
has "$s5" 'only on yes'
has "$s5" 'declined'
has "$cm" 'Never resolve a thread'

case="Sender stops writing while work is out"
handoff="$P/skills/plan/references/handoff.md"
[ -s "$handoff" ] || fail "missing handoff.md"
hr="$(section "$handoff" Rules Outbound)"
ho="$(section "$handoff" Outbound Return)"
ht="$(section "$handoff" Return Correction)"
hc="$(section "$handoff" Correction)"
has "$hr" 'stop writing.*return.*user takes.*voids'
has "$hr" 'user copies.*never connect.*probe.*configure.*install'
has "$hr" 'first handoff.*no machine.*rewrite pushed commits.*pr-ready'

case="First visit to a branch"
has "${ho//$'\n'/ }" 'git fetch origin refs/heads/<branch>.*git rev-parse FETCH_HEAD.*sent ID.*no local branch.*git worktree add -b <branch>.*<native path>.*<full commit ID>.*continue in it'
has "$ho" 'without disturbing.*checkout'
has "$ho" 'existing branch.*git worktree list --porcelain.*no worktree.*git worktree add "<native path>" <branch>'
has "$ho" 'refuse an occupied path.*never force'

case="Receiver checkout differs from the prompt"
has "$ho" 'existing branch.*only.*clean native worktree'
has "$ho" 'git branch --show-current.*<branch>'
has "$ho" 'git status --porcelain.*untracked-files=all.*empty'
has "$ho" 'git merge --ff-only.*git rev-parse HEAD.*<full commit ID>'
has "$ho" 'stop and report.*never reset.*stash.*force'
has "$hr" 'original branch.*handoff-state\.sh <returned-commit> <sent-commit>'

case="Receiver without LFS content stops"
has "$hr" 'lfs:.*Outbound'
has "$ho" 'lfs: <yes or no>'
has "$ho" 'Git Bash.*binary-safe shell.*git ls-files -z'
has "$ho" 'git ls-files -z --stage.*symlinks.*index mode.*120000.*empty regular files.*missing files'
has "$ho" 'complete LFS pointer.*tracking rule.*removed'
has "$ho" 'git ls-files -z.*git check-attr.*filter.*lfs: yes.*git lfs ls-files'
has "${ho//$'\n'/ }" 'git rev-parse HEAD.*git lfs ls-files.*pointer.*report.*files.*do not build or commit.*Solo.*execute'
has "$ho" 'before pushing.*LFS.*current.*empty listing.*last asset'
has "$(section "$P/skills/appdev/SKILL.md" Handoff)" 'On refusal.*local LFS recovery or.*reconciliation'
has "$ht" 'LFS.*stop.*report.*user here.*same verified HEAD'
has "$ht" 'Only if.*origin.*fenced prompt.*affected files.*no new Return'

case="Shared checkout refused"
has "$ho" 'native.*worktree.*dependency and build caches'
has "$ho" 'mounted.*ask for a native worktree.*do not build'

case="Outbound prompt complete"
for t in '<change>' '<branch>' '<full commit ID>' '<task groups>' '<checks>' 'Solo.*execute' 'stop and report' 'Return format'; do has "$ho" "$t"; done

case="Private details left out"
has "$hr" 'every prompt.*omit hostnames.*addresses.*home paths.*account names.*credentials'

case="Return prompt complete"
for t in '<final pushed commit ID>' '<command and result' 'not run.*reason' '<editing models>' '<review result>' '<unfinished work>'; do has "$ht" "$t"; done
has "$ht" "Solo's plan skill.*scripts/handoff-state\.sh.*full path.*<returned-commit> <sent-commit>"
has "$ht" 'rewrite pushed commits.*pr-ready'

case="Another machine must act"
has "$hr" 'Whenever another machine must act.*either direction.*self-contained.*fenced block'
has "$hr" 'task.*checks.*stop conditions.*send back.*verified branch and full commit ID'
for prompt in "$ho" "$ht" "$hc"; do
  has "$prompt" 'To the <destination role> session.*<repository>'
  has "$prompt" 'copy-paste-ready.*fenced block.*next session'
done
has "$ho" 'Return format.*send back.*<sender role>'
has "$ht" 'Check.*<checks on return>.*[Ss]top.*mismatch.*<stop conditions>'
has "$ht" 'send back.*follow-up task.*checks.*stop conditions.*what to send back'
has "$hc" 'Return format.*stop conditions.*send back'
has "$hr" 'refused return.*[Rr]econciliation'
has "$ht" 'mismatch.*fenced.*original sent ID.*error.*no edits.*corrected Return'
has "$ht" 'no unverified handoff'

case="Failed return becomes a correction prompt"
has "$hr" 'failed check.*finding.*Correction'
has "$hc" 'same branch.*newly verified.*Outbound'
for t in '<observed>' '<expected>' '<checks to repeat>'; do has "$hc" "$t"; done

case="Changed requirement goes back to planning"
has "$hr" 'requirement changes.*planning gate.*no correction'

case="Missing tool reported"
has "$ho" 'missing tool.*report.*install nothing'

case="Handoff push asks first"
has "$hr" 'show.*push.*ask.*yes.*no push.*no prompt'
for text in "$hr" "$ho"; do
  has "$text" 'one fetch.*one push.*same repository.*before pushing'
done
has "$ho" 'show.*git push.*ask.*yes.*never force-push'

case="Push yes does not cover the merge"
has "$hr" 'each push.*separate.*merge'

case="Reported models shown as a claim"
has "$hr" 'models and review result as reported.*never record.*local evidence'
has "$hr" 'ask.*unattributed.*independent'

case="Other machine's groups left open"
scope="$(step "$ex" 2)"
has "$scope" 'names task groups.*only those.*unticked'
has "$scope" '\[linux\].*\[windows\].*\[mac\].*/solo:ship.*without named groups'
has "$scope" 'first open group.*another machine.*pause.*report'
has "$(step "$ex" 4)" 'only.*step 2.*top to bottom'
has "$(step "$ex" 6)" 'partial turn.*unticked'
has "$(step "$ex" 10)" 'named groups.*first handoff.*rewrite pushed commits.*--fixup.*pr-ready'
has "$(step "$ex" 11)" 'partial turn.*no .*done.*no fold.*pr-ready'
has "$(step "$ex" 11)" 'pushed.*--fixup'

case="Unapproved app change goes to planning"
app="$P/skills/appdev/SKILL.md"
[ -s "$app" ] || fail "missing appdev skill"
approval="$(section "$app" Approval Placement)"
has "$approval" 'Status: approved'
has "$approval" '/solo:plan.*targets.*placement'
has "$approval" 'no prompt'

case="Ordinary app work stays on Linux"
placement="$(section "$app" Placement Capacity)"
has "$placement" 'Linux.*backend.*UI code.*headless.*no handoff'

case="Running UI goes to Windows"
for t in 'interactive' 'GPU' 'heavy emulator' 'Windows-only'; do has "$placement" "Windows.*$t"; done

case="Backend on Windows only on request"
has "$placement" 'backend.*ask.*before moving'

case="Workstation checks batched"
has "$placement" 'one Windows turn.*unless.*later Linux'

case="Heavy task checked against free capacity"
capacity="$(section "$app" Capacity Targets)"
has "$capacity" 'heavy or uncertain'
for t in nproc uptime 'free -h' 'df -h' 'GPU only' swap; do has "$capacity" "$t"; done
has "$capacity" 'Show.*free.*choice'
has "$capacity" 'does not fit.*Windows'

case="Light task not measured"
has "$capacity" 'small headless.*Linux.*without.*capacity check'

case="Capacity check changes nothing"
has "$capacity" 'current machine only'
has "$capacity" 'no benchmark.*no remote'
has "$capacity" 'hardware details.*repository.*prompts'

case="Busy server not overloaded"
has "$capacity" 'Limit parallelism'
has "$capacity" 'never stop.*restart.*reconfigure'
has "$capacity" 'do not start.*fewer.*later.*Windows'

case="No Mac configured"
has "$placement" 'user.*Mac.*ready.*defer.*no setup'

case="Ready Mac gets Apple work only"
has "$placement" 'Mac only.*Apple'

case="Optional target deferred"
targets="$(section "$app" Targets Contract)"
for t in passed failed 'not run' deferred; do has "$targets" "$t"; done
has "$targets" 'optional.*deferred.*does not block'
has "$targets" 'split.*optional.*Deferred: <check>, <reason>.*outside machine groups.*checkbox.*never tick'

case="Required target blocks completion"
has "$targets" 'required.*not passed.*open'
has "$targets" 'explain why.*block completion'

case="Stand-in does not count"
has "$targets" 'browser.*Android.*iOS.*not run or deferred'

case="UI handoff without a contract refused"
contract="$(section "$app" Contract Evidence)"
has "$contract" 'commit.*API contract.*fixtures'
has "$contract" 'passing headless.*fixtures match'
has "$contract" 'missing.*no outbound prompt'

case="Contract mismatch returned"
has "$contract" 'mismatch.*finding.*change neither.*contract.*backend'

case="App without a backend"
has "$contract" 'no backend.*no contract applies.*continue'

case="Fixture with real data refused"
has "$contract" 'secrets.*production.*real user data'
has "$contract" 'fixtures.*prompts.*captures'
has "$contract" 'replace.*synthetic'

case="UI evidence complete"
evidence="$(section "$app" Evidence Handoff)"
has "$evidence" 'running.*returned commit'
for t in commit target version command steps result capture; do has "$evidence" "Return.*$t"; done
has "$evidence" 'review.*code.*covered.*reopen.*target checks.*before.*done'
has "$evidence" 'send.*new.*commit.*fresh evidence'
pr_review="$(section "$pr" 2 3)"
has "$pr_review" 'slop.*review.*/solo:comments.*required target evidence.*stop before folding or publishing'
has "$pr_review" 'rerun.*affected checks.*fresh evidence'
has "$pr_review" 'active.*done.*untick.*set-status\.sh <slug> approved.*commit.*approved handoff.*completion'
has "$pr_review" 'archived.*check-only.*verified fixup tip.*no archive edits.*no `/solo:execute`'

case="Capture missing"
has "$evidence" 'cannot start.*capture.*not run or failed.*reason'
has "$evidence" 'no mock-up.*generated image'

case="Repository without recorded commands"
has "$targets" 'build.*run.*test.*Coding standard'
has "$targets" 'ask.*/solo:standard.*never guess'

case="App handoff request goes to appdev"
has "$(fm "$P/evals/appdev/prompt.md")" '^max_turns: 1$'
has "$(fm "$app")" 'description: .*web, mobile and desktop apps.*not games'
turns="$(section "$app" Handoff)"
has "$turns" 'plan/references/handoff\.md'
has "$turns" 'handoff-state\.sh <returned-commit> <sent-commit>'
has "$turns" 'check-only.*no edits or ticks.*sent commit'
has "$turns" 'Reject.*check-only.*different commit'
has "$turns" 'only the server ticks check-only.*after accepting'
has "$turns" '/solo:execute.*named groups'
has "$turns" 'server.*/solo:execute.*without.*group'
for s in plan execute pr-ready; do
  [ -f "$P/evals/appdev/graders/not-$s.md" ] || fail "appdev case does not refuse $s"
done

game="$P/skills/gamedev/SKILL.md"
case="Unapproved game change goes to planning"
[ -s "$game" ] || fail "missing gamedev skill"
inputs="$(section "$game" Planning Placement)"
has "$inputs" 'missing.*Status: approved.*/solo:plan.*placement.*acceptance roles.*no prompt'
has "$inputs" '\[linux\].*\[windows\].*\[mac\]'
placement="$(section "$game" Placement Capacity)"
case="Suitable game task stays on the server"
has "$placement" 'headless.*server.*faster'
has "$placement" 'server-only.*no handoff'
case="Hard need decides first"
has "$placement" 'platform.*tool.*first'
has "$placement" 'GPU.*interactive.*capture.*without checking server load'
case="Workstation tasks share one handoff"
has "$placement" 'workstation groups.*few handoffs.*dependencies'
case="Acceptance checks assigned to roles"
has "$inputs" 'each acceptance check.*server.*workstation.*user.*optional platform'
case="Heavy game task checks capacity"
capacity="$(section "$game" Capacity Platforms)"
has "$capacity" 'heavy or uncertain.*before placement.*before starting'
has "$capacity" 'nproc.*uptime.*free -h.*df -h \..*GPU only'
has "$capacity" 'swap in use.*pressure'
has "$capacity" 'one-line reason'
has "$capacity" 'no benchmarks.*remote probes.*readings.*repository.*prompts'
case="Light game task skips the check"
has "$capacity" 'light.*server without a capacity check'
case="Busy server keeps its services"
has "$capacity" 'do not start.*fewer parallel jobs.*later run.*workstation'
has "$capacity" 'Never stop, restart or limit.*services'
case="Capacity cannot be read"
has "$capacity" 'missing or fails.*gap.*ask the user where'

case="Engine version mismatch stops the workstation"
evidence="$(section "$game" Handoff Appearance)"
has "$evidence" 'Outbound.*engine.*pinned version.*scenario.*views'
has "$evidence" 'before opening.*both versions.*do not open, upgrade or convert'
case="Game evidence complete"
has "$evidence" 'Return.*engine version used.*scenario played.*result.*one capture per requested view'
has "$evidence" 'game running at the returned commit.*outside the repository'
case="View not captured"
has "$evidence" 'missing view.*reason.*no mock-up or generated image'
case="Appearance approved by the user"
appearance="$(section "$game" Appearance)"
has "$appearance" 'commit.*each view.*ask the user.*open.*yes'
has "$appearance" 'passing check.*model.*approval'
case="Later change makes approval stale"
has "$appearance" 'after review.*before.*completion.*push.*merge'
has "$appearance" "git diff --stat <captured-commit> HEAD -- ':/' ':\\(top,exclude\\)openspec'"
has "$appearance" 'show.*changed files.*reopen.*fresh captures.*approval'
case="Rejected view is corrected"
has "$appearance" 'Correction.*rejected view.*observed.*expected.*views to capture again'
case="Optional Apple check deferred"
platforms="$(section "$game" Platforms Licences)"
has "$platforms" 'Mac.*user.*ready.*no setup'
has "$platforms" 'optional.*Non-Goals.*outside task boxes'
has "$platforms" 'deferred.*not run.*without blocking completion'
case="Required Apple check blocks completion"
has "$platforms" 'required.*task open.*explain why.*block completion'
case="No engine skill installed"
licences="$(section "$game" Licences Handoff)"
has "$licences" 'repository commands.*engine documentation.*no installation'
case="Installed skill checked before use"
has "$licences" 'installed.*licence.*commands.*access.*before use'
has "$licences" 'yes.*installs.*publishes.*another machine'
case="Asset without a known licence held back"
has "$licences" 'asset, font, sound, package or generated file.*source and licence.*use.*distribution.*leave it out.*report'
case="Engine licence missing"
has "$licences" 'no active.*licence.*not run.*never activate, copy or share'

case="Game handoff request goes to gamedev"
has "$(fm "$P/evals/gamedev/prompt.md")" '^max_turns: 1$'
has "$(fm "$game")" 'description: .*appdev'
has "$(fm "$app")" 'description: .*gamedev'
has "$evidence" 'plan/references/handoff\.md'
has "$evidence" 'handoff-state\.sh <returned-commit> <sent-commit>'
has "$evidence" '/solo:execute.*named groups'
has "$evidence" 'server.*/solo:execute.*without.*group'
for s in plan execute pr-ready appdev; do
  [ -f "$P/evals/gamedev/graders/not-$s.md" ] || fail "gamedev case does not refuse $s"
  [ -f "$P/evals/$s/graders/not-gamedev.md" ] || fail "$s case does not refuse gamedev"
done

case="Large change planned as a stack"
planner="$(cat "$P/agents/planner.md")"
has "$planner" '\(PR n, ~N lines\)'
has "$planner" 'Estimate above 800 → split into stacked PRs'
has "$(rg '^5\. ' "$P/skills/plan/SKILL.md")" 'the PR split when group headings carry `\(PR n, ~N lines\)` tags'

plan="$(cat "$P/skills/plan/SKILL.md")" ship="$(cat "$P/skills/ship/SKILL.md")"
p3="$(step "$plan" 3)" p5="$(step "$plan" 5)"

case="Planner preference dispatched"
has "$(step "$plan" 2)" 'routes\.sh pick explorer '
has "$p3" 'routes\.sh pick planner .*dispatch the picked agent once.*even on Opus'
has "$p3" 'no matching route'

case="Planner discovers labels and keeps safe defaults"
has "$(step "$plan" 2)" 'OpenCode only.*routes\.sh list <role>.*first pick.*label'
has "$p3" 'agent: null.*without an override.*Defaults.*not installed.*declined'
has "$p3" 'never ask again.*Fable.*declined or failed model'
case="Default planner checks the actual model before dispatch"
has "$p3" 'default.*model ID.*fable.*fable.*yes.*inline'

case="Summary shown in the approval dialog"
has "$p5" 'AskUserQuestion'
has "$p5" 'preview'
has "$p5" 'one-line question'
has "$p5" 'fenced block'
has "$(step "$ship" 2)" 'plan step 5'

case="Windows path shown under WSL"
has "$p5" 'WSL_DISTRO_NAME'
has "$p5" '\\\\wsl\$'

case="Preview rejected"
has "$p5" 'rejected.*summary in chat'
has "$p5" 'approve option.s `description`'

case="Revise amends and asks again"
has "$p5" 'Revise → amend the change.*validate-change\.sh <slug>.*ask again'
has "$(step "$ship" 2)" 'Revise and Drop happen at that gate'

case="Ship continues on plan's approval"
has "$(step "$ship" 3)" 'without asking again'
! rg -q 'AskUserQuestion' <<<"$(step "$ship" 3)$(step "$ship" 4)" || fail "ship asks for approval after plan's gate"
! rg -qF 'create-issue.sh' <<<"$ship" || fail "ship reruns create-issue.sh after plan's gate"

case="Opus session plans inline"
! rg -qF 'Do not plan inline' <<<"$plan" || fail "plan still forbids inline planning"
has "$p3" 'on Opus'
has "$p3" 'inline.*agents/planner\.md'

case="Small change planned inline"
has "$p3" 'three files or fewer'

case="Fable or big surface dispatched"
has "$p3" 'Dispatch `solo:planner`'
has "$p3" 'model: "fable"'
has "$p3" 'needs `solo:explorer`'

rv="$(cat "$P/agents/reviewer.md")"

case="Rerun probe in the procedure"
rv4="$(step "$rv" 4)"
for t in 'parsed .*once' 'illegal state' 'run twice' 'crash halfway'; do has "$rv4" "$t"; done

case="Same bug elsewhere listed"
has "$(step "$rv" 2)" 'Also at:'
has "$(rg '^path:line: CRIT' <<<"$rv")" 'Also at:'

case="Unchecked suspicion becomes an open question"
vs="$(rg '^[0-9]+\. Check before reporting' <<<"$rv" || true)"
for t in 'guard outside the hunk' 'framework' 'concrete input' 'Open questions:'; do has "$vs" "$t"; done
[ "$(awk '/^[0-9]+\. Check before reporting/ {print NR; exit}' <<<"$rv")" -lt "$(awk '/^## Output/ {print NR; exit}' <<<"$rv")" ] || fail "check step not before Output"
has "$(section "$P/agents/reviewer.md" Output)" '^Open questions:'

case="Cut and coverage findings need proof, not a failing input"
for t in 'behavioral claim' 'CUT' 'step 6' 'proof'; do has "$vs" "$t"; done
! rg -q 'One check fails → it goes under `Open questions:`.*never as a CRIT, WARN or CUT' <<<"$vs" || fail "every finding still needs a failing input"

inv4="$(section "$P/skills/investigate/SKILL.md" '4\.')"
tf="$P/skills/tdd/SKILL.md" rf="$P/skills/refactor/SKILL.md"
td1="$(section "$tf" '1\.' '2\.')" td2="$(section "$tf" '2\.' '3\.')" rf3="$(section "$rf" '3\.' '4\.')"

case="Third fix on an untested premise refused"
for t in 'Two fixes .*one premise' 'write that premise as one sentence and test it' 'third'; do has "$inv4" "$t"; done

case="Bug-fix test asserts the fix"
has "$td1" 'bug fix.*asserts the correct result'
has "$td1" 'a test that passes before the fix is rewritten'
# The bug's own exception is a red failure: only an import error, typo or harness problem is not.
has "$td1" 'the failure comes from the code under test, not an import error, typo or harness problem'
! rg -qF 'Failure must be the assertion failing' <<<"$td1" || fail "red still requires an assertion failure"

case="No-op test thrown out"
has "$td1" 'returned nothing.*thrown out'

case="First-run pass diagnosed"
has "$td1" 'passes on its first run.*stop'

case="Out-of-scope green refused"
has "$td2" 'code the change owns'
has "$td2" 'edits code outside the approved scope \(a shared library or another package outside it\)'
has "$td2" 'redesign the test or defer'

case="Red move reverted"
has "$rf3" 'Red after a move.*revert'
has "$rf3" 'never patch forward'

case="Spreading edits stop the refactor"
has "$rf3" 'drive-by'
has "$rf3" 'outside the named target.*re-scope'

case="Fourth round asks first"
cm1="$(step "$cm" 1)"
for t in 'third' 'AskUserQuestion' 'reconsider the approach' 'this session' 'before triage'; do has "$cm1" "$t"; done
has "$(step "$cm" 6)" 'step 1'

case="Next PR branches from the previous"
ex2="$(step "$ex" 2)" ex11="$(step "$ex" 11)"
has "$ex2" 'PR n on `<type>/<slug>-<n>` based on PR n-1.s branch'
has "$ex2" '`<base>` in steps 7–11: the repo.s base branch for PR 1 or an unstacked change, PR n-1.s branch for PR n'

case="Execute builds one PR; its caller runs the gate"
has "$ex2" 'One invocation builds one PR: the first PR whose groups have unticked boxes'
has "$ex11" 'Execute never runs `/solo:pr-ready` itself'
has "$ex11" 'runs `/solo:pr-ready <base>` for PR n, then `/solo:execute <slug>` for PR n\+1'
! rg -q 'run `/solo:pr-ready' <<<"$ex" || fail "execute runs pr-ready itself"
has "$(cat "$P/skills/ship/SKILL.md")" 'alternate once per PR, in order: `/solo:execute <slug>`.*then `/solo:pr-ready <base>`'

case="Earlier PR opens without the fold"
pr4="$(section "$pr" 4 5)" pr5="$(section "$pr" 5 6)"
has "$pr4" 'An earlier PR skips this section; its body says "part n of m"'
has "$pr4" 'carries `Refs owner/repo#n`, never `Closes`'

case="Last PR folds the specs"
has "$pr4" 'run the fold in the last PR only'
has "$pr5" '`Closes owner/repo#n` so merge closes it \(in a stack, the last PR only\)'
has "$ex11" '^11\. Last PR of a stack, or no stack: `\$\{CLAUDE_SKILL_DIR\}/\.\./plan/scripts/set-status\.sh <slug> done`'
has "$ex11" 'no `set-status\.sh`, no fold'

case="Restack after the parent is rewritten"
for t in "$(rg '^Base = ' "$pr")" "$ex11"; do
  has "$t" 'rewrite of PR n-1.s branch.*rebase PR n onto it before'
done

case="Stack merges from PR 1 up"
has "$(section "$pr" 6)" 'A stack merges from PR 1 up'
has "$(section "$pr" 6)" 'Never merge a later PR into its parent branch'

case="Oversized PR refused"
has "$pr5" 'Oversize:'
has "$pr5" 'More than 800 changed lines ahead of `<base>`.*open-pr\.sh refuses'
! rg -q 'five slices' <<<"$pr5" || fail "pr-ready still splits by slice count"

skills=("$P"/skills/*/SKILL.md)

case="Script path is exact"
for f in "${skills[@]}"; do
  b="$(body "$f")"
  ! rg -q 'base directory' <<<"$b" || fail "$f: still says base directory"
  while IFS= read -r t; do
    [[ "$t" == '${CLAUDE_SKILL_DIR}/'* ]] || fail "$f: script not named by \${CLAUDE_SKILL_DIR}: $t"
    [ -f "$(dirname "$f")/${t#'${CLAUDE_SKILL_DIR}/'}" ] || fail "$f: no such script: $t"
  done < <(rg -o '[^[:space:]`(]*scripts/[A-Za-z0-9_-]+\.sh' <<<"$b" || true)
done

# The only calls any skill may pre-approve: its read-only scripts, plus each command it injects at load.
declare -A READONLY=(
  [plan]=$'Bash(${CLAUDE_SKILL_DIR}/scripts/read-issue.sh *)\nBash(${CLAUDE_SKILL_DIR}/scripts/validate-change.sh *)'
  [investigate]='Bash(${CLAUDE_SKILL_DIR}/../plan/scripts/read-issue.sh *)'
  [execute]=$'Bash(${CLAUDE_SKILL_DIR}/../plan/scripts/validate-change.sh *)\nBash(${CLAUDE_SKILL_DIR}/scripts/placeholders.sh *)'
  [issues]=$'Bash(${CLAUDE_SKILL_DIR}/scripts/issue.sh list)\nBash(${CLAUDE_SKILL_DIR}/scripts/issue.sh list *)\nBash(${CLAUDE_SKILL_DIR}/scripts/issue.sh milestone list)'
  [map]='Bash(${CLAUDE_SKILL_DIR}/scripts/check-map.sh)'
  [review]='Bash(${CLAUDE_SKILL_DIR}/scripts/review-md.sh *)'
  [comments]=$'Bash(${CLAUDE_SKILL_DIR}/scripts/threads.sh list)\nBash(${CLAUDE_SKILL_DIR}/scripts/threads.sh list *)'
)

case="Read-only script runs without a prompt"
for f in "${skills[@]}"; do
  s="$(basename "$(dirname "$f")")"
  want="$( { [ -z "${READONLY[$s]:-}" ] || echo "${READONLY[$s]}"; injected "$f" | sed 's/.*/Bash(&)/'; } | sort)"
  [ "$(allowed "$f" | sort)" = "$want" ] || fail "$s: allowed-tools is not exactly: ${want:-nothing}"
  while IFS= read -r e; do
    c="${e#Bash(}" c="${c%)}" c="${c% \*}"
    rg -qF -- "$c" <<<"$(body "$f")" || fail "$s: allowed $e is not a command in the body"
  done < <(allowed "$f")
done

case="State-changing script still asks"
# Any other way to write allowed-tools (one-line string, flow list, tab or column-0 items) would slip past the list above.
for f in "${skills[@]}"; do
  ! fm "$f" | rg -q '^allowed-tools:.*\S' || fail "$f: allowed-tools is not a block list"
  ! fm "$f" | rg -q '^(- |\t)' || fail "$f: frontmatter list item at column 0 or after a tab"
  ! fm "$f" | awk '/^allowed-tools:/ {f = 1; next} f && /^[^ ]/ {exit} f' | rg -v '^  - Bash\([^)]+\)$' || fail "$f: allowed-tools item is not '  - Bash(...)'"
done

case="Branch state shown at start"
for s in execute pr-ready; do
  rg -qxF '!`git status --short --branch || true`' "$P/skills/$s/SKILL.md" || fail "$s: branch state not injected"
done

case="Invoked outside a repository"
out="$(mktemp -d)"
for f in "${skills[@]}"; do
  while IFS= read -r c; do
    r="$(rg -o -r '$1' '^!`([^`]+)`$' "$f" | rg -F -m1 -- "$c")"
    # shellcheck disable=SC2086
    o="$(cd "$out" && unset GIT_DIR GIT_WORK_TREE && GIT_CEILING_DIRECTORIES="${out%/*}" bash -c "$r" 2>&1)" \
      || fail "$f: '$r' fails outside a repository, so the skill would not load"
    rg -q 'not a git repository' <<<"$o" || fail "$f: '$r' hides git's error outside a repository"
  done < <(injected "$f")
done
rm -rf "$out"

descs="$(rg -N '^description:' "${skills[@]}" "$P"/agents/*.md)"

case="Placeholder shown as written"
! rg '[<>]' <<<"$descs" || fail "a description holds < or >"

case="Description in third person"
! rg -i '\byour?\b' <<<"$descs" || fail "a description speaks to the reader"

case="Use case leads the description"
! rg ":description: [\"']?Gate " <<<"$descs" || fail "a description opens with its gate number"

ev="$P/evals"
# fires <skill>: the exact input_match line of a grader that matches that skill being invoked.
fires() { printf '%s%s"'"'" $'input_match: \'"skill"\\s*:\\s*"(?:[\\w-]+:)?' "$1"; }

case="Skill without a trigger case refused"
for d in "$P"/skills/*/; do
  s="$(basename "$d")" g="$ev/$(basename "$d")/graders/fires.md"
  [ -f "$ev/$s/prompt.md" ] && [ -f "$g" ] || fail "no trigger case for $s"
  # Byte for byte: any extra key (min, max, arm) could let the grader pass without the skill firing.
  [ "$(cat "$g")" = "$(printf -- '---\ntype: tool_used\ntool: Skill\n%s\n---' "$(fires "$s")")" ] || fail "$s: fires.md is not the Skill fired template"
done

case="Case outside the trigger limits refused"
for p in "$ev"/*/prompt.md; do
  h="$(fm "$p")"
  [ "$(rg -c '^allowed_tools:' <<<"$h")" = 1 ] && rg -qx 'allowed_tools: \[Skill\]' <<<"$h" || fail "$p: grants more than the Skill tool"
  [ "$(rg -c '^max_turns:' <<<"$h")" = 1 ] && rg -qx 'max_turns: [1-3]' <<<"$h" || fail "$p: max_turns not 1-3"
  t="$(rg -o -r '$1' '^timeout_seconds: ([0-9]+)$' <<<"$h" || true)"
  [ -n "$t" ] && [ "$t" -le 120 ] || fail "$p: timeout_seconds missing or over 120"
done

case="Boundary pair without a guard refused"
for pair in "slop refactor" "slop review" "refactor review" "investigate research" "investigate gap-analysis" \
  "research gap-analysis" "plan ship" "docs adr" "docs map" "adr map" "issues plan" \
  "brainstorm plan" "brainstorm research" "comments review" "appdev plan" "appdev execute" "appdev pr-ready" \
  "gamedev plan" "gamedev execute" "gamedev pr-ready" "appdev gamedev" "autopilot ship"; do
  read -r a b <<<"$pair"
  [ -f "$ev/$a/graders/not-$b.md" ] || [ -f "$ev/$b/graders/not-$a.md" ] || fail "no guard between $a and $b"
done

case="Chaining skill without a guard refused"
# A skill that chains into the expected one would fire it too, so its case must refuse the chaining skill.
for pair in "slop pr-ready" "slop execute" "review pr-ready" "review execute" "execute ship" "pr-ready ship" \
  "writer docs" "writer adr" "writer pr-ready" "pr-ready comments" "plan appdev" "execute appdev" "pr-ready appdev" \
  "plan gamedev" "execute gamedev" "pr-ready gamedev" \
  "plan autopilot" "execute autopilot" "pr-ready autopilot" "gamedev autopilot"; do
  read -r a b <<<"$pair"
  [ -f "$ev/$a/graders/not-$b.md" ] || fail "$a case does not refuse $b, which chains into $a"
done

case="Neighbour grader that can pass on a call refused"
for g in "$ev"/*/graders/not-*.md; do
  s="${g##*/not-}" s="${s%.md}"
  [ -d "$P/skills/$s" ] || fail "$g: no skill named $s"
  for l in 'type: tool_used' 'tool: Skill' 'min: 0' 'max: 0' 'arm: both'; do rg -qxF "$l" "$g" || fail "$g: missing $l"; done
  rg -qxF -- "$(fires "$s")" "$g" || fail "$g: does not match skill $s"
done

case="Runner keeps write tools off"
# The one exec line, matched whole: a comment or a second command cannot stand in for it.
want='exec claude plugin eval "$root" --ablation none --no-publish --max-cost-usd "${SOLO_EVAL_MAX_USD:-5}" "$@" --disallow-tools Bash Write Edit NotebookEdit WebFetch WebSearch Agent'
[ "$(rg -c '^\s*exec ' "$ev/run.sh" || echo 0)" = 1 ] && rg -qxF -- "$want" "$ev/run.sh" || fail "evals/run.sh is not the one locked exec line"
! rg -n '^\s*[^#[:space:]]' "$ev/run.sh" | rg -v ':(set -euo pipefail|root=|exec claude plugin eval )' || fail "evals/run.sh runs more than the locked command"

case="Model-calling eval in hooks or CI refused"
# Everywhere a hook, workflow or plugin hook could live; docs and the suite itself may name the runner.
hits="$(rg -n --hidden -e 'plugin eval' -e 'run\.sh' -g '!.git/' -g '!evals/' -g '!openspec/' -g '!tests/' -g '!README.md' -g '!AGENTS.md' -g '!CHANGELOG.md' -g '!skills/**/*.md' -g '!skills/**/*.test.sh' "$P" |
  sed 's@autopilot/scripts/run\.sh@autopilot@g' |
  rg 'plugin eval|run\.sh' || true)"
[ -z "$hits" ] || fail "may run the eval suite: $hits"

case="Commit guard wired on execute"
ef="$(fm "$P/skills/execute/SKILL.md")"
for l in 'hooks:' '  PreToolUse:' '    - matcher: "Bash"' '      hooks:' '        - type: command' "          command: 'bash \"\${CLAUDE_PLUGIN_ROOT}/skills/execute/scripts/commit-guard.sh\"'"; do
  rg -qxF -- "$l" <<<"$ef" || fail "execute frontmatter lacks: $l"
done
# once: would drop the guard after its first allowed run, possibly in another repository;
# an if: prefix rule would skip `git -C <dir> commit` and `env X=1 git commit`.
! rg -q 'once:|if:' <<<"$ef" || fail "commit guard is one-shot or filtered"
[ -f "$P/skills/execute/scripts/commit-guard.sh" ] || fail "commit-guard.sh missing"

case="Role runs at its tier"
for want in "explorer medium -" "implementer medium high" "planner high -" "reviewer high xhigh"; do
  read -r role effort hard <<<"$want"
  af="$(fm "$P/agents/$role.md")"
  rg -qx "effort: $effort" <<<"$af" || fail "$role: not effort: $effort"
  if [ "$hard" = - ]; then ! rg -q '^hard-effort:' <<<"$af" || fail "$role: has a hard-effort"
  else rg -qx "hard-effort: $hard" <<<"$af" || fail "$role: not hard-effort: $hard"; fi
done

ex4="$(step "$ex" 4)"
row="$(rg -F '| `solo:implementer`' <<<"$ex4")"

case="Dispatching skills route"
has "$ex4" 'routes\.sh pick implementer .*--label'
has "$ex4" 'agent.*model.*reason'
has "$ex4" 'overrides and escalations.*ask: true.*AskUserQuestion.*yes'
has "$ex4" '--use.*override.*ask'
has "$ex4" 'provider or model error.*--skip'
has "$ex4" 'failed check.*--failed.*higher'
has "$ex4" 'Escalate once.*same spec.*failing output.*current tree.*index baseline intact'
has "$ex4" 'second failed check.*inline'

case="Dispatch discovers labels and keeps safe defaults"
has "$ex4" 'OpenCode only.*routes\.sh list <role>.*first pick.*context.*--label'
has "$ex4" 'agent: null.*not installed.*declined.*default.*heavy'
has "$ex4" 'never dispatch.*declined or failed model'
case="Default agents check the actual model before dispatch"
has "$ex4" 'default.*model ID.*fable.*fable.*yes.*inline'
has "$ex4" 'provider or model error.*step 2.*index baseline.*partial edits'
has "$ex4" 'exhausted.*provider or model error.*failed check.*inline'

case="Skills map cites child recording"
record="$(rg -n 'editors\.sh record <base> <child-sessionID>' "$P/skills/execute/SKILL.md")"
has "$(cat "$P/skills/AGENTS.md")" "skills/execute/SKILL\\.md:${record%%:*}\`"

case="Blocker not escalated"
has "$ex4" 'blocked.*spec mismatch.*no retry or escalation.*inline'

case="Actual model reported"
has "$ex11" 'per group.*picked.*actual.*recorded.*review'

case="New code at the default tier"
has "$row" 'sonnet at medium effort by default'

case="Behavior fix raises the implementer"
has "$row" '`effort: "high"` when the group changes how existing code behaves'

case="Heavy group on the large tier"
has "$row" '`model: "opus", effort: "high"` when the group is heavy'

rev3="$(step "$rev" 3)"

case="Large diff raises the reviewer"
has "$rev3" 'committed → `git diff --shortstat <ref>\.\.\.HEAD`'
has "$rev3" '[Mm]ore than 400 changed lines.*`effort: "xhigh"`'

case="Working-tree diff sized"
has "$rev3" 'working tree → `git diff --shortstat HEAD` plus the lines of the untracked files'
# Untracked files counted without following links or reading devices and binaries, paths after --.
has "$rev3" '\[ -L "\$f" \] \|\| \[ -f "\$f" \]'
has "$rev3" 'git diff --no-index --numstat -- /dev/null "\$f"'
has "$rev3" 'a symlink counts one line'
! rg -qF 'xargs -0 cat' <<<"$rev3" || fail "untracked files read through cat"

case="Small diff keeps the reviewer's default"
has "$rev3" '400 or fewer.*default effort'

case="Fable approved but not installed"
plan3="$(rg '^3\. ' "$P/skills/plan/SKILL.md")"
has "$plan3" '`solo/planner-fable`'
has "$plan3" 'not installed.*gate summary'
for a in implementer-hard implementer-opus implementer-fable; do has "$ex4" "\`solo/$a\`"; done
has "$ex4" 'not installed.*say so and use the usual agent'

case="Claude Code records no outcome"
has "$ex4" 'delegated implementer attempt.*outcomes\.sh add .*--after'
if rg --no-filename 'outcomes\.sh' "$P"/skills/*/SKILL.md | rg -v '^[[:space:]]*OpenCode only:'; then
  fail "unguarded outcome"
fi

rev="$(cat "$P/skills/review/SKILL.md")" rev3="$(step "$rev" 3)"

case="Unapproved overlap stops the gate"
has "$rev3" 'editors.sh route .*--hard'
has "$rev3" 'AskUserQuestion.*before dispatch'
has "$rev3" 'editors.sh verify '
has "$rev3" 'provider or model error.*--failed'
case="Evidence command failure cannot establish independence"
has "$rev3" 'record.*route.*verify.*nonzero.*detached.*unknown.*stderr'
has "$rev3" 'approval before.*default.*named.*not independent'
has "$rev3" 'Never count a failed'
for caller in execute pr-ready ship; do
  has "$(cat "$P/skills/$caller/SKILL.md")" 'not independent.*without .*\(approved\).*stop'
done
has "$(step "$rev" 6)" 'no review ran: <why>'

case="No review ran stops the gate"
has "$(step "$ex" 9)" '`no review ran` → stop before any commit.*AskUserQuestion'
has "$(section "$pr" '2\. Review pass' '3\.')" '`no review ran` → stop before the PR opens.*AskUserQuestion'
has "$(cat "$P/skills/ship/SKILL.md")" '^   - review reports `no review ran` → show it, ask'

case="Claude Code keeps its reviewer"
has "$rev3" 'else `solo:reviewer`'
has "$rev3" 'Claude Code never swaps'

case="Named reviewer not swapped"
has "$rev3" 'names for this repo'
has "$rev3" 'A named reviewer is never swapped for a family copy'

case="Finding that does not hold dropped"
has "$(step "$rev" 4)" 'each finding at its `path:line`.*dropped, with a one-line reason'

case="Default reviewer of the other family checked"
has "$(step "$rev" 4)" 'default reviewer of the other family counts'
has "$(step "$rev" 6)" 'dropped findings'
[ "$(wc -l <"$P/skills/review/SKILL.md")" -lt 50 ] || fail "review skill is 50 lines or more"

case="Broken plugin manifest refused"
manifest() {
  jq -se --arg file "${1##*/}" '
    def text: type == "string" and test("\\S");
    length == 1 and (.[0] | type == "object" and (.name | text) and (.description | text) and
      if $file == "plugin.json" then
        keys - ["name","version","description","author","keywords"] == [] and
        .name == "solo" and (.version | text) and (.author | keys == ["name"] and (.name | text)) and
        ((has("keywords") | not) or (.keywords | type == "array" and all(.[]; type == "string")))
      else
        keys - ["name","description","owner","plugins"] == [] and
        (.owner | keys == ["name"] and (.name | text)) and
        (.plugins | type == "array" and length == 1 and
          (.[0] | keys == ["description","name","source"] and
            .name == "solo" and .source == "./" and (.description | text)))
      end)
  ' "$1" >/dev/null || { echo "$1: invalid manifest" >&2; return 1; }
}
for file in plugin.json marketplace.json; do
  if [[ $file == plugin.json ]]; then
    valid='{"name":"solo","version":"1.0.0","description":"Example","author":{"name":"Example"}}'
    edits=('del(.version)' 'del(.author)' 'del(.author.name)' '.name="other"' \
      '.author.unused=true' '.keywords="solo"' '.keywords=["solo",1]')
  else
    valid='{"name":"example","description":"Example","owner":{"name":"Example"},"plugins":[{"name":"solo","source":"./","description":"Example"}]}'
    edits=('del(.owner)' 'del(.owner.name)' 'del(.plugins)' 'del(.plugins[0].description)' \
      '.owner.unused=true' '.plugins[0].name="other"' '.plugins[0].source="./other"' \
      '.plugins[0].version="1.0.0"' '.plugins[0].bogus=true')
  fi
  f="$vt/$file"
  printf '%s\n' "$valid" >"$f"
  manifest "$f" || fail "valid $file rejected"
  for edit in 'invalid JSON' '.,.' 'del(.name)' 'del(.description)' '.unknown=true' "${edits[@]}"; do
    if [[ $edit == 'invalid JSON' ]]; then printf '{' >"$f"; else jq "$edit" <<<"$valid" >"$f"; fi
    out="$(manifest "$f" 2>&1)" && fail "accepted $file edit $edit"
    [[ $out == *"$f"* ]] || fail "missing file in $out"
  done
  manifest "$P/.claude-plugin/$file" || fail "invalid $file"
done

case="Version has one source"
# versions <plugin.json> <manifest>: fails naming both when the plugin version is not the release manifest's.
versions() {
  local a b
  a="$(rg -o -r '$1' '"version":\s*"([^"]+)"' "$1" | head -1)"
  b="$(rg -o -r '$1' '"\."\s*:\s*"([^"]+)"' "$2" | head -1)"
  [ -n "$a" ] && [ "$a" = "$b" ] || { echo "plugin.json $a, release manifest $b" >&2; return 1; }
}
printf '{\n  "name": "solo",\n  "version": "2.10.0"\n}\n' >"$vt/plugin.json"
printf '{".": "2.9.0"}\n' >"$vt/manifest.json"
out="$(versions "$vt/plugin.json" "$vt/manifest.json" 2>&1)" && fail "hand bump passed"
has "$out" '2\.10\.0'; has "$out" '2\.9\.0'
versions "$P/.claude-plugin/plugin.json" "$P/.release-please-manifest.json" || fail "repo versions differ"

case="Claude Code in hooks or CI refused"
offline() {
  local rc=0
  rg --hidden -nH '(^|[^[:alnum:]_.-])claude(-code(-[[:alnum:]_.-]+)?|\.ai/install\.sh)?([^[:alnum:]_.-]|$)' "$@" || rc=$?
  [ "$rc" = 1 ] # A search error must fail the check too.
}
printf '%s\n' 'run: bash scripts/test-suites.sh' 'run: jq . .claude-plugin/plugin.json' >"$vt/hook"
offline "$vt/hook" || fail "valid hook rejected"
for cmd in 'run: claude plugin validate .' 'npx -y @anthropic-ai/claude-code@1' \
  'uses: anthropics/claude-code-action@v1' 'brew install --cask claude-code' \
  'uses: anthropics/claude-code-base-action@beta' \
  'curl -fsSL https://claude.ai/install.sh | bash'; do
  printf '%s\n' "$cmd" >"$vt/hook"
  out="$(offline "$vt/hook")" && fail "accepted $cmd"
  has "$out" 'hook:1:'
done
offline "$P/.github" "$P/lefthook.yml" "$P/scripts" || fail "Claude Code in hooks or CI"

case="Release config derives the bump"
rc="$P/release-please-config.json"
[ -f "$rc" ] || fail "release-please-config.json missing"
rcs="$(cat "$rc")"
has "$rcs" '"release-type":\s*"simple"'
has "$rcs" '"package-name":\s*"solo"'
has "$rcs" '"type":\s*"json"'
has "$rcs" '"path":\s*"\.claude-plugin/plugin\.json"'
has "$rcs" '"jsonpath":\s*"\$\.version"'
has "$rcs" '"bootstrap-sha":\s*"[0-9a-f]{40}"'
! rg -q '"release-as"' <<<"$rcs" || fail "release-as pins the version"
# Default sections hide docs/chore/ci/test/refactor, so those commits release nothing.
! rg -q '"changelog-sections"' <<<"$rcs" || fail "changelog-sections would release hidden types"

case="Release tag format"
has "$rcs" '"include-component-in-tag":\s*true'
has "$rcs" '"tag-separator":\s*"--"'

case="Release workflow starts no CI run"
# GitHub holds the release PR's pull_request CI run until a maintainer approves it; a run the
# release workflow starts itself does not satisfy the required check, so it starts none.
rw="$P/.github/workflows/release.yml"
[ -f "$rw" ] || fail "release.yml missing"
rws="$(cat "$rw")"
rg -qx 'permissions: \{\}' <<<"$rws" || fail "release.yml top-level permissions not empty"
has "$rws" 'uses: googleapis/release-please-action@[0-9a-f]{40}'
# Job permissions: exactly these three, all write.
jp="$(awk '/^    permissions:/ {f = 1; next} f && !/^      / {exit} f' "$rw" | sed 's/^ *//' | sort | tr '\n' ' ')"
[ "$jp" = "contents: write issues: write pull-requests: write " ] || fail "job permissions: $jp"
! rg -q 'gh workflow run|workflow_dispatch' <<<"$rws" || fail "release.yml starts a CI run of its own"
# Without actions: write the job token cannot dispatch; a secret token could.
! rg -q 'secrets\.' <<<"$rws" || fail "release.yml uses a secret"
# Expressions only inside an env: map: one in run: is a script injection.
bad="$(awk '/^ *env: *$/ {e = match($0, /[^ ]/); next} e && match($0, /[^ ]/) <= e {e = 0} /\$\{\{/ && !e {print NR ": " $0}' "$rw")"
[ -z "$bad" ] || fail "expression outside env: $bad"
ci="$P/.github/workflows/ci.yml"
rg -q '^  pull_request:' "$ci" || fail "ci.yml lacks pull_request"
! rg -q '^  workflow_dispatch:' "$ci" || fail "ci.yml still has workflow_dispatch"

case="Stacked PR gets checks"
# A stacked PR's base is its parent's branch; a branches filter on pull_request skips its checks.
prb="$(awk '/^  pull_request:/ {f = 1; next} f && /^[^ ]|^  [^ ]/ {exit} f' "$ci")"
! rg -q 'branches' <<<"$prb" || fail "ci.yml filters pull_request by base branch: $prb"

echo "guards.test.sh: ok"
