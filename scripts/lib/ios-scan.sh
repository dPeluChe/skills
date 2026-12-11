# shellcheck shell=bash
# shellcheck disable=SC2154  # globals come from install.sh
# ios-scan: layer 1 of ios-review. Reads tracked Swift, plists, package manifests, Makefiles and
# workflows for the risks the catalog names (skills/ios-review/references/catalog.md), each hit
# with a stable id (rule + file + hash of what matched). Ids in .ios-review/ignore.md are dropped.
# It never builds: every hit is a candidate to confirm. Exit 0 none, 1 hits, 2 not run.

# id<TAB>label<TAB>regex (grep -E)<TAB>unless: skipped when "file:line" also matches
_IOS_RULES=""
IFS= read -r -d '' _IOS_RULES <<'RULES' || true
IOS-04	try? on a save or write (a failed write is dropped silently)	try\?[[:space:]]*(await[[:space:]]+)?[^=]*[.[:space:]](save|write[A-Za-z]*)\(	:[[:space:]]*//|defer|[Cc]ache|[Tt]emp|[Ll]og[A-Z(.]|Log[A-Za-z]*\.swift:|Diagnostic
IOS-13	decode failure falls back to empty (the next save overwrites the user's data)	try\?[[:space:]]*(JSONDecoder|PropertyListDecoder)\(\)\.decode\([^?]*\?\?[[:space:]]*(\[\]|\[:\]|""|nil)	:[[:space:]]*//
RULES

_IOS_SKIP='(^|/)(\.build|DerivedData|Pods|Carthage|checkouts|SourcePackages|vendor)/'
# tests, package manifests, scripts and command-line entry points are not app code
_IOS_TESTS='(^|/)[^/]*(Tests?|Specs?|Mocks?|Fixtures?)/|(Tests?|Spec)\.swift$|(^|/)(Package|main)\.swift$|(^|/)([Ss]cripts|[Tt]ools)/'

# One pass over the app Swift for the rules that need context across lines:
# IOS-01/02 @unchecked Sendable or nonisolated(unsafe) with no comment naming the guard, IOS-03 sleep inside a loop,
# IOS-06 print outside #if DEBUG, IOS-12 costly object built per call inside a View type
# (body or a helper it calls; a stored or static property is built once and is fine).
# shellcheck disable=SC2016  # perl code, not shell
_IOS_PL='
  BEGIN { $safe = qr/\b(lock|locked|mutex|queue|serial|thread|main|confined|guarded|immutable|actor|once|isolat|safe|Sendable)/i;
    $exp = qr/UIImage\(data:|NSImage\(data:|CIContext\(|(?:Date|Number|ISO8601Date|ByteCount|Measurement|DateComponents)Formatter\(\)|JSON(?:De|En)coder\(\)|Data\(contentsOf:/ }
  if ($. == 1) { @if = (); $cmt = ""; $loop = -1; $bd = 0; $view = 0; $depth = 0; $once = -1 }
  $l = $_; chomp $l; $code = $l; $code =~ s{//.*$}{}; $c = ($l =~ m{^\s*(//|\*|/\*)});
  sub out { my ($r, $b) = @_; print "$r\t$ARGV\t$.\t$b\t$l\n" }
  if ($l =~ /^\s*#if\b/) { push @if, ($l =~ /!\s*DEBUG\b/ ? "R" : $l =~ /\bDEBUG\b/ ? "D" : "N") }
  elsif ($l =~ /^\s*#else\b/ && @if) { $if[-1] = $if[-1] eq "D" ? "R" : $if[-1] eq "R" ? "D" : "N" }
  elsif ($l =~ /^\s*#elseif\b/ && @if) { $if[-1] = "N" }
  elsif ($l =~ /^\s*#endif\b/) { pop @if }
  my $dbg = grep { $_ eq "D" } @if;
  if (!$c) {
    out("IOS-06", $1) if !$dbg && $code =~ /(?:^|[^\w.])((?:print|debugPrint|NSLog|dump)\()/;
    my $why = $cmt; $why .= " $1" if $l =~ m{//(.*)$};
    out("IOS-01", "unchecked-sendable") if $code =~ /\@unchecked\s+Sendable/ && $why !~ $safe;
    out("IOS-02", "nonisolated(unsafe)") if $code =~ /nonisolated\(unsafe\)/ && $why !~ $safe;
    my $open = () = $code =~ /\{/g; my $close = () = $code =~ /\}/g;
    $loop = $bd if $loop < 0 && $code =~ /^\s*(?:\}\s*)?(?:while\b|repeat\s*\{)/;
    out("IOS-03", $1) if $loop >= 0 && $code =~ /(Task\.sleep|(?<![\w.])u?sleep\()/ && $code !~ /\bfunc\b/;
    $bd += $open - $close; $loop = -1 if $loop >= 0 && $bd <= $loop && $code !~ /^\s*\}\s*while\b/;
    if (!$view && $code =~ /\bstruct\s+\w+[^{]*:[^{]*\bView\b[^{]*\{/) { $view = 1; $depth = 0 }
    if ($view) {
      $once = $depth if $once < 0 && ($code =~ /\b(?:static|lazy)\b[^=]*=\s*\{/ || ($depth == 1 && $code =~ /\b(?:let|var)\b[^=]*=\s*\{/));
      out("IOS-12", $1) if $depth >= 2 && $once < 0 && $code =~ /($exp)/ && $code !~ /\b(?:static|lazy)\b/;
      $depth += () = $code =~ /\{/g; $depth -= () = $code =~ /\}/g; $view = 0 if $depth <= 0;
      $once = -1 if $once >= 0 && $depth <= $once;
    }
  }
  $cmt = $c ? "$cmt $l" : $l =~ /^\s*@/ ? $cmt : "";
  close ARGV if eof;
'

# required-reason API families: category<TAB>regex over app Swift
_IOS_REASONS='UserDefaults	UserDefaults|@AppStorage
FileTimestamp	(creation|contentModification|contentAccess|attributeModification)DateKey|FileAttributeKey\.(creation|modification)Date|\[\.(creation|modification)Date\]
SystemBootTime	systemUptime|mach_absolute_time\(
DiskSpace	volumeAvailableCapacity|systemFreeSize|\.systemSize\b|statfs\(
ActiveKeyboards	activeInputModes'

# background mode<TAB>API that uses it: a mode no code uses is an App Review rejection
_IOS_BGMODES='audio	AVAudioSession|AVAudioEngine|AVAudioRecorder|AVPlayer
location	CLLocationManager
fetch	BGAppRefreshTask|BGTaskScheduler|performFetchWithCompletionHandler
processing	BGProcessingTask|BGTaskScheduler'

run_ios_scan() { # [--since <report.md>] [path]
  local target="." since="" root
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --since) _need_val ios-scan "$@" || return 2; since="$2"; shift 2 ;;
      -?*) echo "x ios-scan: unknown flag: $1 (usage: flowkit ios-scan [--since <report.md>] [path])" >&2; return 2 ;;
      *) target="$1"; shift ;;
    esac
  done
  if [[ -n "$since" ]]; then
    [[ "$since" == /* ]] || since="$PWD/$since"
    [[ -f "$since" ]] || { echo "x ios-scan: --since report not found: $since" >&2; return 2; }
  fi
  root="$(git -C "$target" rev-parse --show-toplevel 2>/dev/null)" \
    || { echo "x ios-scan: not a git repo: $target" >&2; return 2; }
  cd "$root" || return 2
  local -a all=() app=() cfg=()
  local f
  while IFS= read -r f; do
    [[ -f "$f" ]] || continue
    all+=("$f"); [[ "$f" =~ $_IOS_TESTS ]] || app+=("$f")
  done < <(git -c core.quotePath=false ls-files -- '*.swift' 2>/dev/null | grep -vE "$_IOS_SKIP" || true)
  if [[ ${#all[@]} -eq 0 ]]; then echo "-- ios-scan: no Swift sources"; return 2; fi
  while IFS= read -r f; do [[ -f "$f" ]] && cfg+=("$f"); done < <(git -c core.quotePath=false ls-files -- \
    'Makefile' '*/Makefile' '*.mk' '.github/workflows/*.yml' '.github/workflows/*.yaml' 'scripts/*.sh' 'ci_scripts/*.sh' 2>/dev/null)
  echo "-- ios-scan ($root, ${#app[@]} app Swift files, $(( ${#all[@]} - ${#app[@]} )) test files skipped)"

  local ignore=".ios-review/ignore.md" ign="" ignored=0 hits=0 cats=" " seen=$'\n' keys=$'\n' marks=""
  [[ -f "$ignore" ]] && ign="$(cat "$ignore")"
  _ios_emit() { # $1 rule, $2 file, $3 line, $4 label, $5 text shown, $6 id basis (default $5)
    local basis="${6:-$5}" k=1 fid key
    basis="${basis//[[:space:]]/}"; key="$1|$2|$basis"
    while [[ "$keys" == *$'\n'"$key#$k"$'\n'* ]]; do k=$((k + 1)); done
    keys+="$key#$k"$'\n'
    if (( k == 1 )); then fid="$1-$(_ui_hash "$2|$basis")"; else fid="$1-$(_ui_hash "$2|$basis|$k")"; fi
    [[ "$seen" == *$'\n'"$fid"$'\n'* ]] && return 0; seen+="$fid"$'\n'
    if [[ -n "$ign" && "$ign" == *"$fid"* ]]; then
      ignored=$((ignored + 1)); [[ -n "$since" ]] && marks+="$fid"$'\t'"$2"$'\tignored\n'
      return 0
    fi
    [[ -n "$since" ]] && marks+="$fid"$'\t'"$2"$'\topen\n'
    local t="${5#"${5%%[![:space:]]*}"}"
    printf '  %-15s %-44s %s | %s\n' "$fid" "$2${3:+:$3}" "$4" "${t:0:90}"
    hits=$((hits + 1)); [[ "$cats" == *" $1 "* ]] || cats+="$1 "
  }
  local id label re unless ln text out grc broke="" basis rule
  if (( ${#app[@]} > 0 )); then
    while IFS=$'\t' read -r id label re unless; do
      [[ -z "$id" ]] && continue
      grc=0; out="$(_ui_batch grep -nEH -- "$re" :: "${app[@]}")" || grc=$?
      (( grc > 1 )) && { broke+=" $id"; continue; }
      while IFS=: read -r f ln text; do
        [[ -z "$f" ]] && continue
        [[ -n "$unless" && "$f:$text" =~ $unless ]] && continue
        _ios_emit "$id" "$f" "$ln" "$label" "$text" "$(grep -oE -m1 -- "$re" <<<"$text" | head -1)"
      done <<<"$out"
    done <<<"$_IOS_RULES"

    local -a labels=("" "@unchecked Sendable with no comment naming what keeps it safe" "nonisolated(unsafe) with no comment naming what keeps it safe" "sleep inside a loop (polling instead of awaiting the event)"
      "" "" "print in a release build (use Logger with privacy levels)" "" "" "" "" "" "costly object built per call inside a View (body or a helper it calls runs on every render)")
    while IFS=$'\t' read -r rule f ln basis text; do
      [[ -z "$rule" ]] && continue
      _ios_emit "$rule" "$f" "$ln" "${labels[10#${rule#IOS-}]}" "$text" "$basis"
    done < <(_ui_batch perl -ne "$_IOS_PL" :: "${app[@]}" 2>/dev/null || true)

    # IOS-05: a store moved or deleted without its -wal/-shm siblings leaves a half database behind
    while IFS= read -r f; do
      grep -qE -- '-wal|-shm|"wal"|"shm"' "$f" && continue
      ln="$(grep -m1 -nE '(moveItem|removeItem|replaceItem)[^)]*([Ss]tore|sqlite)' "$f" || grep -m1 -nE 'moveItem|removeItem|replaceItem' "$f" || true)"
      ln="${ln%%:*}"
      _ios_emit IOS-05 "$f" "$ln" "store moved or deleted without its -wal/-shm files" \
        "$(sed -n "${ln}p" "$f")" "store-sidecars"
    done < <(_ui_batch grep -lE 'ModelContainer|NSPersistentStore|\.sqlite|\.store"|SQLite' :: "${app[@]}" 2>/dev/null \
      | while IFS= read -r f; do grep -lE 'moveItem|removeItem|replaceItem' "$f"; done || true)
  fi

  # IOS-07: a required-reason API with no matching declaration in any PrivacyInfo.xcprivacy
  local -a manifests=()
  while IFS= read -r f; do manifests+=("$f"); done < <(git -c core.quotePath=false ls-files -- '*PrivacyInfo.xcprivacy' 2>/dev/null)
  local is_app=0 cat used
  git -c core.quotePath=false ls-files -- '*Info.plist' 'project.yml' '*/project.yml' '*.xcodeproj/project.pbxproj' 2>/dev/null \
    | grep -vE "$_IOS_TESTS" | grep -q . && is_app=1
  if (( is_app && ${#manifests[@]} == 0 && ${#app[@]} > 0 )); then
    _ios_emit IOS-07 "(project)" "" "no PrivacyInfo.xcprivacy" "an app target with no privacy manifest (App Store requires one)" no-manifest
  elif (( ${#manifests[@]} > 0 && ${#app[@]} > 0 )); then
    while IFS=$'\t' read -r cat re; do
      used="$(_ui_batch grep -nE -m1 -- "$re" :: "${app[@]}" 2>/dev/null | head -1 || true)"
      [[ -z "$used" ]] && continue
      cat "${manifests[@]}" | grep -q "NSPrivacyAccessedAPICategory$cat" && continue
      f="${used%%:*}"; ln="${used#*:}"; ln="${ln%%:*}"
      _ios_emit IOS-07 "$f" "$ln" "required-reason API not declared in PrivacyInfo.xcprivacy ($cat)" "${used#*:*:}" "reason-$cat"
    done <<<"$_IOS_REASONS"
  fi

  # IOS-08 remote packages with no tracked Package.resolved, IOS-09 a dependency pinned to a branch
  local resolved
  resolved="$(git -c core.quotePath=false ls-files -- '*Package.resolved' 2>/dev/null)"
  while IFS= read -r f; do
    [[ -f "$f" ]] || continue
    case "$f" in
      *Package.swift)
        grep -qE '\.package\([^)]*url:' "$f" || grep -qE '^[[:space:]]*url:' "$f" || continue
        [[ $'\n'"$resolved"$'\n' == *$'\n'"$(dirname "$f" | sed 's#^\.$##; s#..*#&/#')Package.resolved"$'\n'* ]] && continue ;;
      *) grep -qE '^[[:space:]]+url:[[:space:]]*["'\'']?https?:|XCRemoteSwiftPackageReference' "$f" || continue
         grep -qE 'xcshareddata/swiftpm/Package\.resolved$' <<<"$resolved" && continue ;;
    esac
    _ios_emit IOS-08 "$f" "" "remote packages with no tracked Package.resolved" \
      "each build resolves its own versions (not reproducible); commit the resolved file" "unresolved"
  done < <(git -c core.quotePath=false ls-files -- 'Package.swift' '*/Package.swift' 'project.yml' '*/project.yml' '*.xcodeproj/project.pbxproj' 2>/dev/null)
  while IFS=: read -r f ln text; do
    [[ -z "$f" ]] && continue
    _ios_emit IOS-09 "$f" "$ln" "dependency pinned to a branch (moves under you)" "$text" "$(tr -d '[:space:]' <<<"$text")"
  done < <(git -c core.quotePath=false ls-files -z -- 'Package.swift' '*/Package.swift' 'project.yml' '*/project.yml' '*.xcodeproj/project.pbxproj' 2>/dev/null \
    | xargs -0 grep -nHE '\.package\([^)]*branch:|^[[:space:]]+branch:[[:space:]]*["'\'']?[A-Za-z]|kind = branch;' 2>/dev/null || true)

  # IOS-10: a simulator chosen by name or by the first match differs per machine and runner
  local simf=$'\n'
  if (( ${#cfg[@]} > 0 )); then
    while IFS=: read -r f ln text; do
      [[ -z "$f" || "$text" =~ (OS=|id=|^[[:space:]]*#) || "$simf" == *$'\n'"$f"$'\n'* ]] && continue
      simf+="$f"$'\n'
      _ios_emit IOS-10 "$f" "$ln" "simulator picked by name or first match (not pinned by UDID and OS)" "$text" simulator
    done < <(grep -nHE 'platform=iOS Simulator,name=|simctl list[^|]*\|[^|]*grep -m ?1' -- "${cfg[@]}" 2>/dev/null || true)
  fi

  # IOS-11: a background mode declared with no code that uses it
  local mode api decl
  decl="$(git -c core.quotePath=false ls-files -z -- '*Info.plist' 'project.yml' '*/project.yml' 2>/dev/null \
    | xargs -0 grep -A8 -HE 'UIBackgroundModes' 2>/dev/null || true)"
  if [[ -n "$decl" && ${#app[@]} -gt 0 ]]; then
    while IFS=$'\t' read -r mode api; do
      grep -qE "[\">[:space:]-]${mode}[\"<[:space:],]|\\[${mode}[],]" <<<"$decl" || continue
      _ui_batch grep -qE -- "$api" :: "${app[@]}" 2>/dev/null && continue
      f="$(grep -m1 -E "UIBackgroundModes" <<<"$decl" | cut -d: -f1)"
      _ios_emit IOS-11 "$f" "" "background mode '$mode' declared but no code uses it" "UIBackgroundModes lists $mode; no $api in app code" "bg-$mode"
    done <<<"$_IOS_BGMODES"
  fi

  [[ -f docs/CONVENTIONS.md ]] && echo "   conventions: docs/CONVENTIONS.md (the skill checks its rules by hand)"
  echo "   not built: ios-scan reads source only; build, tests and device runs need Xcode on a Mac"
  (( ignored > 0 )) && echo "   ignored: $ignored finding(s) listed in $ignore"
  [[ -n "$since" ]] && _ui_since "$since" "$marks" IOS "J-|D-" "$ignore"
  if [[ -n "$broke" ]]; then
    echo "x ios-scan: not run for rule(s)$broke (grep failed, see above); $hits candidate(s) from the rest"
    return 2
  fi
  if (( hits == 0 )); then echo "ok ios-scan: no candidates"; return 0; fi
  echo "x ios-scan: $hits candidate(s) in $(wc -w <<<"$cats" | tr -d ' ') rule(s); confirm each before reporting"
  return 1
}
