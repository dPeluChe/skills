# shellcheck shell=bash
# ios-compare: layer 1 of ios-review's BLUEPRINT and WORKSPACE modes. Compares sibling app repos
# (and the template they came from) by what each tracks: conventions with nothing enforcing them,
# tooling the apps added or dropped, findings inherited from the template or fixed in one app
# only, and Swift files duplicated across apps. Read-only; exit 0 none, 1 hits, 2 not run.

# Reads repo dirs from @ARGV (first one the blueprint when IOSC_BP=1) and ios-scan hits as
# repo<TAB>rule<TAB>path on STDIN; prints rule<TAB>repo:path<TAB>line<TAB>label<TAB>text<TAB>basis.
# shellcheck disable=SC2016  # perl code, not shell
_IOSC_PL='
use strict; use warnings; use Digest::SHA qw(sha1_hex);
my @dirs = @ARGV; my $bp = $ENV{IOSC_BP} ? shift @dirs : undef; my @apps = @dirs;
sub lbl { my $d = shift; $d =~ s{/+$}{}; (split m{/}, $d)[-1] }
sub slurp { open my $h, "<", $_[0] or return ""; local $/; my $t = <$h>; $t // "" }
my (%name, %files);
for my $d (grep { defined } $bp, @apps) {
  my $y = slurp("$d/project.yml"); $name{$d} = $y =~ /^name:\s*["\x27]?([\w.-]+)/m ? $1 : lbl($d);
  open my $p, "-|", "git", "-C", $d, "-c", "core.quotePath=false", "ls-files" or die "git: $!";
  $files{$d} = [grep { -f "$d/$_" } map { chomp; $_ } <$p>];
}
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
my (%hit, %by);
while (<STDIN>) { chomp; my ($r, $rule, $p) = split /\t/; next unless defined $p && $p ne "(project)";
  my ($d) = grep { lbl($_) eq $r } grep { defined } $bp, @apps; next unless $d; $hit{"$rule|" . norm($d, $p)}{$d} = $p }
my $lines = sub { my ($d, $f) = @_; my %l = map { $_ => 1 } grep { length } map { s/^\s+|\s+$//gr } split /\n/, norm($d, slurp("$d/$f")); \%l };
my $sim = sub { my $l1 = $lines->($_[0], $_[1]); my $l2 = $lines->($_[2], $_[3]);
  my $both = grep { $l2->{$_} } keys %$l1; my $any = keys(%$l1) + keys(%$l2) - $both; $any && $both / $any >= 0.5 };
my %has; for my $d (@apps) { $has{$d}{norm($d, $_)} = $_ for @{ $files{$d} } }
for my $k (sort keys %hit) { my ($rule, $np) = split /\|/, $k, 2; my $h = $hit{$k};
  my @open = grep { $h->{$_} } @apps;
  if ($bp && $h->{$bp} && @open) {
    out("IOS-24", $bp, $h->{$bp}, "", "inherited from the blueprint: $rule open here and in " . join(", ", map { lbl($_) } @open), "fix it in the template, then in each app", "inherited-$rule");
    next }
  # drift only for rules about the line itself, between copies that are still mostly the same file
  next unless $rule =~ /^IOS-(?:0[1-69]|1[234])$/ && @open;
  my @fixed = grep { !$h->{$_} && $has{$_}{$np} && $sim->($open[0], $h->{$open[0]}, $_, $has{$_}{$np}) } @apps; next unless @fixed;
  out("IOS-26", $open[0], $h->{$open[0]}, "", "rule drift: $rule open in " . join(", ", map { lbl($_) } @open) . ", fixed in " . join(", ", map { lbl($_) } @fixed), "compare the fixed copy", "drift-$rule");
}

# IOS-25 Swift files of 15+ code lines identical across apps and not in the template, one per folder
my (%bph, %dup);
my $hash = sub { my ($d, $f) = @_; my @l = grep { length && !m{^//} } map { s/^\s+|\s+$//gr } split /\n/, norm($d, slurp("$d/$f"));
  @l >= 15 ? sha1_hex(join "\n", @l) : undef };
if ($bp) { for (grep { /\.swift$/ } @{ $files{$bp} }) { my $x = $hash->($bp, $_); $bph{$x} = 1 if $x } }
my %by_h;
for my $d (@apps) { for my $f (grep { /\.swift$/ } @{ $files{$d} }) { my $x = $hash->($d, $f) or next; next if $bph{$x}; push @{ $by_h{$x} }, [$d, $f] } }
for my $x (sort keys %by_h) { my @c = @{ $by_h{$x} }; my %r = map { $_->[0] => 1 } @c; next if keys %r < 2;
  my ($dir) = norm($c[0][0], $c[0][1]) =~ m{^(.*)/}; $dir //= ".";
  my $set = join(", ", map { lbl($_) } grep { $r{$_} } @apps); push @{ $dup{"$dir\t$set"} }, $c[0] }
for my $k (sort keys %dup) { my ($dir, $set) = split /\t/, $k; my @c = @{ $dup{$k} };
  my ($p) = $c[0][1] =~ m{^(.*)/}; $p //= ".";
  out("IOS-25", $c[0][0], $p, "", scalar(@c) . " Swift file(s) identical in $set" . ($bp ? " (not from the blueprint)" : ""), join(", ", map { (split m{/}, $_->[1])[-1] } @c), "dup-$dir-$set") }
'

# IOS-22: a convention the template states that nothing runs. name<TAB>rule regex<TAB>evidence
# regex (searched in lefthook, workflows, Makefile, ci_scripts, the scripts they call and the
# flowkit base hooks a remote pulls; build settings in project.yml)
_IOSC_ENF='unchecked Sendable	@unchecked Sendable	unchecked|ios-scan
force unwrap and try!	force unwrap|try!	"NeverForce(Unwrap|Try)"[[:space:]]*:[[:space:]]*true
strict concurrency	strict concurrency	SWIFT_STRICT_CONCURRENCY[^A-Za-z]+complete
warnings are errors	warnings (are|as) errors	SWIFT_TREAT_WARNINGS_AS_ERRORS[^A-Za-z]+YES
no fixed font sizes	font\(\.system\(size	font\\?\(\\?\.system|ios-scan
strings translated	xcstrings	check-localizations|xcstrings|[^A-Za-z]l10n
file size limit	under [0-9]+ lines	wc -l|loc-health|loc-warning|file_length|max[_-]?lines
views never import SwiftData	never import SwiftData	import SwiftData
conventional commits	[Cc]onventional commits	commit-msg|commitlint|[Cc]onventional'

_iosc_conventions() { # $1 blueprint dir, $2 its label; emits IOS-22, prints the coverage line
  local d="$1" conv="" f run="" name re ev ln text n=0 ok=0
  for f in docs/CONVENTIONS.md AGENTS.md CLAUDE.md; do [[ -f "$d/$f" ]] && { conv="$f"; break; }; done
  if [[ -z "$conv" ]]; then echo "   conventions: none found in $2 (docs/CONVENTIONS.md, AGENTS.md, CLAUDE.md)"; return 0; fi
  for f in lefthook.yml Makefile .github/workflows/*.yml .github/workflows/*.yaml ci_scripts/*.sh; do
    [[ -f "$d/$f" ]] && run+="$(<"$d/$f")"$'\n'
  done
  for f in "$d"/scripts/*; do [[ -f "$f" && "$run" == *"${f##*/}"* ]] && run+="$(<"$f")"$'\n'; done
  [[ "$run" == *"hooks/lefthook-base.yml"* && -f "$SCRIPT_DIR/../hooks/lefthook-base.yml" ]] && run+="$(<"$SCRIPT_DIR/../hooks/lefthook-base.yml")"
  [[ -f "$d/project.yml" ]] && run+="$(<"$d/project.yml")"
  if [[ -f "$d/.swift-format" && "$run" == *"swift-format lint"* ]]; then run+="$(<"$d/.swift-format")"; fi
  while IFS=$'\t' read -r name re ev; do
    text="$(grep -nE -m1 -- "$re" "$d/$conv" 2>/dev/null)" || continue
    n=$((n + 1)); ln="${text%%:*}"; text="${text#*:}"
    if [[ "$run" =~ $ev ]]; then ok=$((ok + 1)); continue; fi
    _scan_emit IOS-22 "$2:$conv" "$ln" "convention not enforced: $name (no hook, CI step or build setting runs it)" "$text" "conv-$name"
  done <<<"$_IOSC_ENF"
  echo "   conventions: $2/$conv, $n rule(s) with a known check, $ok enforced"
}

run_ios_compare() { # [--blueprint <dir>] [--since <report.md>] <app-dir>...
  local bp="" since="" d
  local -a apps=()
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --blueprint) _need_val ios-compare "$@" || return 2; bp="$2"; shift 2 ;;
      --since) _need_val ios-compare "$@" || return 2; since="$2"; shift 2 ;;
      -?*) echo "x ios-compare: unknown flag: $1 (usage: flowkit ios-compare [--blueprint <dir>] [--since <report.md>] <app-dir>...)" >&2; return 2 ;;
      *) apps+=("$1"); shift ;;
    esac
  done
  if [[ -n "$since" ]]; then
    [[ "$since" == /* ]] || since="$PWD/$since"
    [[ -f "$since" ]] || { echo "x ios-compare: --since report not found: $since" >&2; return 2; }
  fi
  if (( ${#apps[@]} + (${#bp} > 0) < 2 )); then
    echo "x ios-compare: needs two repos: --blueprint <dir> <app>, or two or more apps" >&2; return 2
  fi
  local -a dirs=() labels=()
  for d in ${bp:+"$bp"} "${apps[@]}"; do
    d="$(git -C "$d" rev-parse --show-toplevel 2>/dev/null)" || { echo "x ios-compare: not a git repo: $d" >&2; return 2; }
    [[ " ${labels[*]-} " == *" ${d##*/} "* ]] && { echo "x ios-compare: two repos named ${d##*/}" >&2; return 2; }
    dirs+=("$d"); labels+=("${d##*/}")
  done
  local off=0; [[ -n "$bp" ]] && off=1
  echo "-- ios-compare (${bp:+blueprint ${labels[0]}, }apps: ${labels[*]:off})"

  # shellcheck disable=SC2034  # _scan_emit (ui-scan.sh) reads and updates these
  {
    local ignore=".ios-review/ignore.md" ign="" ignored=0 hits=0 cats=" " seen=$'\n' keys=$'\n' marks=""
    local fmt='  %-15s %-58s %s | %s\n'
    if [[ -f "$ignore" ]]; then ign="$(cat "$ignore")"; fi
  }
  [[ -n "$bp" ]] && _iosc_conventions "${dirs[0]}" "${labels[0]}"

  local scans="" i out rule f ln label text basis grc=0
  for i in "${!dirs[@]}"; do
    out="$(cd "${dirs[i]}" && run_ios_scan . 2>/dev/null)" || true
    while IFS= read -r ln; do
      [[ "$ln" =~ ^\ \ (IOS-[0-9]+)-[0-9a-f]{6}[[:space:]]+([^[:space:]]+) ]] || continue
      scans+="${labels[i]}"$'\t'"${BASH_REMATCH[1]}"$'\t'"${BASH_REMATCH[2]%:*}"$'\n'
    done <<<"$out"
  done
  out="$(IOSC_BP=$(( ${#bp} > 0 )) perl -e "$_IOSC_PL" -- "${dirs[@]}" <<<"$scans")" || grc=$?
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
