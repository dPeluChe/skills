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
# IOS-05 a store moved or deleted with no -wal/-shm anywhere in the file, IOS-06 print outside #if DEBUG,
# IOS-12 costly object built per call inside a View type (body or a helper it calls; a stored or static property is built once).
# shellcheck disable=SC2016  # perl code, not shell
_IOS_PL='
  BEGIN { $safe = qr/\b(lock|locked|mutex|queue|serial|thread|main|confined|guarded|immutable|actor|once|isolat|safe|Sendable)/i;
    $exp = qr/UIImage\(data:|NSImage\(data:|CIContext\(|(?:Date|Number|ISO8601Date|ByteCount|Measurement|DateComponents)Formatter\(\)|JSON(?:De|En)coder\(\)|Data\(contentsOf:/;
    %L = ("IOS-01", q{@unchecked Sendable with no comment naming what keeps it safe},
      "IOS-02", q{nonisolated(unsafe) with no comment naming what keeps it safe},
      "IOS-03", q{sleep inside a loop (polling instead of awaiting the event)},
      "IOS-05", q{store moved or deleted without its -wal/-shm files},
      "IOS-06", q{print in a release build (use Logger with privacy levels)},
      "IOS-12", q{costly object built per call inside a View (body or a helper it calls runs on every render)}) }
  sub out { my ($r, $b, $n, $t) = @_; print "$r\t$ARGV\t", $n // $., "\t$L{$r}\t$b\t", $t // $l, "\n" }
  sub kind { $_[0] =~ /!\s*DEBUG\b/ ? "R" : $_[0] =~ /\bDEBUG\b/ ? "D" : "N" }
  if ($. == 1) { @if = (); $cmt = ""; $loop = -1; $bd = 0; $view = 0; $depth = 0; $once = -1; $st = 0; $wal = 0; $mv = 0; $mvt = ""; $mvs = 0 }
  $l = $_; chomp $l; $c = ($l =~ m{^\s*(//|\*|/\*)});
  ($code, $tail) = $l =~ m{^((?:[^"/]++|"(?:[^"\\]++|\\.)*+"|/(?!/))*+)//(.*)$} ? ($1, $2) : ($l, "");
  $st = 1 if $l =~ /ModelContainer|NSPersistentStore|\.sqlite|\.store"|SQLite/;
  $wal = 1 if $l =~ /-wal|-shm|"wal"|"shm"/;
  if ($l =~ /moveItem|removeItem|replaceItem/) {
    my $s = $l =~ /(?:moveItem|removeItem|replaceItem)[^)]*(?:[Ss]tore|sqlite)/ ? 1 : 0;
    ($mv, $mvt, $mvs) = ($., $l, $s) if !$mv || ($s && !$mvs);
  }
  if ($l =~ /^\s*#if\b/) { push @if, kind($l) }
  elsif ($l =~ /^\s*#else\b/ && @if) { $if[-1] = $if[-1] eq "D" ? "R" : $if[-1] eq "R" ? "D" : "N" }
  elsif ($l =~ /^\s*#elseif\b/ && @if) { $if[-1] = kind($l) }
  elsif ($l =~ /^\s*#endif\b/) { pop @if }
  my $dbg = grep { $_ eq "D" } @if;
  if (!$c) {
    out("IOS-06", $1) if !$dbg && $code =~ /(?:^|[^\w.])((?:print|debugPrint|NSLog|dump)\()/;
    my $why = $cmt; $why .= " $tail" if $tail ne "";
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
  if (eof) { out("IOS-05", "store-sidecars", $mv, $mvt) if $st && $mv && !$wal; close ARGV }
'

# required-reason API families: category<TAB>regex over app Swift
_IOS_REASONS='UserDefaults	UserDefaults|@AppStorage
FileTimestamp	(creation|contentModification|contentAccess|attributeModification)DateKey|FileAttributeKey\.(creation|modification)Date|\[\.(creation|modification)Date\]
SystemBootTime	systemUptime|mach_absolute_time\(
DiskSpace	volumeAvailableCapacity|systemFreeSize|\.systemSize([^[:alnum:]_]|$)|statfs\(
ActiveKeyboards	activeInputModes'

# background mode<TAB>API that uses it: a mode no code uses is an App Review rejection
_IOS_BGMODES='audio	AVAudioSession|AVAudioEngine|AVAudioRecorder|AVPlayer
location	CLLocationManager
fetch	BGAppRefreshTask|BGTaskScheduler|performFetchWithCompletionHandler
processing	BGProcessingTask|BGTaskScheduler'

# shellcheck disable=SC2034  # is_ios, xver, xcs, lproj are read by ios-scan-checks.sh
run_ios_scan() { # [--since <report.md>] [path]
  local since="" root="" prefix=""
  _scan_args ios-scan "$@" || return 2
  # one listing of the tracked files under [path], sorted into what each rule reads
  local -a all=() app=() cfg=() manifests=() pkgs=() plists=() xcs=() lproj=()
  local f resolved=$'\n' is_app=0 is_ios=0 xver=""
  while IFS= read -r f; do
    [[ -f "$f" && ! "$f" =~ $_IOS_SKIP ]] || continue
    case "$f" in
      Package.swift|*/Package.swift) all+=("$f"); pkgs+=("$f") ;;
      *.swift) all+=("$f"); [[ "$f" =~ $_IOS_TESTS ]] || app+=("$f") ;;
      Makefile|*/Makefile|*.mk|.github/workflows/*.yml|.github/workflows/*.yaml|scripts/*.sh|ci_scripts/*.sh) cfg+=("$f") ;;
      *PrivacyInfo.xcprivacy) manifests+=("$f") ;;
      *.xcstrings) [[ "$f" =~ $_IOS_TESTS ]] || xcs+=("$f") ;;
      *.lproj/*.strings|*.lproj/*.stringsdict) [[ "$f" =~ $_IOS_TESTS ]] || lproj+=("$f") ;;
      .xcode-version) xver="$f" ;;
      *Package.resolved) resolved+="$f"$'\n' ;;
      *Info.plist) [[ "$f" =~ $_IOS_TESTS ]] || { is_app=1; plists+=("$f"); } ;;
      project.yml|*/project.yml) pkgs+=("$f"); [[ "$f" =~ $_IOS_TESTS ]] || { is_app=1; plists+=("$f"); } ;;
      *.xcodeproj/project.pbxproj) pkgs+=("$f"); [[ "$f" =~ $_IOS_TESTS ]] || is_app=1 ;;
    esac
  done < <(git -c core.quotePath=false ls-files -- ${prefix:+"$prefix"} 2>/dev/null)
  if [[ ${#all[@]} -eq 0 ]]; then echo "-- ios-scan: no Swift sources"; return 2; fi
  # iOS (not macOS only): Dynamic Type rules apply
  if grep -qE 'platform:[[:space:]]*iOS|SDKROOT = iphoneos|\.iOS\(|^[[:space:]]+iOS:[[:space:]]*["'\'']?[0-9]|LSRequiresIPhoneOS|UIApplicationSceneManifest|UILaunchScreen' \
    -- ${pkgs[@]+"${pkgs[@]}"} ${plists[@]+"${plists[@]}"} /dev/null 2>/dev/null; then is_ios=1; fi
  echo "-- ios-scan ($root, ${#app[@]} app Swift files, $(( ${#all[@]} - ${#app[@]} )) test files skipped)"

  # shellcheck disable=SC2034  # _scan_emit (ui-scan.sh) reads and updates these
  {
    local ignore=".ios-review/ignore.md" ign="" ignored=0 hits=0 cats=" " seen=$'\n' keys=$'\n' marks=""
    local fmt='  %-15s %-44s %s | %s\n'
    if [[ -f "$ignore" ]]; then ign="$(cat "$ignore")"; fi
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
        basis=""; [[ "$text" =~ $re ]] && basis="${BASH_REMATCH[0]}"
        _scan_emit "$id" "$f" "$ln" "$label" "$text" "$basis"
      done <<<"$out"
    done <<<"$_IOS_RULES"

    grc=0; out="$(_ui_batch perl -ne "$_IOS_PL" :: "${app[@]}")" || grc=$?
    if (( grc > 0 )); then
      broke+=" IOS-01 IOS-02 IOS-03 IOS-05 IOS-06 IOS-12"
    else
      while IFS=$'\t' read -r rule f ln label basis text; do
        [[ -z "$rule" ]] && continue
        _scan_emit "$rule" "$f" "$ln" "$label" "$text" "$basis"
      done <<<"$out"
    fi
  fi

  # IOS-07 a required-reason API no PrivacyInfo.xcprivacy declares, IOS-11 a background mode no
  # code uses: one grep over the app Swift for both tables
  local -a kinds=() kre=() khit=() modes=() mre=() mused=()
  local kind mode api i all_re="" decl mtext
  while IFS=$'\t' read -r kind re; do kinds+=("$kind"); kre+=("$re"); khit+=(""); all_re+="|$re"; done <<<"$_IOS_REASONS"
  while IFS=$'\t' read -r mode api; do modes+=("$mode"); mre+=("$api"); mused+=(0); all_re+="|$api"; done <<<"$_IOS_BGMODES"
  if (( is_app && ${#manifests[@]} == 0 && ${#app[@]} > 0 )); then
    _scan_emit IOS-07 "(project)" "" "no PrivacyInfo.xcprivacy" "an app target with no privacy manifest (App Store requires one)" no-manifest
  fi
  if (( ${#app[@]} > 0 && ${#manifests[@]} + ${#plists[@]} > 0 )); then
    while IFS=: read -r f ln text; do
      [[ -z "$f" ]] && continue
      for i in "${!kre[@]}"; do [[ -z "${khit[i]}" && "$text" =~ ${kre[i]} ]] && khit[i]="$f:$ln:$text"; done
      for i in "${!mre[@]}"; do [[ "$text" =~ ${mre[i]} ]] && mused[i]=1; done
    done < <(_ui_batch grep -nHE -- "${all_re#|}" :: "${app[@]}" 2>/dev/null || true)
    if (( ${#manifests[@]} > 0 )); then
      mtext="$(cat -- "${manifests[@]}")"
      for i in "${!kinds[@]}"; do
        [[ -z "${khit[i]}" || "$mtext" == *"NSPrivacyAccessedAPICategory${kinds[i]}"* ]] && continue
        f="${khit[i]%%:*}"; ln="${khit[i]#*:}"; ln="${ln%%:*}"
        _scan_emit IOS-07 "$f" "$ln" "required-reason API not declared in PrivacyInfo.xcprivacy (${kinds[i]})" \
          "${khit[i]#*:*:}" "reason-${kinds[i]}"
      done
    fi
    for f in ${plists[@]+"${plists[@]}"}; do
      decl="$(grep -A8 -E 'UIBackgroundModes' -- "$f" 2>/dev/null || true)"
      [[ -z "$decl" ]] && continue
      for i in "${!modes[@]}"; do
        mode="${modes[i]}"
        (( mused[i] )) && continue
        grep -qE "[\">[:space:]-]${mode}[\"<[:space:],]|\\[${mode}[],]" <<<"$decl" || continue
        _scan_emit IOS-11 "$f" "" "background mode '$mode' declared but no code uses it" \
          "UIBackgroundModes lists $mode; no ${mre[i]} in app code" "bg-$mode"
      done
    done
  fi

  # IOS-08 remote packages with no tracked Package.resolved, IOS-09 a dependency pinned to a branch
  local xres=0
  [[ "$resolved" == *$'\n'*xcshareddata/swiftpm/Package.resolved$'\n'* ]] && xres=1
  for f in ${pkgs[@]+"${pkgs[@]}"}; do
    case "$f" in
      *Package.swift)
        grep -qE '\.package\([^)]*url:|^[[:space:]]*url:' -- "$f" || continue
        [[ "$resolved" == *$'\n'"${f%Package.swift}Package.resolved"$'\n'* ]] && continue ;;
      *) (( xres )) && continue
         grep -qE '^[[:space:]]+url:[[:space:]]*["'\'']?https?:|XCRemoteSwiftPackageReference' -- "$f" || continue ;;
    esac
    _scan_emit IOS-08 "$f" "" "remote packages with no tracked Package.resolved" \
      "each build resolves its own versions (not reproducible); commit the resolved file" "unresolved"
  done
  if (( ${#pkgs[@]} > 0 )); then
    while IFS=: read -r f ln text; do
      [[ -z "$f" ]] && continue
      _scan_emit IOS-09 "$f" "$ln" "dependency pinned to a branch (moves under you)" "$text"
    done < <(grep -nHE -- '\.package\([^)]*branch:|^[[:space:]]+branch:[[:space:]]*["'\'']?[A-Za-z]|kind = branch;' "${pkgs[@]}" 2>/dev/null || true)
  fi

  # IOS-10: a simulator chosen by name or by the first match differs per machine and runner
  local simf=$'\n'
  if (( ${#cfg[@]} > 0 )); then
    while IFS=: read -r f ln text; do
      [[ -z "$f" || "$text" =~ (OS=|id=|^[[:space:]]*#) || "$simf" == *$'\n'"$f"$'\n'* ]] && continue
      simf+="$f"$'\n'
      _scan_emit IOS-10 "$f" "$ln" "simulator picked by name or first match (not pinned by UDID and OS)" "$text" simulator
    done < <(grep -nHE 'platform=iOS Simulator,name=|simctl list[^|]*\|[^|]*grep -m ?1' -- "${cfg[@]}" 2>/dev/null || true)
  fi

  _ios_a11y_l10n
  _ios_ci_tests

  [[ -f docs/CONVENTIONS.md ]] && echo "   conventions: docs/CONVENTIONS.md (the skill checks its rules by hand)"
  echo "   not built: ios-scan reads source only; build, tests and device runs need Xcode on a Mac"
  (( ignored > 0 )) && echo "   ignored: $ignored finding(s) listed in $ignore"
  [[ -n "$since" ]] && _ui_since "$since" "$marks" IOS "J-|D-" "$ignore"
  if [[ -n "$broke" ]]; then
    echo "x ios-scan: not run for rule(s)$broke (grep or perl failed, see above); $hits candidate(s) from the rest"
    return 2
  fi
  if (( hits == 0 )); then echo "ok ios-scan: no candidates"; return 0; fi
  echo "x ios-scan: $hits candidate(s) in $(wc -w <<<"$cats" | tr -d ' ') rule(s); confirm each before reporting"
  return 1
}
