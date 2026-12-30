# shellcheck shell=bash
# shellcheck disable=SC2154,SC2153  # globals come from install.sh and ios-checks.sh
# ios-scan: layer 1 of ios-review. Reads tracked Swift, plists, package manifests, Makefiles and
# workflows for the risks the catalog names (skills/ios-review/references/catalog.md), each hit
# with a stable id (rule + file + hash of what matched). Ids in .ios-review/ignore.md are dropped.
# It never builds: every hit is a candidate to confirm. Exit 0 none, 1 hits, 2 not run.

_IOS_SKIP='(^|/)(\.build|DerivedData|Pods|Carthage|checkouts|SourcePackages|vendor)/'
# tests, package manifests, scripts and command-line entry points are not app code
_IOS_TESTS='(^|/)[^/]*(Tests?|Specs?|Mocks?|Fixtures?)/|(Tests?|Spec)\.swift$|(^|/)(Package|main)\.swift$|(^|/)([Ss]cripts|[Tt]ools)/'

# One pass over the app Swift for the rules that need context across lines:
# IOS-01/02 @unchecked Sendable or nonisolated(unsafe) with no comment naming the guard, IOS-03 sleep inside a loop,
# IOS-05 a store moved or deleted with no -wal/-shm anywhere in the file, IOS-06 print outside #if DEBUG,
# IOS-12 costly object or file read in the render path of a View (ios-checks.sh),
# IOS-14 a Text with a fixed point size on iOS (IOS_IS_IOS=1; AppKit files are macOS),
# IOS-04 try? on a write (also a file opened for writing over two lines; a plain write in a resume-data func skipped),
# IOS-13 a try? decode that falls back to empty: `?? []` on the line, or a guard's else returning it.
# shellcheck disable=SC2016  # perl code, not shell
_IOS_PL="$_IOS_LINE_PL$_IOS_VIEW_PL"'
  BEGIN { $safe = qr/\b(lock|locked|mutex|queue|serial|thread|main|confined|guarded|immutable|actor|once|isolat|safe|Sendable)/i;
    $wr = qr/try\?\s*(?:await\s+)?[^=]*[.\s](?:save|write[A-Za-z]*)\(/;
    $wun = qr/defer|[Cc]ache|[Tt]emp|[Ll]og[A-Z(.]|Log[A-Za-z]*\.swift:|Diagnostic/;
    $rsm = qr/[Rr]esumeData|\.resume\b|Resume\b/;
    $wopen = qr/try\?\s*(?:await\s+)?(AVAudioFile|FileHandle)\(\s*(?:(forWriting(?:To)?|forUpdating)\s*:)?/;
    $dec = qr/try\?\s*(?:JSONDecoder|PropertyListDecoder)\(\)\.decode\([^?]*\?\?\s*(?:\[\]|\[:\]|""|nil)/;
    $empty = qr/^\s*return\s+(?:\[\]|\[:\]|""|\.init\(\)|[\w.]*\w\(\))\s*(?:\}|$)/;
    %L = ("IOS-04", q{try? on a save or write (a failed write is dropped silently)},
      "IOS-13", qq{decode failure falls back to empty (the next save overwrites the user\x27s data)},
      "IOS-01", q{@unchecked Sendable with no comment naming what keeps it safe},
      "IOS-02", q{nonisolated(unsafe) with no comment naming what keeps it safe},
      "IOS-03", q{sleep inside a loop (polling instead of awaiting the event)},
      "IOS-05", q{store moved or deleted without its -wal/-shm files},
      "IOS-06", q{print in a release build (use Logger with privacy levels)},
      "IOS-12", q{costly object or file read in a View render (body or a helper it calls runs on every render)},
      "IOS-14", q{Text with a fixed point size (ignores Dynamic Type)}) }
  sub out { my ($r, $b, $n, $t) = @_; print "$r\t$ARGV\t", $n // $., "\t$L{$r}\t$b\t", $t // $l, "\n" }
  if ($. == 1) { @if = (); $cmt = ""; $loop = -1; $bd = 0; view_reset(); $st = 0; $wal = 0; $mv = 0; $mvt = ""; $mvs = 0; $prev = ""; $mac = 0; $fn = ""; $fnd = -1; $pw = undef; $g = 0; $gd = undef; $ge = 0 }
  $mac = 1 if /^\s*import\s+AppKit\b/;
  $l = $_; chomp $l; $c = ($l =~ m{^\s*(//|\*|/\*)});
  ($code, $tail) = code($l);
  $st = 1 if $l =~ /ModelContainer|NSPersistentStore|\.sqlite|\.store"|SQLite/;
  $wal = 1 if $l =~ /-wal|-shm|"wal"|"shm"/;
  if ($l =~ /moveItem|removeItem|replaceItem/) {
    my $s = $l =~ /(?:moveItem|removeItem|replaceItem)[^)]*(?:[Ss]tore|sqlite)/ ? 1 : 0;
    ($mv, $mvt, $mvs) = ($., $l, $s) if !$mv || ($s && !$mvs);
  }
  my $dbg = dbg($l);
  if (!$c) {
    out("IOS-14", "fixed-font") if $ENV{IOS_IS_IOS} && !$mac && !$dbg && $code =~ /\.font\(\.system\(size:\s*\d+(?:\.\d+)?\s*[,)]/
      && $code !~ /relativeTo/ && ($code =~ /\bText\(/ || $prev =~ /^\s*Text\(/);
    $prev = $code if $code =~ /\S/;
    # a new declaration ends any guard or two-line open left pending
    if ($code =~ /^\s*(?:[\w@()]+\s+)*(?:func\s|init[?!]?\s*[(<]|deinit\b)/) { $g = 0; $gd = undef; $ge = 0; $pw = undef; $fn = "" }
    ($fn, $fnd) = ($1, $bd) if $code =~ /\bfunc\s+(\w+)/;
    # resume data is best-effort download state; resuming a recording or a flow writes user data
    my $wok = "$ARGV:$l" !~ $wun;
    out("IOS-04", $1) if $wok && "$fn $l" !~ $rsm && $code =~ /($wr)/;
    out("IOS-13", $1) if $l =~ /($dec)/;
    if ($pw && $code =~ /\S/) {
      out("IOS-04", "$$pw[2](forWriting", @$pw[0, 1]) if $code =~ /^\s*(?:forWriting(?:To)?|forUpdating)\s*:/ && "$ARGV:$l" !~ $wun;
      $pw = undef;
    }
    if ($code =~ /^\s*guard\b/) { $g = 1; $gd = undef }
    if ($wok && !$g && $code !~ /\bif\s+(?:let|var)\b/ && $code =~ $wopen) {
      if ($2) { out("IOS-04", "$1(forWriting") } elsif ($code =~ /\(\s*$/) { $pw = [$., $l, $1] }
    }
    if ($ge && $code =~ /\S/ && $code !~ /^\s*\{\s*$/) {
      (my $r = $code) =~ s/^\s*\{//; out("IOS-13", "guard-decode-empty", @$gd) if $r =~ $empty; $ge = 0; $gd = undef;
    }
    if ($g) {
      $gd //= [$., $l] if $code =~ /try\?\s*(?:JSONDecoder|PropertyListDecoder)\(\)\.decode\(/;
      if ($code =~ /\belse\s*(?:\{(.*))?$/) {
        my $rest = $1 // ""; $g = 0;
        if ($gd && $rest =~ /\S/) { out("IOS-13", "guard-decode-empty", @$gd) if $rest =~ $empty; $gd = undef }
        elsif ($gd) { $ge = 1 }
      }
    }
    out("IOS-06", $1) if !$dbg && $code =~ /(?:^|[^\w.])((?:print|debugPrint|NSLog|dump)\()/;
    my $why = $cmt; $why .= " $tail" if $tail ne "";
    out("IOS-01", "unchecked-sendable") if $code =~ /\@unchecked\s+Sendable/ && $why !~ $safe;
    out("IOS-02", "nonisolated(unsafe)") if $code =~ /nonisolated\(unsafe\)/ && $why !~ $safe;
    my $open = () = $code =~ /\{/g; my $close = () = $code =~ /\}/g;
    $loop = $bd if $loop < 0 && $code =~ /^\s*(?:\}\s*)?(?:while\b|repeat\s*\{)/;
    out("IOS-03", $1) if $loop >= 0 && $code =~ /(Task\.sleep|(?<![\w.])u?sleep\()/ && $code !~ /\bfunc\b/;
    $bd += $open - $close; $fn = "" if $fn ne "" && $close && $bd <= $fnd;
    $loop = -1 if $loop >= 0 && $bd <= $loop && $code !~ /^\s*\}\s*while\b/;
    view($code, $l);
  }
  $cmt = $c ? "$cmt $l" : $l =~ /^\s*@/ ? $cmt : "";
  if (eof) { view_end(); out("IOS-05", "store-sidecars", $mv, $mvt) if $st && $mv && !$wal; close ARGV }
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

# IOS-15: animations in an app where nothing reads Reduce Motion
_IOS_ANIM='withAnimation|\.animation\(|\.transition\(|matchedGeometryEffect|\.symbolEffect\(|phaseAnimator|keyframeAnimator'
_IOS_REDUCE='accessibilityReduceMotion|isReduceMotionEnabled|reduceMotion'

# rules over Makefiles, scripts and workflows (comment lines skipped):
# id<TAB>label<TAB>regex<TAB>unless (- none)<TAB>id basis (- the line; a fixed one: once per file,
# showing the first line that matches the prefer column, else the first hit)<TAB>prefer (- none)
_IOS_BUILDS='xcodebuild|swift[[:space:]]+(build|test)|make[[:space:]]+(test|build|ci)|fastlane'
_IOS_CFG_RULES=""
IFS= read -r -d '' _IOS_CFG_RULES <<RULES || true
IOS-10	simulator picked by name or first match (not pinned by UDID and OS)	platform=iOS Simulator,name=|simctl list[^|]*\|[^|]*grep -m ?1|(^|[[:space:]])SIM[A-Z_]*=["'\'']?i(Phone|Pad)	OS=|id=	simulator	name=
IOS-18	Xcode switch that falls back silently (CI builds with whatever Xcode is there)	xcode-select[[:space:]]+(-s|--switch)[^#]*\|\|[[:space:]]*(true|:)|if[[:space:]]+\[+[^]]*-d[^]]*Xcode[^]]*\]+[^#]*xcode-select	-	-	-
IOS-20	build or test failure ignored (the check cannot fail)	($_IOS_BUILDS)[^#]*\|\|[[:space:]]*(true|:)([[:space:]]|;|\$)	simctl	-	-
RULES

# IOS-20 continue-on-error: true on a step or job whose block builds or tests (IOS_BUILDS)
# shellcheck disable=SC2016  # perl code, not shell
_IOS_COE_PL='
  for my $f (@ARGV) { open my $h, "<", $f or next; my @l = <$h>; chomp @l;
    for my $i (0 .. $#l) {
      next unless $l[$i] =~ /^(\s*)(-\s+)?continue-on-error:\s*true\b/;
      my ($in, $dash, $s) = (length $1, defined $2, $i);
      $s-- while !$dash && $s > 0 && !($l[$s] =~ /^(\s*)(-\s|\S)/ && length($1) < $in);
      my $si = $l[$s] =~ /^(\s*)/ ? length $1 : 0; my $e = $s + 1;
      $e++ while $e <= $#l && ($l[$e] !~ /\S/ || ($l[$e] =~ /^(\s*)/ && length($1) > $si));
      print "$f\t", $i + 1, "\t$l[$i]\n" if join("\n", @l[$s .. $e - 1]) =~ /$ENV{IOS_BUILDS}/;
    }
  }
'

# IOS-16 per catalog and language: keys missing or not translated (skipped: shouldTranslate
# false, stale). Prints LANGS<TAB>file<TAB>langs, then MISS<TAB>file<TAB>lang<TAB>count<TAB>keys.
# shellcheck disable=SC2016
_IOS_XCS_PL='
  use JSON::PP;
  sub done { my $x = shift; return 1 unless ref $x eq "HASH";
    return ($x->{stringUnit}{state} // "translated") eq "translated" if $x->{stringUnit};
    for my $v (values %$x) { return 0 if ref $v eq "HASH" && !done($v) } return 1 }
  for my $f (@ARGV) {
    open my $h, "<", $f or next; local $/; my $d = eval { decode_json(<$h>) } or next;
    my $src = $d->{sourceLanguage} // "en"; my %L; my $s = $d->{strings} // {};
    for my $e (values %$s) { $L{$_} = 1 for keys %{ $e->{localizations} // {} } }
    $L{$src} = 1 if %L;
    print "LANGS\t$f\t", join(" ", sort keys %L), "\n";
    for my $l (sort grep { $_ ne $src } keys %L) {
      my @m = sort grep { my $e = $s->{$_}; !((defined $e->{shouldTranslate} && !$e->{shouldTranslate})
        || ($e->{extractionState} // "") eq "stale") && !(exists $e->{localizations}{$l} && done($e->{localizations}{$l})) } keys %$s;
      print "MISS\t$f\t$l\t", scalar(@m), "\t", join(", ", map { length > 30 ? substr($_, 0, 30) . "..." : $_ } @m[0 .. ($#m < 2 ? $#m : 2)]), "\n" if @m;
    }
  }
'

# IOS-28: args are Package.swift/Package.resolved pairs; each .package(url:, revision:|exact:) against
# the resolved pin of the same identity; prints file<TAB>line<TAB>text when location or revision differs
# shellcheck disable=SC2016
_IOS_PIN_PL='
  use JSON::PP;
  sub key { my $u = lc shift; $u =~ s{/+$}{}; $u =~ s{\.git$}{}; $u }
  local $/;
  while (my ($m, $r) = splice @ARGV, 0, 2) {
  open my $h, "<", $m or next; my $src = <$h>;
  $src =~ s{/\*(.*?)\*/}{"\n" x ($1 =~ tr/\n//)}gse; $src =~ s{(?<![:/])//[^\n]*}{}g;
  open my $j, "<", $r or next; my $d = eval { decode_json(<$j>) } or next;
  my %pin = map { (key($_->{location} // "") =~ m{([^/]+)$})[0] => $_ } @{ $d->{pins} // [] };
  while ($src =~ /\.package\(\s*url:\s*"([^"]+)"\s*,\s*(revision|exact):\s*"([^"]+)"/g) {
    my ($u, $how, $want, $at) = ($1, $2, $3, $-[0]);
    my ($id) = key($u) =~ m{([^/]+)$}; my $p = $pin{$id} or next;
    my $got = $how eq "revision" ? $p->{state}{revision} // "" : $p->{state}{version} // "";
    next if key($p->{location}) eq key($u) && ($how eq "revision" ? index(lc $got, lc $want) == 0 : $got eq $want);
    my $ln = 1 + (() = substr($src, 0, $at) =~ /\n/g);
    print "$m\t$ln\t$u $how $want; resolved $p->{location} at ", ($got || "?"), "\n";
  }
  }
'

# rules about the matched line itself: ios-compare reports drift between sibling copies only for these
_IOS_LINE_RULES='IOS-01 IOS-02 IOS-03 IOS-04 IOS-05 IOS-06 IOS-09 IOS-12 IOS-13 IOS-14 IOS-29'

_ios_rows() { # $1 rule<TAB>file<TAB>line<TAB>label<TAB>id basis<TAB>text lines, no empty column
  local rule f ln label basis text
  while IFS=$'\t' read -r rule f ln label basis text; do
    [[ -z "$rule" ]] || _scan_emit "$rule" "$f" "$ln" "$label" "$text" "$basis"
  done <<<"$1"
}

run_ios_scan() { # [--tsv] [--since <report.md>] [path]; --tsv: F<TAB>file per tracked file, H<TAB>id<TAB>file:line per hit
  local since="" root="" prefix="" tsv=0 a
  local -a args=()
  for a in "$@"; do if [[ "$a" == --tsv ]]; then tsv=1; else args+=("$a"); fi; done
  _scan_args ios-scan ${args[@]+"${args[@]}"} || return 2
  # one listing of the tracked files under [path], sorted into what each rule reads
  local -a all=() app=() doubles=() cfg=() manifests=() pkgs=() plists=() xcs=() lproj=()
  local f resolved=$'\n' is_app=0 is_ios=0 xver=""
  while IFS= read -r f; do
    [[ -f "$f" && ! "$f" =~ $_IOS_SKIP ]] || continue
    (( tsv )) && printf 'F\t%s\n' "$f"
    case "$f" in
      Package.swift|*/Package.swift) all+=("$f"); pkgs+=("$f") ;;
      *.swift) all+=("$f")
        if [[ ! "$f" =~ $_IOS_TESTS ]]; then app+=("$f")
        elif [[ "$f" =~ (^|/)Mocks?/ ]]; then doubles+=("$f"); fi ;;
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

  # shellcheck disable=SC2034  # _scan_init sets these, _scan_emit (ui-scan.sh) reads them
  local ignore ign ignored hits cats seen keys marks fmt
  if (( tsv )); then _scan_init .ios-review/ignore.md 'H\t%s\t%s\t%s\t%s\n'
  else _scan_init .ios-review/ignore.md '  %-15s %-44s %s | %s\n'; fi
  local id label re unless ln text out grc broke="" basis rule
  if (( ${#app[@]} > 0 )); then
    grc=0; out="$(_ui_batch env "IOS_IS_IOS=$is_ios" perl -ne "$_IOS_PL" :: "${app[@]}")" || grc=$?
    if (( grc > 0 )); then
      broke+=" IOS-01 IOS-02 IOS-03 IOS-04 IOS-05 IOS-06 IOS-12 IOS-13 IOS-14"
    else _ios_rows "$out"; fi
  fi

  # IOS-29 credentials in UserDefaults, test doubles in Release, App Transport Security off
  if (( ${#app[@]} > 0 )); then
    grc=0; out="$(_ui_batch env "IOS_TESTS=$_IOS_TESTS" perl -ne "$_IOS_LINE_PL$_IOS_SEC_PL" :: "${app[@]}" ${doubles[@]+"${doubles[@]}"})" || grc=$?
    if (( ${#plists[@]} > 0 )); then text="$(perl -e "$_IOS_ATS_PL" -- "${plists[@]}")" || grc=2; out+=$'\n'"$text"; fi
    if (( grc > 0 )); then broke+=" IOS-29"; else _ios_rows "$out"; fi
  fi

  # IOS-07 a required-reason API no PrivacyInfo.xcprivacy declares (each extension against its
  # own manifest, the app without what only extensions compile), IOS-11 a background mode no
  # code uses, IOS-15 animations with no Reduce Motion read: one grep over the app Swift
  local -a kinds=() kre=() khit=() modes=() mre=() mused=()
  local kind mode api i all_re="|$_IOS_ANIM|$_IOS_REDUCE" decl mtext anim="" reduced=0
  while IFS=$'\t' read -r kind re; do kinds+=("$kind"); kre+=("$re"); khit+=(""); all_re+="|$re"; done <<<"$_IOS_REASONS"
  while IFS=$'\t' read -r mode api; do modes+=("$mode"); mre+=("$api"); mused+=(0); all_re+="|$api"; done <<<"$_IOS_BGMODES"
  local only=$'\n' rows="" l
  if (( ${#manifests[@]} > 0 && ${#app[@]} > 0 )) && grep -qs extension -- ${pkgs[@]+"${pkgs[@]}"} /dev/null; then
    grc=0; out="$({ printf 'S\t%s\n' "${pkgs[@]}"; printf 'W\t%s\n' "${app[@]}"; printf 'M\t%s\n' "${manifests[@]}"; } \
      | IOS_REASONS="$_IOS_REASONS" perl -e "$_IOS_EXT_PL")" || grc=$?
    if (( grc > 0 )); then broke+=" IOS-07"; out=""; fi
    while IFS= read -r l; do
      if [[ "$l" == X$'\t'* ]]; then only+="${l#X?}"$'\n'; else rows+="$l"$'\n'; fi
    done <<<"$out"
    _scan_idf="(project)" _ios_rows "$rows"
  fi
  if (( is_app && ${#manifests[@]} == 0 && ${#app[@]} > 0 )); then
    _scan_emit IOS-07 "(project)" "" "no PrivacyInfo.xcprivacy" "an app target with no privacy manifest (App Store requires one)" no-manifest
  fi
  if (( ${#app[@]} > 0 )); then
    while IFS=: read -r f ln text; do
      [[ -z "$f" ]] && continue
      if [[ "$only" != *$'\n'"$f"$'\n'* ]]; then
        for i in "${!kre[@]}"; do [[ -z "${khit[i]}" && "$text" =~ ${kre[i]} ]] && khit[i]="$f:$ln:$text"; done
      fi
      for i in "${!mre[@]}"; do [[ "$text" =~ ${mre[i]} ]] && mused[i]=1; done
      [[ -z "$anim" && "$text" =~ $_IOS_ANIM ]] && anim="$f:$ln:$text"
      [[ "$text" =~ $_IOS_REDUCE ]] && reduced=1
    done < <(_ui_batch grep -nHE -- "${all_re#|}" :: "${app[@]}" 2>/dev/null || true)
    if [[ -n "$anim" ]] && (( ! reduced )); then
      f="${anim%%:*}"; ln="${anim#*:}"; ln="${ln%%:*}"
      _scan_idf="(project)" _scan_emit IOS-15 "$f" "$ln" "animations and no Reduce Motion check anywhere in the app" "${anim#*:*:}" reduce-motion
    fi
  fi
  if (( ${#app[@]} > 0 && ${#manifests[@]} + ${#plists[@]} > 0 )); then
    if (( ${#manifests[@]} > 0 )); then
      mtext=""; for f in "${manifests[@]}"; do [[ "$only" == *$'\n'"$f"$'\n'* ]] || mtext+="$(<"$f")"; done
      for i in "${!kinds[@]}"; do
        [[ -z "${khit[i]}" || "$mtext" == *"NSPrivacyAccessedAPICategory${kinds[i]}"* ]] && continue
        f="${khit[i]%%:*}"; ln="${khit[i]#*:}"; ln="${ln%%:*}"
        _scan_idf="(project)" _scan_emit IOS-07 "$f" "$ln" "required-reason API not declared in PrivacyInfo.xcprivacy (${kinds[i]})" \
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

  # IOS-08 remote packages with no tracked Package.resolved, IOS-09 a dependency pinned to a branch,
  # IOS-28 a Package.resolved pin that is not the revision its Package.swift asks for.
  # Xcode resolves at the project: a local package's own resolved never pins the app build.
  local xres=0 remote_local="" proj="" pdone=0
  local -a pairs=()
  [[ "$resolved" == *$'\n'*xcshareddata/swiftpm/Package.resolved$'\n'* ]] && xres=1
  for f in ${pkgs[@]+"${pkgs[@]}"}; do
    case "$f" in
      *Package.swift)
        grep -qE '\.package\([^)]*url:|^[[:space:]]*url:' -- "$f" || continue
        [[ "$f" == */* && -z "$remote_local" ]] && remote_local="$f"
        if [[ "$resolved" == *$'\n'"${f%Package.swift}Package.resolved"$'\n'* ]]; then
          pairs+=("$f" "${f%Package.swift}Package.resolved"); continue
        fi ;;
      *) [[ -z "$proj" || "$f" == *project.yml ]] && proj="$f"
         (( xres )) && continue
         grep -qE '^[[:space:]]+url:[[:space:]]*["'\'']?https?:|XCRemoteSwiftPackageReference' -- "$f" || continue
         pdone=1 ;;
    esac
    _scan_emit IOS-08 "$f" "" "remote packages with no tracked Package.resolved" \
      "each build resolves its own versions (not reproducible); commit the resolved file" "unresolved"
  done
  if (( ${#pairs[@]} > 0 )); then
    while IFS=$'\t' read -r f ln text; do
      _scan_emit IOS-28 "$f" "$ln" "Package.resolved pins another source than Package.swift asks for" "$text"
    done < <(perl -e "$_IOS_PIN_PL" -- "${pairs[@]}" 2>/dev/null || true)
  fi
  if (( is_app && ! xres && ! pdone )) && [[ -n "$proj" && -n "$remote_local" ]]; then
    _scan_emit IOS-08 "$proj" "" "remote packages with no tracked Package.resolved" \
      "remote packages reach the app through $remote_local; its own Package.resolved does not pin the app build" "unresolved"
  fi
  if (( ${#pkgs[@]} > 0 )); then
    while IFS=: read -r f ln text; do
      [[ -z "$f" ]] && continue
      _scan_emit IOS-09 "$f" "$ln" "dependency pinned to a branch (moves under you)" "$text"
    done < <(grep -nHE -- '\.package\([^)]*branch:|^[[:space:]]+branch:[[:space:]]*["'\'']?[A-Za-z]|kind = branch;' "${pkgs[@]}" 2>/dev/null || true)
  fi

  # IOS-10, 18, 20 from the cfg table and IOS-19 (CI on another Xcode than the project declares):
  # one grep over Makefiles, scripts and workflows
  local declared="" v yre="xcodeVersion:[[:space:]]*[\"']?([0-9][0-9.]*)" xre="(Xcode_|xcode-version:[[:space:]]*[\"']?)([0-9][0-9.]*)"
  if [[ -n "$xver" ]]; then declared="$(<"$xver")"; declared="${declared//[[:space:]]/}"; fi
  for f in ${pkgs[@]+"${pkgs[@]}"}; do
    [[ -z "$declared" && "$f" == *project.yml ]] || continue
    text="$(<"$f")"; [[ "$text" =~ $yre ]] && declared="${BASH_REMATCH[1]}"
  done
  if (( ${#cfg[@]} > 0 )); then
    local -a cid=() clabel=() cre=() cun=() cbase=() cpref=() wf=()
    local cre_all='Xcode_[0-9]|xcode-version:' once=$'\n' pref n l2 t2 best
    while IFS=$'\t' read -r id label re unless basis pref; do
      [[ -z "$id" ]] && continue
      cid+=("$id"); clabel+=("$label"); cre+=("$re"); cun+=("$unless"); cbase+=("$basis"); cpref+=("$pref"); cre_all+="|$re"
    done <<<"$_IOS_CFG_RULES"
    while IFS=: read -r f ln text; do
      [[ -z "$f" || "$text" =~ ^[[:space:]]*# ]] && continue
      for i in "${!cid[@]}"; do
        [[ "$text" =~ ${cre[i]} ]] || continue
        [[ "${cun[i]}" != - && "$text" =~ ${cun[i]} ]] && continue
        basis=""
        if [[ "${cbase[i]}" != - ]]; then
          [[ "$once" == *$'\n'"${cid[i]}|$f"$'\n'* ]] && continue
          once+="${cid[i]}|$f"$'\n'; basis="${cbase[i]}"
        fi
        if [[ "${cpref[i]}" != - ]]; then
          n=0; best=""
          while IFS=: read -r l2 t2; do
            [[ "$t2" =~ ^[[:space:]]*# || ( "${cun[i]}" != - && "$t2" =~ ${cun[i]} ) ]] && continue
            n=$((n + 1)); [[ -z "$best" && "$t2" =~ ${cpref[i]} ]] && best="$l2:$t2"
          done < <(grep -nE -- "${cre[i]}" "$f" 2>/dev/null || true)
          [[ -n "$best" ]] && { ln="${best%%:*}"; text="${best#*:}"; }
          (( n > 1 )) && text="${text#"${text%%[![:space:]]*}"} (+$(( n - 1 )) more in this file)"
        fi
        _scan_emit "${cid[i]}" "$f" "$ln" "${clabel[i]}" "$text" "$basis"
      done
      [[ -n "$declared" && "$text" =~ $xre ]] || continue
      v="${BASH_REMATCH[2]%.}"
      [[ "$v" == "$declared" || "$v" == "$declared".* || "$declared" == "$v".* ]] && continue
      _scan_emit IOS-19 "$f" "$ln" "CI selects Xcode $v; the project declares $declared" "$text" "xcode-$v"
    done < <(grep -nHE -- "$cre_all" "${cfg[@]}" 2>/dev/null || true)
    for f in "${cfg[@]}"; do [[ "$f" == .github/workflows/* ]] && wf+=("$f"); done
    if (( ${#wf[@]} > 0 )); then
      while IFS=$'\t' read -r f ln text; do
        _scan_emit IOS-20 "$f" "$ln" "continue-on-error on a build or test step (the check cannot fail)" "$text"
      done < <(IOS_BUILDS="$_IOS_BUILDS" perl -e "$_IOS_COE_PL" -- "${wf[@]}" 2>/dev/null || true)
    fi
  fi

  # IOS-16 untranslated catalog keys; IOS-17 permission prompts in one language in an app that
  # ships two or more (no InfoPlist.xcstrings or InfoPlist.strings)
  local langs=" " lang n ks l has_ip=0
  local -a la=() up=()
  if (( ${#xcs[@]} > 0 )); then
    grc=0; out="$(perl -e "$_IOS_XCS_PL" -- "${xcs[@]}")" || grc=$?
    if (( grc > 0 )); then broke+=" IOS-16"; else
      while IFS=$'\t' read -r kind f lang n ks; do
        case "$kind" in
          LANGS) for l in $lang; do [[ "$langs" == *" $l "* ]] || langs+="$l "; done ;;
          MISS) _scan_emit IOS-16 "$f" "" "string catalog: $n key(s) not translated to '$lang'" "$ks" "untranslated-$lang" ;;
        esac
      done <<<"$out"
    fi
  fi
  for f in ${xcs[@]+"${xcs[@]}"} ${lproj[@]+"${lproj[@]}"}; do
    [[ "${f##*/}" == InfoPlist.* ]] && has_ip=1
    [[ "$f" == *.lproj/* ]] || continue
    l="${f%/*}"; l="${l##*/}"; l="${l%.lproj}"
    [[ "$l" == Base || "$langs" == *" $l "* ]] || langs+="$l "
  done
  read -ra la <<<"$langs"
  if (( ${#la[@]} >= 2 && ! has_ip )); then
    for f in ${plists[@]+"${plists[@]}"} ${pkgs[@]+"${pkgs[@]}"}; do [[ "$f" == *.pbxproj || "$f" == *Info.plist ]] && up+=("$f"); done
    for f in ${plists[@]+"${plists[@]}"}; do [[ "$f" == *project.yml ]] && up+=("$f"); done
    text=""
    if (( ${#up[@]} > 0 )); then
      IFS= read -r text < <(_ui_batch grep -nHm1 -E 'NS[A-Za-z]+UsageDescription' :: "${up[@]}" 2>/dev/null) || true
    fi
    if [[ -n "$text" ]]; then
      f="${text%%:*}"; text="${text#*:}"; ln="${text%%:*}"
      _scan_emit IOS-17 "$f" "$ln" "permission prompts in one language (app ships ${la[*]})" "${text#*:}" usage-strings
    fi
  fi

  # IOS-21: a local package with code and no test target (a re-export shim has no code)
  local -a src=()
  for f in ${pkgs[@]+"${pkgs[@]}"}; do
    [[ "$f" == *Package.swift ]] || continue
    grep -qE '\.(target|executableTarget)\(' -- "$f" || continue
    grep -qE '\.testTarget\(' -- "$f" && continue
    src=(); for l in ${app[@]+"${app[@]}"}; do [[ "$l" == "${f%Package.swift}Sources/"* ]] && src+=("$l"); done
    (( ${#src[@]} > 0 )) || continue
    _ui_batch grep -qE '^[[:space:]]*((public|internal|final)[[:space:]]+)*(func|struct|class|enum|actor|extension|protocol)[[:space:]]' :: "${src[@]}" || continue
    _scan_emit IOS-21 "$f" "" "local package with code and no test target" "no .testTarget in ${f}" no-tests
  done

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
