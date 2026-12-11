# shellcheck shell=bash
# shellcheck disable=SC2154  # app, cfg, pkgs, plists, xcs, lproj, xver, broke: locals of run_ios_scan
# ios-scan, second half: accessibility, localization, CI and tests (IOS-14 to IOS-21). Called
# from run_ios_scan, whose locals it reads and whose counters _scan_emit updates.

# IOS-14 a Text with a fixed point size (no Dynamic Type); skipped: AppKit files (macOS), #if DEBUG
# shellcheck disable=SC2016  # perl code, not shell
_IOS_FONT_PL='
  sub kind { $_[0] =~ /!\s*DEBUG\b/ ? "R" : $_[0] =~ /\bDEBUG\b/ ? "D" : "N" }
  if ($. == 1) { $prev = ""; $mac = 0; @if = () }
  $mac = 1 if /^\s*import\s+AppKit\b/;
  if (/^\s*#if\b/) { push @if, kind($_) }
  elsif (/^\s*#else\b/ && @if) { $if[-1] = $if[-1] eq "D" ? "R" : $if[-1] eq "R" ? "D" : "N" }
  elsif (/^\s*#elseif\b/ && @if) { $if[-1] = kind($_) }
  elsif (/^\s*#endif\b/) { pop @if }
  if (!$mac && !(grep { $_ eq "D" } @if) && !m{^\s*//} && /\.font\(\.system\(size:\s*\d+(?:\.\d+)?\s*[,)]/ && !/relativeTo/
      && (/\bText\(/ || $prev =~ /^\s*Text\(/)) {
    chomp(my $t = $_); print "IOS-14\t$ARGV\t$.\tText with a fixed point size (ignores Dynamic Type)\tfixed-font\t$t\n";
  }
  $prev = $_ if /\S/;
  close ARGV if eof;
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
    print "LANGS\t$f\t", join(" ", sort keys %L), "\n";
    for my $l (sort grep { $_ ne $src } keys %L) {
      my @m = sort grep { my $e = $s->{$_}; !(($e->{shouldTranslate} // 1) eq "0" || ($e->{extractionState} // "") eq "stale")
        && !(exists $e->{localizations}{$l} && done($e->{localizations}{$l})) } keys %$s;
      print "MISS\t$f\t$l\t", scalar(@m), "\t", join(", ", map { length > 30 ? substr($_, 0, 30) . "..." : $_ } @m[0 .. ($#m < 2 ? $#m : 2)]), "\n" if @m;
    }
  }
'

_IOS_ANIM='withAnimation|\.animation\(|\.transition\(|matchedGeometryEffect|\.symbolEffect\(|phaseAnimator|keyframeAnimator'
_IOS_REDUCE='accessibilityReduceMotion|isReduceMotionEnabled|reduceMotion'
_IOS_BUILDS='xcodebuild|swift[[:space:]]+(build|test)|make[[:space:]]+(test|build|ci)|fastlane'

_ios_a11y_l10n() {
  local f ln text out grc langs="" first
  if (( ${#app[@]} > 0 )); then
    if (( is_ios )); then
      grc=0; out="$(_ui_batch perl -ne "$_IOS_FONT_PL" :: "${app[@]}")" || grc=$?
      if (( grc > 0 )); then broke+=" IOS-14"; else
        local rule label basis
        while IFS=$'\t' read -r rule f ln label basis text; do
          [[ -n "$rule" ]] && _scan_emit "$rule" "$f" "$ln" "$label" "$text" "$basis"
        done <<<"$out"
      fi
    fi
    # IOS-15: one finding for the project, at the first animation, when nothing reads Reduce Motion
    first="$(_ui_batch grep -nHE -- "$_IOS_ANIM" :: "${app[@]}" 2>/dev/null | head -1 || true)"
    if [[ -n "$first" ]] && ! _ui_batch grep -qE -- "$_IOS_REDUCE" :: "${app[@]}" 2>/dev/null; then
      f="${first%%:*}"; ln="${first#*:}"; ln="${ln%%:*}"
      _scan_emit IOS-15 "$f" "$ln" "animations and no Reduce Motion check anywhere in the app" "${first#*:*:}" reduce-motion
    fi
  fi

  local kind lang n ks
  if (( ${#xcs[@]} > 0 )); then
    grc=0; out="$(perl -e "$_IOS_XCS_PL" -- "${xcs[@]}")" || grc=$?
    if (( grc > 0 )); then broke+=" IOS-16"; else
      while IFS=$'\t' read -r kind f lang n ks; do
        case "$kind" in
          LANGS) langs+=" $lang" ;;
          MISS) _scan_emit IOS-16 "$f" "" "string catalog: $n key(s) not translated to '$lang'" "$ks" "untranslated-$lang" ;;
        esac
      done <<<"$out"
    fi
  fi

  # IOS-17: permission prompts in one language in an app that ships two or more
  local d
  for f in ${lproj[@]+"${lproj[@]}"}; do d="${f%/*}"; d="${d##*/}"; d="${d%.lproj}"; [[ "$d" != Base ]] && langs+=" $d"; done
  langs="$(tr ' ' '\n' <<<"$langs" | sort -u | tr '\n' ' ')"; langs="${langs# }"; langs="${langs% }"
  if [[ "$langs" == *" "* && " ${xcs[*]-} ${lproj[*]-} " != *InfoPlist.* ]]; then
    for f in ${plists[@]+"${plists[@]}"} ${pkgs[@]+"${pkgs[@]}"}; do
      [[ "$f" == *Package.swift ]] && continue
      out="$(grep -nE 'NS[A-Za-z]+UsageDescription' -- "$f" 2>/dev/null | head -1 || true)"
      [[ -z "$out" ]] && continue
      _scan_emit IOS-17 "$f" "${out%%:*}" "permission prompts in one language (app ships $langs)" "${out#*:}" usage-strings
      break
    done
  fi
}

_ios_ci_tests() {
  local f ln text out declared v
  # IOS-18 an Xcode switch that fails silently, IOS-20 a build or test step that cannot fail CI
  if (( ${#cfg[@]} > 0 )); then
    while IFS=: read -r f ln text; do
      [[ -z "$f" || "$text" =~ ^[[:space:]]*# ]] && continue
      _scan_emit IOS-18 "$f" "$ln" "Xcode switch that falls back silently (CI builds with whatever Xcode is there)" "$text"
    done < <(grep -nHE 'xcode-select[[:space:]]+(-s|--switch)[^#]*\|\|[[:space:]]*(true|:)|if[[:space:]]+\[+[^]]*-d[^]]*Xcode[^]]*\]+[^#]*xcode-select' -- "${cfg[@]}" 2>/dev/null || true)
    while IFS=: read -r f ln text; do
      [[ -z "$f" || "$text" =~ ^[[:space:]]*# ]] && continue
      _scan_emit IOS-20 "$f" "$ln" "build or test failure ignored (the check cannot fail)" "$text"
    done < <(grep -nHE "($_IOS_BUILDS)[^#]*\\|\\|[[:space:]]*(true|:)([[:space:]]|;|\$)" -- "${cfg[@]}" 2>/dev/null | grep -v 'simctl' || true)
    local -a wf=()
    for f in "${cfg[@]}"; do [[ "$f" == .github/workflows/* ]] && wf+=("$f"); done
    if (( ${#wf[@]} > 0 )); then
      # shellcheck disable=SC2016  # perl code, not shell
      while IFS=$'\t' read -r f ln text; do
        _scan_emit IOS-20 "$f" "$ln" "continue-on-error on a build or test step (the check cannot fail)" "$text"
      done < <(perl -e '
        for my $f (@ARGV) { open my $h, "<", $f or next; my @l = <$h>; chomp @l;
          for my $i (0 .. $#l) { next unless $l[$i] =~ /^(\s*)(?:-\s+)?continue-on-error:\s*true\b/; my $in = length $1;
            my $s = $i; $s-- while $s > 0 && !($l[$s] =~ /^(\s*)(-\s|\S)/ && length($1) < $in);
            my $si = $l[$s] =~ /^(\s*)/ ? length $1 : 0; my $e = $s + 1;
            $e++ while $e <= $#l && ($l[$e] !~ /\S/ || ($l[$e] =~ /^(\s*)/ && length($1) > $si));
            print "$f\t", $i + 1, "\t$l[$i]\n" if join("\n", @l[$s .. $e - 1]) =~ /'"$_IOS_BUILDS"'/ } }' -- "${wf[@]}" 2>/dev/null || true)
    fi
  fi

  # IOS-19: the Xcode the project declares is not the one CI selects
  declared=""
  [[ -n "$xver" ]] && declared="$(tr -d '[:space:]' < "$xver")"
  if [[ -z "$declared" ]]; then
    for f in ${pkgs[@]+"${pkgs[@]}"}; do
      [[ "$f" == *project.yml ]] || continue
      declared="$(sed -nE 's/^[[:space:]]*xcodeVersion:[[:space:]]*["'\'']?([0-9][0-9.]*).*/\1/p' "$f" | head -1)"
      [[ -n "$declared" ]] && break
    done
  fi
  if [[ -n "$declared" && ${#cfg[@]} -gt 0 ]]; then
    while IFS=: read -r f ln text; do
      [[ -z "$f" ]] && continue
      v="$(grep -oE 'Xcode_[0-9][0-9.]*|xcode-version:[[:space:]]*["'\'']?[0-9][0-9.]*' <<<"$text" | head -1 | grep -oE '[0-9][0-9.]*' || true)"
      v="${v%.}"
      [[ -z "$v" || "$v" == "$declared" || "$v" == "$declared".* || "$declared" == "$v".* ]] && continue
      _scan_emit IOS-19 "$f" "$ln" "CI selects Xcode $v; the project declares $declared" "$text" "xcode-$v"
    done < <(grep -nHE 'Xcode_[0-9]|xcode-version:[[:space:]]*["'\'']?[0-9]' -- "${cfg[@]}" 2>/dev/null || true)
  fi

  # IOS-21: a local package with code and no test target (a re-export shim has no code)
  local dir
  for f in ${pkgs[@]+"${pkgs[@]}"}; do
    [[ "$f" == *Package.swift ]] || continue
    grep -qE '\.(target|executableTarget)\(' -- "$f" || continue
    grep -qE '\.testTarget\(' -- "$f" && continue
    dir="${f%Package.swift}"
    git ls-files -- "${dir}Sources" 2>/dev/null | grep -E '\.swift$' | tr '\n' '\0' \
      | xargs -0 grep -lE '^[[:space:]]*(public[[:space:]]+|internal[[:space:]]+|final[[:space:]]+)*(func|struct|class|enum|actor|extension|protocol)[[:space:]]' -- 2>/dev/null \
      | grep -q . || continue
    _scan_emit IOS-21 "$f" "" "local package with code and no test target" "no .testTarget in ${f}" no-tests
  done
}
