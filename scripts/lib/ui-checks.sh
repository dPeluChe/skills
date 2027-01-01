# shellcheck shell=bash
# shellcheck disable=SC2154,SC2016  # globals come from install.sh; the single-quoted blocks are perl
# ui-checks: what ui-scan cannot decide from one line. Two kinds of pass, both candidates only:
# sets of "file:line" that clear a hit (a focus style further down, a scroller that takes focus)
# and rows shaped like _ui_media's ("file<TAB>line<TAB>id<TAB>label<TAB>basis<TAB>text").

# css_rules(text, cb): cb(selector, body, offset of body) per rule, nesting resolved (`&`).
# In a component file only what is inside <style> counts.
_UI_PL_CSS='sub css_rules { my ($t, $file, $cb) = @_;
    if ($file !~ /\.(css|scss)$/) { my $k = ""; my $p = 0;
      while ($t =~ m{<style\b[^>]*>(.*?)</style>}gsi) { my ($s, $e) = ($-[1], $+[1]); $k .= (substr($t, $p, $s - $p) =~ s/[^\n]/ /gr) . substr($t, $s, $e - $s); $p = $e }
      return if $k eq ""; $t = $k }
    $t =~ s{(/\*.*?\*/)}{my $c = $1; $c =~ s/[^\n]/ /g; $c}gse; $t =~ s{(^|\s)//[^\n]*}{my $c = $&; $c =~ s/[^\n]/ /g; $c}ge if $file =~ /\.scss$/;
    my @st; my $from = 0;
    for (my $i = 0; $i < length $t; $i++) { my $c = substr($t, $i, 1);
      if ($c eq ";" || $c eq "{" || $c eq "}") {
        my $seg = substr($t, $from, $i - $from);
        if ($c eq "{") { $seg =~ s/^\s+|\s+$//g; $seg =~ s/\s+/ /g; my ($par) = grep { $_ !~ /^@/ } map { $_->[0] } reverse @st;
          if ($seg !~ /^@/ && defined $par) { $seg = join ", ", map { my $x = $_; $x =~ /&/ ? $x =~ s/&/$par/gr : "$par $x" } split /\s*,\s*/, $seg }
          push @st, [$seg, "", $i + 1] }
        else { $st[-1][1] .= $seg . ";" if @st; if ($c eq "}" && @st) { my $r = pop @st; $cb->(@$r) if $r->[0] !~ /^@/ } }
        $from = $i + 1 } } }
  sub line_of { 1 + (substr($_[0], 0, $_[1]) =~ tr/\n//) }'

_ui_css_focus() { # style files -> "file:line" of an outline removed by a rule whose focus style is elsewhere in the file
  perl -0777 -ne "$_UI_PL_CSS"'
    next unless /outline/i; my $f = $_; my (@gone, %has, $global);
    my $vis = qr/(?:^|;)\s*(?:outline(?:-(?:color|style|width))?\s*:\s*(?!none|0\b)|box-shadow\s*:\s*(?!none)|border(?:-[a-z]+)*\s*:\s*(?!none|0\b)|background(?:-color)?\s*:|text-decoration\s*:\s*(?!none))/i;
    css_rules($f, $ARGV, sub { my ($sel, $body, $at) = @_;
      for my $one (split /\s*,\s*/, $sel) {
        (my $base = $one) =~ s/:focus(-visible|-within)?\b//g; $base =~ s/:not\(\s*\)//g; $base =~ s/\s+$//;
        if ($one =~ /:focus/ && $body =~ $vis) { $base =~ /^\*?$/ ? ($global = 1) : ($has{$base} = 1) }
        push @gone, [$one, $base, $at, $body] if $body =~ /(?:^|;)\s*outline\s*:\s*(none|0)\b/i } });
    my %open; my %lines;
    for my $g (@gone) { my ($one, $base, $at, $body) = @$g;
      # a bare :focus-visible rule wins over a type or one-class selector, not over a stronger one
      my $ok = $has{$base} || ($global && $one !~ /:focus|#/ && (() = $one =~ /[.\[]/g) < 2);
      while (substr($f, $at, 4000) =~ /outline\s*:\s*(?:none|0)\b/gi) { my $l = line_of($f, $at + $-[0]); $lines{$l} = 1; $open{$l} = 1 unless $ok; last } }
    print "$ARGV:$_\n" for grep { !$open{$_} } sort { $a <=> $b } keys %lines;' "$@"
}

_ui_css_scrollers() { # files -> "file:line<TAB>ok|unknown" per overflow-x rule in CSS, by the elements that use its class
  perl -0777 -e "$_UI_PL_TAGS$_UI_PL_CSS"'
    my (%rule, %use); my @files = @ARGV; my %text;
    for my $p (@files) { open my $h, "<", $p or next; local $/; $text{$p} = <$h>; }
    for my $p (@files) { next unless ($text{$p} // "") =~ /overflow-x/i;
      css_rules($text{$p}, $p, sub { my ($sel, $body, $at) = @_; return unless $body =~ /overflow-x\s*:\s*(auto|scroll)/i;
        my ($cls) = map { /\.([\w-]+)[^.\s]*$/ ? $1 : () } split /\s*,\s*/, $sel;
        my $off = substr($text{$p}, $at, 4000) =~ /overflow-x\s*:/i ? $-[0] : 0;
        push @{ $rule{$cls // ""} }, $p . ":" . line_of($text{$p}, $at + $off) }) }
    exit 0 unless %rule;
    my $want = join "|", map { quotemeta } grep { $_ ne "" } keys %rule;
    for my $p (@files) { next if $want eq "" || ($text{$p} // "") !~ /(?<![\w-])(?:$want)(?![\w-])/;
      each_tag($text{$p}, sub { my ($s, $tag) = @_; my %in; return unless $tag =~ /class/;
        $in{$1} = 1 while $tag =~ /(?<![\w-])($want)(?![\w-])/g;
        for (keys %in) { $use{$_}[0]++; $use{$_}[1]++ if $tag =~ /tab-?index\s*=\s*["\x27{]*\s*0/i } }) }
    for my $c (keys %rule) { my ($n, $good) = @{ $use{$c} // [0, 0] }; $good //= 0;
      next if $n && $good < $n; print "$_\t" . ($n ? "ok" : "unknown") . "\n" for @{ $rule{$c} } }' "$@"
}

_ui_actions() { # files -> "file:line" of a generic label that sits in a button or a link
  perl -0777 -ne "$_UI_PL_TAGS"'
    next unless />[^<A-Za-z0-9]*(Submit|OK|Yes)\s*</i; my $f = $_; my $line = 1; my $seen = 0;
    each_tag($f, sub { my ($s, $tag) = @_; my ($n) = $tag =~ /^<([A-Za-z][\w.]*)/;
      return if $tag =~ m{/>$} || !($n =~ /^(a|button)$/ || $n =~ /(Button|Btn|Link|Action|Cancel|Confirm|Trigger|Item)$/ || $tag =~ /role\s*=\s*["\x27{]*(button|link|menuitem)/i);
      my $from = $s + length $tag; my $end = index($f, "</$n>", $from); return if $end < 0;
      my $in = substr($f, $from - 1, $end - $from + 2);
      while ($in =~ />[^<A-Za-z0-9]*(Submit|OK|Yes)\s*</gi) { print "$ARGV:", 1 + (substr($f, 0, $from - 1 + $-[1]) =~ tr/\n//), "\n" } })' "$@"
}

_ui_source_a11y() { # UI-48 shown only on hover, UI-50 custom tabs or radios, UI-51 drag with no other way, UI-52 silenced a11y rule
  perl -0777 -ne "$_UI_PL_TAGS"'
    my $f = $_; my @lines = split /\n/, $f, -1;
    my $row = sub { my ($l, $id, $label, $basis, $text) = @_; $text =~ s/\s+/ /g; print "$ARGV\t$l\t$id\t$label\t$basis\t$text\n" };
    for my $i (0 .. $#lines) { my $t = $lines[$i];
      while ($t =~ m{(?:biome-ignore(?:-all|-start)?\s+(lint/a11y(?:/\w+)?)|eslint-disable(?:-next-line|-line)?\s[^*]*?(jsx-a11y/[\w-]+)|svelte-ignore\s+(a11y[\w-]+))}g) {
        my $r = $1 // $2 // $3; $row->($i + 1, "UI-52", "accessibility lint rule silenced", $r, $t) } }
    my $keys = $f =~ /onKey(Down|Up)|\@key(down|up)|on:key(down|up)|addEventListener\(\s*["\x27]key(down|up)|KeyboardSensor|[Rr]ovingFocus|useRoving/;
    each_tag($f, sub { my ($s, $tag) = @_; my $l = sub { 1 + (substr($f, 0, $s + $_[0]) =~ tr/\n//) };
      # hidden at rest, and holding more than an icon: a dimmed control or a bare tint is not lost content
      if ($tag =~ m{(group|peer)-hover(?:/[\w-]+)?:(block|flex|grid|inline(?:-\w+)?|visible|opacity-100)(?![\w-])}) { my ($k, $at, $to) = ($&, $-[0], $2);
        my $rest = $to eq "opacity-100" ? "opacity-0" : $to eq "visible" ? "invisible" : "hidden";
        return if $tag !~ /(?<![\w:-])$rest(?![\w-])/ || $tag =~ m{/>$};
        my ($n) = $tag =~ /^<([\w.]+)/; my $from = $s + length $tag; my $end = index($f, "</$n>", $from);
        (my $in = $end < 0 ? "x" : substr($f, $from, $end - $from)) =~ s{\{/\*.*?\*/\}|<!--.*?-->|<svg\b.*?</svg>|<\w*(Icon|Spinner)\b[^>]*/>|<(span|i)\b[^>]*></\2>}{}gs;
        return if $in =~ /^\s*$/;
        $row->($l->($at), "UI-48", "shown only on hover", $k, $tag) unless $tag =~ m{(group|peer)-focus(-within|-visible)?(/[\w-]+)?:|(^|[\s"\x27`])focus(-within|-visible)?:|aria-hidden} }
      if ($tag =~ /role\s*=\s*["\x27{]*\s*(tablist|radiogroup)\b/i && !$keys) { $row->($l->($-[0]), "UI-50", "custom $1 without arrow keys", lc $1, $tag) }
      if ($tag =~ /\sdraggable(?!\s*=\s*(\{\s*false|["\x27]false))(?=[\s=>\/])/ && $tag !~ /^<(img|a|Image)\b/ && !$keys) { $row->($l->($-[0] + 1), "UI-51", "drag with no keyboard way", "draggable", $tag) }
    }) if $f =~ /-hover|tablist|radiogroup|draggable/' "$@"
}

_ui_untitled_routes() { # page files of a Next.js app folder that end up with the root layout's title
  local f d i top titled own re='generateMetadata|metadata\b.*=|document\.title|<title[>{ ]'
  local -a pages=() tops=() sib=() heads=()
  for f in "$@"; do
    [[ "$f" =~ ^(.*/)?app/(.+/)?page\.(tsx|jsx|js|ts)$ ]] || continue
    top="${BASH_REMATCH[1]}app"; d="${f%/*}"
    [[ "$d" == "$top" || "$d" == *"/@"* || "$d" == *"/(."* ]] && continue
    pages+=("$f"); tops+=("$top"); sib+=("$d"/*.tsx "$d"/*.jsx "$d"/*.ts "$d"/*.js)
    while [[ "$d" == "$top"/* ]]; do heads+=("$d"/layout.* "$d"/head.*); d="${d%/*}"; done
  done
  (( ${#pages[@]} )) || return 0
  # two greps for all of it: folders whose page or its neighbors set a title, and titled layouts
  own=$'\n'"$({ _ui_batch grep -lsE "$re|redirect\(" :: "${sib[@]}" || true; } | sed 's|/[^/]*$||')"$'\n'
  titled=$'\n'"$({ _ui_batch grep -lsE "$re" :: "${heads[@]}" || true; } | sed 's|/[^/]*$||')"$'\n'
  for (( i = 0; i < ${#pages[@]}; i++ )); do
    d="${pages[i]%/*}"; [[ "$own" == *$'\n'"$d"$'\n'* ]] && continue
    while [[ "$d" == "${tops[i]}"/* && "$titled" != *$'\n'"$d"$'\n'* ]]; do d="${d%/*}"; done
    [[ "$d" == "${tops[i]}" ]] && printf '%s\n' "${pages[i]}"
  done
  return 0
}
