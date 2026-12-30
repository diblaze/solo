# shellcheck shell=bash disable=SC2154
# Sourced by the run script, which sets dir, id and mask: the playable build a run was asked for, made only by
# the policy's runner.

# trusted <path>: prints the real path of an executable that only this account can change or replace.
trusted() {
  local folder
  [[ $1 == /* ]] || die "the policy names no runner with an absolute path"
  folder="$(cd -P -- "${1%/*}/" 2>/dev/null && pwd)" || die "cannot read the folder of the runner $1"
  private "$folder"
  private "$folder/${1##*/}"
  [[ -f $1 && -x $1 ]] || die "the runner $1 is not an executable file"
  echo "$folder/${1##*/}"
}

# deliverable <policy entry> <platform> <draft>: refuses a build this policy or host cannot deliver.
deliverable() {
  local runner tool
  [[ -n $3 ]] || die "the output build:$2 needs the output draft; only a published revision is built"
  jq -e 'any(.grants[]; . == "build")' <<<"$1" >/dev/null || die "the policy does not grant build, which the output build:$2 needs"
  runner="$(jq -r --arg platform "$2" '.runners[$platform][0] // empty' <<<"$1")"
  [[ -n $runner ]] || die "the policy names no runner for the output build:$2"
  trusted "$runner" >/dev/null
  jq -e '.limits.attempts >= 2' <<<"$1" >/dev/null ||
    die "the output build:$2 needs limits.attempts of at least 2; a passed build publishes the draft a second time"
  for tool in timeout sha256sum stat; do command -v "$tool" >/dev/null 2>&1 || die "$tool is required for a build"; done
  command -v ffmpeg >/dev/null 2>&1 || command -v convert >/dev/null 2>&1 ||
    die "ffmpeg or ImageMagick's convert is required for a build"
}

# image <file>: one whole PNG or JPEG and nothing else, by its signature, a walk to its own end marker and a decoder that
# stops at the first error. The decoder gets the bytes on stdin and the format from here, so nothing in the file can pick
# another one.
image() {
  local kind codec ends
  ends="$(od -An -v -tx1 -N16 "$1" | tr -d ' \n'):$(tail -c 12 "$1" | od -An -v -tx1 | tr -d ' \n')"
  case "$ends" in
    89504e470d0a1a0a0000000d49484452:0000000049454e44ae426082) kind=png codec=png ;;
    ffd8ff*:*ffd9) kind=jpeg codec=mjpeg ;;
    *) return 1 ;;
  esac
  # The decoder stops after one image, so this finds where that image ends. It steps over a PNG chunk or JPEG segment by
  # its length: an EXIF thumbnail has end markers of its own. In JPEG scan data, ff00 and ffd0 to ffd7 are no markers.
  od -An -v -tu1 "$1" | awk -v kind="$kind" '
    BEGIN { skip = kind == "png" ? 8 : 2 }
    { for (i = 1; i <= NF; i++) {
        if (end) exit end = 0
        if (skip) { if (!--skip) end = last }
        else if (kind == "png") {
          if (++n <= 4) size = size * 256 + $i; else type = type * 256 + $i
          if (n == 8) { last = type == 1229278788; skip = size + 4; n = size = type = 0 } # IEND
        }
        else if (n) { size = size * 256 + $i; if (++n == 3) { skip = size - 2; n = size = 0 } }
        else if (!mark || $i == 255) mark = $i == 255
        else { mark = 0; if ($i == 216) exit; if ($i == 217) end = 1; else n = $i > 1 && ($i < 208 || $i > 215) }
    } }
    END { exit !end }' || return 1
  # Without err_detect, ffmpeg fills in the missing part of a cut JPEG and exits 0.
  if command -v ffmpeg >/dev/null 2>&1; then
    ffmpeg -v error -xerror -err_detect +crccheck+explode -f image2pipe -c:v "$codec" -i pipe:0 -frames:v 1 -f null -
  else convert -regard-warnings "$kind:-" null:; fi <"$1" >/dev/null 2>&1
}

# evidence <folder> <commit> <platform> <views>: prints the proven package as JSON, or the first defect with exit 1.
evidence() {
  local out what file want path sum
  [[ -f $1/manifest.json && ! -L $1/manifest.json ]] || { echo "the runner left no regular manifest.json"; return 1; }
  # Everything is collected before anything is printed, so a refusal is the only output.
  out="$(jq -rs --arg commit "$2" --arg platform "$3" --argjson views "$4" '
    def refuse: "\(.)\n" | halt_error(1);
    def text: type == "string" and test("\\S") and (test("[\\x00-\\x1f\\x7f]") | not);
    def proof($what):
      if type != "object" then "\($what) is missing" | refuse
      elif .file | (text and (contains("/") | not) and . != "." and . != "..") | not then
        "\($what) names no plain file in the output folder" | refuse
      elif .sha256 | (type == "string" and test("\\A[0-9a-f]{64}\\z")) | not then
        "\($what) has no sha256 in lowercase hex" | refuse
      else "\($what)\t\(.file)\t\(.sha256)" end;
    if length != 1 or (.[0] | type != "object") then "manifest.json is not one JSON object" | refuse else .[0] end
    | if .commit != $commit then "the manifest names the commit \(.commit), not \($commit)" | refuse
      elif .platform != $platform then "the manifest names the platform \(.platform), not \($platform)" | refuse
      elif .checks | type != "array" or any(.[]; type != "object" or (.name | text | not)) then
        "the manifest has no list of named checks" | refuse
      elif any(.checks[]; .name == "launch") | not then "the manifest has no launch check" | refuse
      elif .captures | type != "array" or any(.[]; type != "object") then "the manifest has no list of captures" | refuse
      elif .captures | map(.file) | length != (unique | length) then "two captures name the same file" | refuse
      else . end
    | [(.checks[] | select(.result != "passed") | "the check \(.name) did not pass" | refuse),
       ($views[] as $view | [.captures[] | select(.view == $view)]
         | if length == 1 then .[0] | proof("the capture \($view)")
           else "the view \($view) has \(length) captures, not one" | refuse end),
       (.package | proof("the package"),
         if all(.locator, .launch; text) then {sha256, locator, launch} | tojson
         else "the package has no private location or launch instruction" | refuse end)] | .[]
  ' "$1/manifest.json" 2>&1)" || { echo "$out"; return 1; }
  while IFS=$'\t' read -r what file want; do
    path="$1/$file"
    [[ ! -L $path && -f $path && -s $path ]] || { echo "$what is absent, empty or a link: $file"; return 1; }
    sum="$(sha256sum <"$path")" && [[ ${sum%% *} == "$want" ]] || { echo "$what does not match its sha256: $file"; return 1; }
    [[ $what != "the package" ]] || continue
    image "$path" || { echo "$what is not a complete PNG or JPEG image: $file"; return 1; }
  done <<<"${out%$'\n'*}"
  printf '%s\n' "${out##*$'\n'}"
}

# build <run>: exit 1 is a failed build of a run that goes on; only a refusal pauses it.
build() {
  local head rules left command runner out seat package reason="" code=0
  ready "$1"
  # Held until the result can be recorded, and taken before any check that pauses: a second call must neither
  # overwrite this build nor pause the run on the limit it spent. Closed for git, which may start a daemon.
  exec 8>>"$dir/build.lock" && flock -n 8 || die "another build of $id is still running"
  is .platform || halt "the request did not ask for a build"
  granted build
  proven review 8>&-
  published 8>&-
  head="$(get .verified.head)" rules="$(get .policy)"
  left="$(get --argjson now "$(date +%s)" '.deadline - $now')"
  ((left > 0)) || halt "the deadline passed, the run is expired" # timeout reads 0 as no limit
  mapfile -d '' -t command < <(get -j '.runner[]? + "\u0000"')
  if ! runner="$(trusted "${command[0]:-}" 2>&1)"; then
    put --arg head "$head" --arg why "$runner" '.step = "build" | .build = {head: $head, result: "not run", reason: $why}'
    halt "the build was not run: $runner"
  fi
  out="$(mktemp -d "$dir/build.XXXXXXXX")" && seat="$(stat -c %d:%i -- "$out")" || die "cannot create an output folder in $dir"
  # Failed until proven: an interrupted build leaves no older pass behind and has used its attempt.
  put --arg head "$head" '.step = "build" | .used.build += 1 |
    .build = {head: $head, result: "failed", reason: "no result has been recorded for it"}'
  exec 9>&- # a long build must not hold up other runs or the user's pause
  (umask "$mask" && exec timeout -k 30 "$left" "$runner" "${command[@]:1}" "$head" "$out") </dev/null >&2 8>&- &
  job=$! # global, for the trap
  trap 'kill "$job" 2>/dev/null && wait "$job" || :' EXIT
  trap 'exit 143' HUP INT TERM
  wait "$job" || code=$?
  trap - EXIT HUP INT TERM
  if ((code)); then reason="the runner exited with $code"
  elif [[ -L $out || "$(stat -c %d:%i -- "$out" 2>/dev/null)" != "$seat" ]]; then reason="the runner replaced its output folder"
  elif ! package="$(evidence "$out" "$head" "$(get .platform)" "$(get -c .views)")"; then reason="$package"; fi
  ready "$1"
  exec 8>&- # the run lock is held again; git may start a daemon
  if [[ -n $reason ]]; then
    put --arg why "$reason" '.build.reason = ($why | gsub("\\s+"; " "))'
    die "the build failed: $reason"
  fi
  clean && [[ "$(git rev-parse HEAD)" == "$head" ]] &&
    is --arg head "$head" --arg rules "$rules" '.verified.head == $head and .policy == $rules' ||
    halt "the work tree, the revision or the policy changed during the build"
  published
  # The draft's text now lags behind this result, so the draft needs a new publish grant.
  put --arg head "$head" --argjson package "$package" '
    .build = {head: $head, result: "passed", $package} | del(.verified.draft, .verified.grant)'
  # Last, because a base that moved meanwhile voids the verification but not the build of this head.
  proven review
  line
}
