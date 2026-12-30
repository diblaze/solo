#!/usr/bin/env bash
set -euo pipefail
umask 077
unset GH_REPO GH_HOST CDPATH
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_COMMON_DIR GIT_PREFIX
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
here="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export XDG_CONFIG_HOME="$tmp/config" XDG_STATE_HOME="$tmp/state" PATH="$tmp:$PATH"
file="$XDG_CONFIG_HOME/solo/autopilot.json"
mkdir -p "$(dirname "$file")"
git init -q -b main "$tmp/repo"
cd "$tmp/repo"
git remote add origin https://github.com/example/project.git
git -c user.name=t -c user.email=t@example.test commit --allow-empty -qm base
git init --bare -q -b main "$tmp/origin"
git remote set-url origin "$tmp/origin"
git push -q origin main
git worktree add -qb feat/test "$tmp/feature" main
cd "$tmp/feature"
printf '%s\n' '#!/bin/sh' 'case "$*" in *"--json url"*) echo "https://${HOST_TEST:-github.com}/example/project";; *) echo example/project;; esac' >"$tmp/gh"
chmod +x "$tmp/gh"
entry='{"base":"main","grants":["plan"],"limits":{"minutes":20,"attempts":2,"dispatches":3}}'
policy() { printf '{"example/project":%s,"example/other":%s}\n' "$entry" "$entry"; }
check() { bash "$here/policy.sh" check; }
refuse() {
  if check >"$tmp/log" 2>&1; then echo "FAIL: accepted $1" >&2; exit 1; fi
  rg -qi "$2" "$tmp/log" || { cat "$tmp/log" >&2; exit 1; }
  if bash "$here/run.sh" start main <<<"Add search" >>"$tmp/log" 2>&1 ||
    compgen -G "$XDG_STATE_HOME/solo/autopilot/run-*" >/dev/null; then
    echo "FAIL: started with $1 policy" >&2; exit 1
  fi
}

# Policy names the repository
policy >"$file"
check | jq -se --argjson expected "$entry" '. == [$expected]' >/dev/null ||
  { echo "FAIL: expected only the current repository policy" >&2; exit 1; }

# Unsafe policy refused
rm "$file"
refuse missing 'missing|not found|regular file'
echo '{' >"$file"
refuse invalid 'parse|json|invalid'
policy >"$tmp/link-target"
ln -sf "$tmp/link-target" "$file"
refuse link 'link|regular file'
rm "$file"
policy >"$file"
chmod g+w "$file"
refuse group-writable 'writ|permission|unsafe'
chmod 602 "$file"
refuse world-writable 'writ|permission|unsafe'
chmod 600 "$file"
GH_REPO=other/project refuse target 'repository|GH_REPO'
HOST_TEST=enterprise.example refuse host 'enterprise.example|host'
printf '#!/bin/sh\nexit 127\n' >"$tmp/find"
chmod +x "$tmp/find"
refuse inspection 'inspect|permission|unsafe'
rm "$tmp/find"
if (( EUID == 0 )); then
  chown 65534 "$file"
  refuse owner 'owner|account'
  chown 0 "$file"
fi
for invalid in '.["example/project"].extra=1' '.["example/project"].grants=["merge"]' \
  '.oops=.["example/project"]' '.["example/other"].base="..bad"' \
  '.["example/project"].limits.minutes=-1' '.["example/other"].limits.extra=1' \
  'del(.["example/project"])'; do
  policy | jq "$invalid" >"$file"
  refuse "$invalid" 'policy|invalid|repository|grant|project'
done
policy | jq '.["example/project"].grants += ["publish"]' >"$file"
refuse publish 'draft_notice'
policy | jq '.["example/project"] += {grants:["plan","publish"],draft_notice:"  "}' >"$file"
refuse blank 'draft_notice'
policy | jq '.["example/project"] += {grants:["plan","publish"],draft_notice:"Closes #1"}' >"$file"
refuse closing 'close|draft_notice'
policy | jq '.["example/project"] |= (.grants+=["build"] | .runners.windows=["/opt/runner"])' >"$file"
refuse budget 'builds'
policy | jq '.["example/project"] |= (.grants+=["build"] | .limits.builds=1)' >"$file"
refuse runners 'runners'
for config in 'null' '{"workflow":" ","tags":[]}' '{"workflow":"ci","tags":"linux"}' \
  '{"workflow":"ci","tags":[1]}' '{"workflow":"ci","tags":[],"agent":true}'; do
  policy | jq --argjson config "$config" '.["example/project"] |= (.grants+=["remote-check"] | .remote_check=$config)' >"$file"
  refuse fleet 'remote_check'
done
policy | jq '.["example/project"].grants+=["remote-check"]' >"$file"
refuse fleet 'remote_check'
policy | jq '.["example/project"] |= (.grants+=["remote-check"] | .remote_check={workflow:"ci",tags:["linux"]})' >"$file"
check | jq -e '.grants | index("remote-check") != null' >/dev/null
policy >"$file"
mkdir solo
cp "$file" solo/
XDG_CONFIG_HOME="$PWD" refuse tracked 'repository|work ?tree|checkout'
echo "autopilot policy: ok"
