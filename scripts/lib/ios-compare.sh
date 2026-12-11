# shellcheck shell=bash
# ios-compare: layer 1 of ios-review's BLUEPRINT and WORKSPACE modes. Compares sibling app repos
# (and the template they came from) by what each tracks: conventions with nothing enforcing them,
# tooling the apps added or dropped, findings inherited from the template or fixed in one app
# only, and Swift files duplicated across apps. Read-only; exit 0 none, 1 hits, 2 not run.

# Reads repo dirs from @ARGV (first one the blueprint when IOSC_BP=1) and, on STDIN, ios-scan --tsv
# lines prefixed with the repo label (F file, H hit); IOSC_LINE lists the line-level rules.
# Prints rule<TAB>repo:path<TAB>line<TAB>label<TAB>text<TAB>basis.
# shellcheck disable=SC2016  # perl code, not shell
_IOSC_PL='
use strict; use warnings; use Digest::SHA qw(sha1_hex);
my @dirs = @ARGV; my $bp = $ENV{IOSC_BP} ? shift @dirs : undef; my @apps = @dirs;
sub lbl { my $d = shift; $d =~ s{/+$}{}; (split m{/}, $d)[-1] }
sub slurp { open my $h, "<", $_[0] or return ""; local $/; my $t = <$h>; $t // "" }
my (%name, %files, @hits); my %dir = map { lbl($_) => $_ } grep { defined } $bp, @apps;
for my $d (values %dir) { my $y = slurp("$d/project.yml"); $name{$d} = $y =~ /^name:\s*["\x27]?([\w.-]+)/m ? $1 : lbl($d) }
while (<STDIN>) { chomp; my ($r, $k, @f) = split /\t/; my $d = $dir{$r // ""} or next;
  if ($k eq "F") { push @{ $files{$d} }, $f[0] } elsif ($k eq "H" && @f >= 2) { push @hits, [$d, ($f[0] =~ /^(IOS-\d+)/)[0], $f[1] =~ s/:\d+$//r] } }
sub norm { my ($d, $s) = @_; $s =~ s/\Q$name{$d}\E/<App>/g; $s }
sub out { my ($r, $d, $p, $ln, $label, $text, $basis) = @_; $text =~ s/[\t\n]+/ /g;
  print join("\t", $r, lbl($d) . ":" . $p, $ln || "-", $label, $text, $basis), "\n" }

# units a repo carries: tooling files, make targets, hook commands, make targets CI runs
sub units { my $d = shift; my %u;
  for my $f (@{ $files{$d} }) { my $g = norm($d, $f);
    $u{"file $g"} = $f if $g =~ m{^(?:\.[^/]+$|scripts/|ci_scripts/|\.github/|docs/[^/]+\.md$|docs/GUIDES/)} && $g !~ /TASK_|CHANGELOG|JOURNAL/;
    next unless $g =~ m{^\.github/workflows/}; my $t = slurp("$d/$f"); $u{"ci make $1"} = $f while $t =~ /\bmake\s+([\w-]+)/g;
  }
  my $mk = slurp("$d/Makefile"); $u{"make $1"} = "Makefile" while $mk =~ /^([A-Za-z0-9_-][\w.-]*):(?!=)/mg;
  my $hook = "";
  for (split /\n/, slurp("$d/lefthook.yml")) {
    $hook = $1 if /^([a-z][\w-]*):\s*$/;
    $u{"hook $hook/$1"} = "lefthook.yml" if $hook ne "remotes" && (/^    ([\w-]+):\s*$/ || /^\s+- name:\s*["\x27]?([\w-]+)/);
  }
  \%u }

my %au = map { $_ => units($_) } @apps;
if ($bp) { my $bu = units($bp);
  for my $u (sort keys %$bu) {   # IOS-27 an app missing what the template carries
    my @has = grep { $au{$_}{$u} } @apps; next if $u =~ /^file / && !@has;
    out("IOS-27", $_, $bu->{$u}, "", "behind the blueprint: no $u", "the blueprint has it" . (@has ? "; so do " . join(", ", map { lbl($_) } @has) : ""), $u) for grep { !$au{$_}{$u} } @apps;
  }
  my %seen;                      # IOS-23 what two or more apps added and the template lacks
  for my $ap (@apps) { for my $u (sort keys %{ $au{$ap} }) { next if $bu->{$u} || $seen{$u}++;
    my @has = grep { $au{$_}{$u} } @apps; next if @has < 2;
    out("IOS-23", $bp, $au{$ap}{$u}, "", "blueprint lacks what " . scalar(@has) . " apps added: $u", "in " . join(", ", map { lbl($_) } @has), $u) } }
}

# IOS-24 / IOS-26 from the per-repo ios-scan hits
my %hit; my %line = map { $_ => 1 } split " ", $ENV{IOSC_LINE} // "";
for (@hits) { my ($d, $rule, $p) = @$_; next if !$rule || $p eq "(project)"; $hit{"$rule|" . norm($d, $p)}{$d} = $p }
my %code;   # normalized code lines per file, read once
sub code { my ($d, $f) = @_; $code{"$d\t$f"} //= [grep { length && !m{^//} } map { s/^\s+|\s+$//gr } split /\n/, norm($d, slurp("$d/$f"))] }
my $sim = sub { my %l1 = map { $_ => 1 } @{ code($_[0], $_[1]) }; my %l2 = map { $_ => 1 } @{ code($_[2], $_[3]) };
  my ($l1, $l2) = (\%l1, \%l2);
  my $both = grep { $l2->{$_} } keys %$l1; my $any = keys(%$l1) + keys(%$l2) - $both; $any && $both / $any >= 0.5 };
my %has; for my $d (@apps) { $has{$d}{norm($d, $_)} = $_ for @{ $files{$d} } }
for my $k (sort keys %hit) { my ($rule, $np) = split /\|/, $k, 2; my $h = $hit{$k};
  my @open = grep { $h->{$_} } @apps;
  if ($bp && $h->{$bp} && @open) {
    out("IOS-24", $bp, $h->{$bp}, "", "inherited from the blueprint: $rule open here and in " . join(", ", map { lbl($_) } @open), "fix it in the template, then in each app", "inherited-$rule");
    next }
  # drift only for rules about the line itself, between copies that are still mostly the same file
  next unless $line{$rule} && @open;
  my @fixed = grep { !$h->{$_} && $has{$_}{$np} && $sim->($open[0], $h->{$open[0]}, $_, $has{$_}{$np}) } @apps; next unless @fixed;
  out("IOS-26", $open[0], $h->{$open[0]}, "", "rule drift: $rule open in " . join(", ", map { lbl($_) } @open) . ", fixed in " . join(", ", map { lbl($_) } @fixed), "compare the fixed copy", "drift-$rule");
}

# IOS-25 Swift files of 15+ code lines identical across apps and not in the template, one per
# folder; files are bucketed by code-line count and only buckets two apps share are hashed
my (%bph, %dup, %size, %by_h);
for my $d (@apps) { for my $f (grep { /\.swift$/ } @{ $files{$d} }) { my $n = @{ code($d, $f) }; push @{ $size{$n} }, [$d, $f] if $n >= 15 } }
my $hash = sub { sha1_hex(join "\n", @{ code(@_) }) };
for my $n (keys %size) { my @c = @{ $size{$n} }; my %r = map { $_->[0] => 1 } @c; next if keys %r < 2;
  push @{ $by_h{ $hash->(@$_) } }, $_ for @c }
if ($bp && %by_h) { for (grep { /\.swift$/ } @{ $files{$bp} }) { $bph{ $hash->($bp, $_) } = 1 if $size{ scalar @{ code($bp, $_) } } } }
delete @by_h{ keys %bph };
for my $x (sort keys %by_h) { my @c = @{ $by_h{$x} }; my %r = map { $_->[0] => 1 } @c; next if keys %r < 2;
  my ($dir) = norm($c[0][0], $c[0][1]) =~ m{^(.*)/}; $dir //= ".";
  my $set = join(", ", map { lbl($_) } grep { $r{$_} } @apps); push @{ $dup{"$dir\t$set"} }, $c[0] }
for my $k (sort keys %dup) { my ($dir, $set) = split /\t/, $k; my @c = @{ $dup{$k} };
  my ($p) = $c[0][1] =~ m{^(.*)/}; $p //= ".";
  out("IOS-25", $c[0][0], $p, "", scalar(@c) . " Swift file(s) identical in $set" . ($bp ? " (not from the blueprint)" : ""), join(", ", map { (split m{/}, $_->[1])[-1] } @c), "dup-$dir-$set") }
'

# IOS-22: a convention the template states that nothing runs. name<TAB>rule regex<TAB>evidence
# regex (searched in lefthook, workflows, Makefile, ci_scripts, the scripts they call, the flowkit
# base hooks a remote pulls, build settings)<TAB>the ios-scan rule that checks it (-: none), which
# counts as enforcement when a runner calls flowkit ios-scan
_IOSC_ENF='unchecked Sendable	@unchecked Sendable	unchecked	IOS-01
force unwrap and try!	force unwrap|try!	"NeverForce(Unwrap|Try)"[[:space:]]*:[[:space:]]*true	-
strict concurrency	strict concurrency	SWIFT_STRICT_CONCURRENCY[^A-Za-z]+complete	-
warnings are errors	warnings (are|as) errors	SWIFT_TREAT_WARNINGS_AS_ERRORS[^A-Za-z]+YES	-
no fixed font sizes	font\(\.system\(size	font\\?\(\\?\.system	IOS-14
strings translated	xcstrings	check-localizations|xcstrings|[^A-Za-z]l10n	IOS-16
file size limit	under [0-9]+ lines	wc -l|loc-health|loc-warning|file_length|max[_-]?lines	-
views never import SwiftData	never import SwiftData	import SwiftData	-
conventional commits	[Cc]onventional commits	commit-msg|commitlint|[Cc]onventional	-'

_iosc_conventions() { # $1 blueprint dir, $2 its label; emits IOS-22, prints the coverage line
  local d="$1" conv="" f run="" name re ev id ln text n=0 ok=0 scan=0
  for f in docs/CONVENTIONS.md AGENTS.md CLAUDE.md; do [[ -f "$d/$f" ]] && { conv="$f"; break; }; done
  if [[ -z "$conv" ]]; then echo "   conventions: none found in $2 (docs/CONVENTIONS.md, AGENTS.md, CLAUDE.md)"; return 0; fi
  for f in "$d/lefthook.yml" "$d/Makefile" "$d"/.github/workflows/*.yml "$d"/.github/workflows/*.yaml "$d"/ci_scripts/*.sh; do
    [[ -f "$f" ]] && run+="$(<"$f")"$'\n'
  done
  for f in "$d"/scripts/*; do [[ -f "$f" && "$run" == *"${f##*/}"* ]] && run+="$(<"$f")"$'\n'; done
  [[ "$run" == *"hooks/lefthook-base.yml"* && -f "$SCRIPT_DIR/../hooks/lefthook-base.yml" ]] && run+="$(<"$SCRIPT_DIR/../hooks/lefthook-base.yml")"
  [[ "$run" == *"flowkit ios-scan"* ]] && scan=1
  [[ -f "$d/project.yml" ]] && run+="$(<"$d/project.yml")"
  if [[ -f "$d/.swift-format" && "$run" == *"swift-format lint"* ]]; then run+="$(<"$d/.swift-format")"; fi
  while IFS=$'\t' read -r name re ev id; do
    text="$(grep -nE -m1 -- "$re" "$d/$conv" 2>/dev/null)" || continue
    n=$((n + 1)); ln="${text%%:*}"; text="${text#*:}"
    if [[ "$run" =~ $ev ]] || { (( scan )) && [[ "$id" != - ]]; }; then ok=$((ok + 1)); continue; fi
    _scan_emit IOS-22 "$2:$conv" "$ln" "convention not enforced: $name (no hook, CI step or build setting runs it)" "$text" "conv-$name"
  done <<<"$_IOSC_ENF"
  echo "   conventions: $2/$conv, $n rule(s) with a known check, $ok enforced"
}

run_ios_compare() { # [--blueprint <dir>] [--since <report.md>] <app-dir>...
  local bp="" since="" d n=0
  local -a apps=()
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --blueprint) _need_val ios-compare "$@" || return 2; bp="$2"; shift 2 ;;
      --since) _need_val ios-compare "$@" || return 2; since="$2"; shift 2 ;;
      -?*) echo "x ios-compare: unknown flag: $1 (usage: flowkit ios-compare [--blueprint <dir>] [--since <report.md>] <app-dir>...)" >&2; return 2 ;;
      *) apps+=("$1"); shift ;;
    esac
  done
  _scan_since ios-compare || return 2
  n=${#apps[@]}; [[ -n "$bp" ]] && n=$((n + 1))
  if (( n < 2 )); then
    echo "x ios-compare: needs two repos: --blueprint <dir> <app>, or two or more apps" >&2; return 2
  fi
  local -a dirs=() labels=()
  for d in ${bp:+"$bp"} "${apps[@]}"; do
    d="$(git -C "$d" rev-parse --show-toplevel 2>/dev/null)" || { echo "x ios-compare: not a git repo: $d" >&2; return 2; }
    [[ " ${labels[*]-} " == *" ${d##*/} "* ]] && { echo "x ios-compare: two repos named ${d##*/}" >&2; return 2; }
    dirs+=("$d"); labels+=("${d##*/}")
  done
  local isbp=0; [[ -n "$bp" ]] && isbp=1
  echo "-- ios-compare (${bp:+blueprint ${labels[0]}, }apps: ${labels[*]:isbp})"

  # shellcheck disable=SC2034  # _scan_init sets these, _scan_emit (ui-scan.sh) reads them
  local ignore ign ignored hits cats seen keys marks fmt
  _scan_init .ios-review/ignore.md '  %-15s %-58s %s | %s\n'
  (( isbp )) && _iosc_conventions "${dirs[0]}" "${labels[0]}"

  local scans="" i out rule f ln label text basis grc=0
  for i in "${!dirs[@]}"; do
    out="$(cd "${dirs[i]}" && run_ios_scan --tsv . 2>/dev/null)" || true
    while IFS= read -r ln; do
      [[ "$ln" == [FH]$'\t'* ]] && scans+="${labels[i]}"$'\t'"$ln"$'\n'
    done <<<"$out"
  done
  out="$(IOSC_BP=$isbp IOSC_LINE="$_IOS_LINE_RULES" perl -e "$_IOSC_PL" -- "${dirs[@]}" <<<"$scans")" || grc=$?
  if (( grc > 0 )); then echo "x ios-compare: the comparison failed (perl exit $grc)"; return 2; fi
  while IFS=$'\t' read -r rule f ln label text basis; do
    [[ -z "$rule" ]] && continue
    [[ "$ln" == - ]] && ln=""
    _scan_emit "$rule" "$f" "$ln" "$label" "$text" "$basis"
  done <<<"$out"

  echo "   not built: ios-compare reads tracked files and ios-scan results; nothing ran in Xcode"
  (( ignored > 0 )) && echo "   ignored: $ignored finding(s) listed in $ignore"
  [[ -n "$since" ]] && _ui_since "$since" "$marks" IOS "J-|D-" "$ignore"
  if (( hits == 0 )); then echo "ok ios-compare: no candidates"; return 0; fi
  echo "x ios-compare: $hits candidate(s) in $(wc -w <<<"$cats" | tr -d ' ') rule(s); confirm each before reporting"
  return 1
}
