# shellcheck shell=bash
# shellcheck disable=SC2154,SC2016  # globals come from install.sh; the single-quoted blocks are perl
# ui-checks: what ui-scan cannot decide from one line. Two kinds of pass, both candidates only:
# sets of "file:line" that clear a hit (a focus style further down, a scroller that takes focus)
# and rows shaped like _ui_media's ("file<TAB>line<TAB>id<TAB>label<TAB>basis<TAB>text").

# css_rules(text, cb): cb(selector, body, offset of body, condition) per rule, nesting resolved (`&`);
# the condition is the @media, @supports and @container around it, empty for none.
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
        else { $st[-1][1] .= $seg . ";" if @st; if ($c eq "}" && @st) { my $r = pop @st;
          $cb->(@$r, join "|", map { lc $_->[0] } grep { $_->[0] =~ /^@(media|supports|container)\b/i && $_->[0] !~ /^@media (all|screen)$/i } @st) if $r->[0] !~ /^@/ } }
        $from = $i + 1 } } }
  sub line_of { 1 + (substr($_[0], 0, $_[1]) =~ tr/\n//) }'

# paints(property, value): whether it shows anything. A transparent or alpha zero color, a zero size and none do not.
# focus_look(body): what a rule leaves for the focus: its outline ("none", "shown" or "") with !important, and another style
_UI_PL_PAINT='sub paints { my ($p, $v) = @_; $v =~ s/!\s*important//i; $v =~ s/^\s+|\s+$//g; return 0 if $v eq "";
    my $n = qr/0*\.?0+%?/; my $fn = qr/\b(?:rgb|hsl)a?|\b(?:hwb|(?:ok)?(?:lab|lch)|color)/i; my $arg = qr/(?:[^(),\/]|\([^()]*\))+/;
    for my $one ($p eq "box-shadow" ? split(/,(?![^(]*\))/, $v) : $v) {
      my $clear = $one =~ s/\btransparent\b|$fn\((?:[^()]|\([^()]*\))*\/\s*$n\s*\)|$fn\((?:$arg,|$arg,$arg,$arg,)\s*$n\s*\)|#(?:[0-9a-f]{3}0|[0-9a-f]{6}00)\b//gi;
      if ($p =~ /^background/) { return 1 if $one =~ s/\bnone\b//gir =~ /\S/; next }
      next if $one =~ /(?<![\w-])(?:none|hidden)(?![\w-])/i && $one !~ /\(/;
      my $sizes = () = $one =~ /(?<![\w#.(-])-?[\d.]+(?:[a-z]+|%)?(?![\w(])/gi; my $some = $one =~ /(?<![\w#-])-?(?:\d*\.)?0*[1-9]/;
      next if $sizes && !$some && $one !~ /\b(?:var|calc|min|max|clamp)\(/i;
      next if $clear && $one =~ /^(?:\s|,|-?[\d.]+(?:[a-z]+|%)?(?![\w(])|\b(?:inset|solid|dashed|dotted|double|auto|groove|ridge|outset|thin|medium|thick|underline)\b)*$/i;
      return 1 }
    0 }
  sub focus_look { my ($body) = @_; my (%last, %imp); my $alt = 0;
    while ($body =~ /(?:^|;)\s*([\w-]+)\s*:([^;]*)/g) { my ($p, $v) = (lc $1, $2); my $i = $v =~ /!\s*important/i ? 1 : 0;
      next if !$i && ($imp{$p} || $p =~ /^outline-(?:color|style|width)$/ && $imp{outline}); $last{$p} = $v; $imp{$p} = $i;
      if ($p eq "outline") { $imp{"outline-$_"} && !$i or delete $last{"outline-$_"} for qw(color style width) } }
    for my $p (keys %last) { $alt = 1 if $p =~ /^(?:box-shadow|border(?:-(?!radius)[a-z]+)*|background(?:-color)?|text-decoration)$/ && $p !~ /radius/ && paints($p, $last{$p}) }
    $alt = 1 if $body =~ /\@apply\b[^;]*?(?<![\w:-])(?:ring|border|shadow|bg|underline)(?!-(?:0|none|transparent)\b)\b/i;
    my @long = grep { defined $last{"outline-$_"} } qw(color style width); my $line = $last{outline};
    $line =~ s/\btransparent\b//i if defined $line && defined $last{"outline-color"}; # each longhand left here comes after the shorthand
    my $o = defined $line ? ((paints("outline", $line) || defined $last{"outline-style"}) && !(grep { !paints("outline", $last{"outline-$_"}) } @long) ? "shown" : "none") : (grep { defined $last{"outline-$_"} && paints("outline", $last{"outline-$_"}) } qw(color style width)) ? "shown" : "";
    ($o, $imp{outline} // (grep { $imp{"outline-$_"} } qw(color style width)) ? 1 : 0, $alt) }'

_ui_css_focus() { # style files -> "file:line" of an outline removed by a rule whose focus style is elsewhere in the file
  perl -0777 -ne "$_UI_PL_CSS$_UI_PL_PAINT"'
    next unless /outline/i; my $f = $_; my (@gone, %has);
    # zero is the whole width: 0.125rem and the 0 of "0 0 2px" are not
    my $no = qr/(?:none|transparent)\b|0(?:px|r?em)?(?=\s*(?:[;!}]|$)|\s+[a-z])/i;
    my $gone = qr/outline\s*:\s*(?:$no)|(?<![\w:-])outline-none\b/i;
    my $weight = sub { my $s = $_[0]; my $w = 0; $s =~ s/:where\([^)]*\)//g; $w += 10000 while $s =~ s/#[\w-]+//;
      $w += 100 while $s =~ s/\[[^\]]*\]|\.[\w-]+|(?<!:):[\w-]+(?:\([^)]*\))?//; $w++ while $s =~ /[a-z][\w-]*/gi; $w };
    # a template of styled-components is not read, but a rule on one line shows its whole focus style
    if ($ARGV !~ /\.(css|scss)$/) { my $n = 0;
      for my $l (split /\n/, $f) { $n++; next unless $l =~ /:focus/; $l =~ s/\$(\{(?:[^{}]|(?1))*\})/x/g;
        while ($l =~ /(:focus[^{}]*)\{([^{}]*)\}/g) { my ($q, $b) = ($1, "$2;"); my ($o, undef, $alt) = focus_look($b);
          if ($b =~ $gone && ($q =~ /:not\(\s*:focus-visible\s*\)/ || $alt || $o eq "shown")) { print "$ARGV:$n\n"; last } } } }
    css_rules($f, $ARGV, sub { my ($sel, $body, $at, $when) = @_;
      my ($o, $oimp, $alt) = focus_look($body); my $ring = $o eq "shown";
      for my $one (split /\s*,\s*/, $sel) {
        (my $base = $one) =~ s/:focus(-visible|-within)?\b//g; $base =~ s/:not\(\s*\)//g; $base =~ s/\s+$//; $base = "" if $base eq "*";
        push @{ $has{$base} }, [$at, $when, $alt, $oimp, $weight->($one)] if $one =~ /:focus/ && ($ring || $alt);
        push @gone, [$one, $base, $at, $when, $1, $weight->($one), $ring] if $body =~ /(?:^|;)\s*(?:outline\s*:\s*(?:$no)|\@apply\b[^;]*?(?<![\w:-])outline-none\b)([^;]*)/i } });
    my %open; my %lines;
    for my $g (@gone) { my ($one, $base, $at, $when, $imp, $w, $ring) = @$g;
      # a focus style clears it when it always applies where the outline goes, and the cascade lets it win;
      # one that is not an outline (a shadow, a border) is not touched by outline: none
      my $ok = grep { my ($hat, $hwhen, $alt, $himp, $hw) = @$_;
        index($when, $hwhen) == 0 && ($alt || ($imp =~ /important/i ? $himp : $himp || $hw > $w || ($hw == $w && $hat > $at)))
      } @{ $has{$base} // [] }, $base eq "" ? () : @{ $has{""} // [] };
      $ok = 1 if $ring; # a later outline of the same rule
      $ok = 1 if $one =~ /:not\(\s*:focus-visible\s*\)/; # only for the mouse: the keyboard keeps its ring
      while (substr($f, $at, 4000) =~ /$gone/g) { my $l = line_of($f, $at + $-[0]); $lines{$l} = 1; $open{$l} = 1 unless $ok; last } }
    print "$ARGV:$_\n" for grep { !$open{$_} } sort { $a <=> $b } keys %lines;' "$@"
}

_ui_css_scrollers() { # files -> "file:line<TAB>ok|unknown" per overflow-x rule in CSS, by the elements that use its classes
  perl -0777 -e "$_UI_PL_TAGS$_UI_PL_CSS"'
    my (@rule, %want, %use); my @files = @ARGV; my %text;
    for my $p (@files) { open my $h, "<", $p or next; local $/; $text{$p} = <$h>; }
    for my $p (@files) { next unless ($text{$p} // "") =~ /overflow-x/i;
      css_rules($text{$p}, $p, sub { my ($sel, $body, $at) = @_; return unless $body =~ /overflow-x\s*:\s*(auto|scroll)/i;
        my @cls = map { /\.([\w-]+)[^.\s]*$/ ? $1 : "" } split /\s*,\s*/, $sel; $want{$_} = 1 for grep { $_ ne "" } @cls;
        my $off = substr($text{$p}, $at, 4000) =~ /overflow-x\s*:/i ? $-[0] : 0;
        push @rule, [$p . ":" . line_of($text{$p}, $at + $off), @cls] }) }
    exit 0 unless @rule;
    my $want = join "|", map { quotemeta } keys %want;
    for my $p (@files) { next if $want eq "" || ($text{$p} // "") !~ /(?<![\w-])(?:$want)(?![\w-])/;
      each_tag($text{$p}, sub { my ($s, $tag) = @_; my %in; return unless $tag =~ /class/;
        $in{$1} = 1 while $tag =~ /(?<![\w-])($want)(?![\w-])/g;
        for (keys %in) { $use{$_}[0]++; $use{$_}[1]++ if $tag =~ /tab-?index\s*=\s*["\x27{]*\s*0/i } }) }
    # one class of the list with an element that takes no focus is a trap, whatever the others do
    for my $r (@rule) { my ($at, @cls) = @$r; my ($trap, $unknown) = (0, 0);
      for (@cls) { my ($n, $good) = @{ $use{$_} // [] }; if (!$n) { $unknown++ } elsif (($good // 0) < $n) { $trap++ } }
      print "$at\t" . ($unknown ? "unknown" : "ok") . "\n" unless $trap }' "$@"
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
    my $arrows = $f =~ /["\x27`]Arrow(?:Left|Right|Up|Down)["\x27`]|\bArrow(?:Left|Right|Up|Down)\s*:|keydown\.(?:left|right|up|down)|keyCode\s*={2,3}\s*(?:3[7-9]|40)|KeyboardSensor|[Rr]ovingFocus|useRoving/;
    # the handlers of an element: one that reads the key here, with no arrow in the file, is about something else
    # (Escape closes); one from another file can do anything. For a drag, Enter or the space bar will do.
    my $moves = sub { my ($s, $tag, $any) = @_; return 1 if $arrows; my ($n) = $tag =~ /^<([\w.]+)/; my $all = $tag;
      if ($tag !~ m{/>$}) { my $d = 1; pos($f) = $s + length $tag; while ($d && $f =~ m{<(/?)\Q$n\E(?![\w.])}g) { $d += $1 ? -1 : 1 } $all = substr($f, $s, (pos($f) // length $f) - $s) }
      my @h; push @h, $2 // $3 while $all =~ /(?:onKey(?:Down|Up)|\@key(?:down|up)[\w.]*|on:key(?:down|up))\s*=\s*\$?(?:(\{((?:[^{}]|(?1))*)\})|["\x27]([^"\x27]*))/g;
      push @h, $1 while $f =~ /addEventListener\(\s*["\x27]key(?:down|up)["\x27]\s*,\s*(\w+)/g;
      for my $h (@h) { if ($h =~ /^\s*(\w+)\s*$/) { my $name = $1; return 1 unless $f =~ /\b(?:const|let|var|function)\s+$name\b(.{0,600})/s; $h = $1 =~ s/\n(?:export|const|let|var|function)\b.*//sr }
        if ($h =~ /\b(?:key|code|keyCode|which)\b/) { return 1 if $any && $h =~ /Enter|Space|["\x27] ["\x27]/; next }
        # with no key read, only a handler that gives the event to somebody else can move anything
        return 1 unless $h =~ /\(\s*(\w*)[^()]*\)\s*(?::[^={]*)?=>|\b(\w+)\s*=>|^\s*\(\s*(\w*)[^()]*\)/; my $e = $1 // $2 // $3; my $do = substr($h, $+[0]);
        return 1 if $e ne "" && $do =~ /[(,]\s*$e\s*[,)]/ }
      0 };
    each_tag($f, sub { my ($s, $tag) = @_; my $l = sub { 1 + (substr($f, 0, $s + $_[0]) =~ tr/\n//) };
      # hidden at rest, and holding more than an icon: a dimmed control or a bare tint is not lost content
      if ($tag =~ m{(group|peer)-hover(?:/[\w-]+)?:(block|flex|grid|inline(?:-\w+)?|visible|opacity-100)(?![\w-])}) { my ($k, $at, $to) = ($&, $-[0], $2);
        my $rest = $to eq "opacity-100" ? "opacity-0" : $to eq "visible" ? "invisible" : "hidden";
        return if $tag !~ /(?<![\w:-])$rest(?![\w-])/ || $tag =~ m{/>$};
        my ($n) = $tag =~ /^<([\w.]+)/; my $from = $s + length $tag; my $end = index($f, "</$n>", $from);
        (my $in = $end < 0 ? "x" : substr($f, $from, $end - $from)) =~ s{\{/\*.*?\*/\}|<!--.*?-->|<svg\b.*?</svg>|<\w*(Icon|Spinner)\b[^>]*/>|<(span|i)\b[^>]*></\2>}{}gs;
        return if $in =~ /^\s*$/;
        $row->($l->($at), "UI-48", "shown only on hover", $k, $tag) unless $tag =~ m{(group|peer)-focus(-within|-visible)?(/[\w-]+)?:|(^|[\s"\x27`])focus(-within|-visible)?:|aria-hidden} }
      if ($tag =~ /role\s*=\s*["\x27{]*\s*(tablist|radiogroup)\b/i) { my ($at, $k) = ($-[0], $1); $row->($l->($at), "UI-50", "custom $k without arrow keys", lc $k, $tag) unless $moves->($s, $tag) }
      if ($tag =~ /\sdraggable(?!\s*=\s*(\{\s*false|["\x27]false))(?=[\s=>\/])/ && $tag !~ /^<(img|a|Image)\b/) { my $at = $-[0]; $row->($l->($at + 1), "UI-51", "drag with no keyboard way", "draggable", $tag) unless $moves->($s, $tag, 1) }
    }) if $f =~ /-hover|tablist|radiogroup|draggable/' "$@"
}

_ui_markup() { # UI-54 a string that goes into the page as markup, unless it is written right there
  perl -0777 -ne '
    my $f = $_; my $lit = qr/(["\x27])(?:\\.|(?!\1)[^\\\n])*\1|`(?:\\.|[^`\\\$]|\$(?!\{))*`/;
    my $gap = qr{(?:\s|//[^\n]*|/\*.*?\*/)*+}s;
    while ($f =~ /__html["\x27]?\s*:\s*|dangerouslySetInnerHTML\s*=\s*\{(?!\s*\{)\s*|\.(?:inner|outer)HTML\s*\+?=(?![=>])\s*|\binnerHTML\s*=\s*\{\s*|\[(?:inner|outer)HTML\]\s*=\s*["\x27]\s*|\bv-html\s*=\s*["\x27]\s*|\bset:html\s*=\s*\{?\s*|\{\@html\s+|\.insertAdjacentHTML\(\s*[^,()]+,\s*/g) {
      my ($at, $end) = ($-[0], $+[0]); my $from = rindex($f, "\n", $at) + 1; my $to = index($f, "\n", $at); $to = length $f if $to < 0;
      my $line = substr($f, $from, $to - $from); next if $line =~ m{^\s*(//|\*|/\*|\{/\*|<!--)};
      # a literal with nothing joined to it, on its line or on the next one
      next if substr($f, $end) =~ /^$lit((?:$gap)(?:as\s+\w+$gap)?+)(?!\+(?!\+)|[.?\[(`&|])(.?)/s && ($2 =~ m{\n} || $3 =~ /^[;,)\]}"\x27]?$/);
      my ($api) = substr($f, $at, $end - $at) =~ /([\w:\@-]*html)/i;
      (my $value = substr($f, $end, 60)) =~ s/\n\s*(?=[.+?])/ /g; $value =~ s/[\n;].*//s; $line =~ s/\s+/ /g;
      print "$ARGV\t", 1 + (substr($f, 0, $at) =~ tr/\n//), "\tUI-54\tstring inserted as markup: where does it come from, what sanitizes it\t$api $value\t$line\n" }' "$@"
}

_ui_package() { # $1 = file -> pkg: the folder of its nearest package.json, . for the root
  pkg="$1"
  while [[ "$pkg" == */* ]]; do pkg="${pkg%/*}"; [[ -f "$pkg/package.json" ]] && return; done
  pkg=.
}

_ui_desktop() { # packages that only run in a native window: Tauri without its phone targets, or Electron
  local f pkg; local -a all=()
  { while IFS= read -r f; do
      case "$f" in
        *package.json) all+=("$f") ;;
        */*) [[ ! -d "${f%/*}/gen/android" && ! -d "${f%/*}/gen/apple" ]] && { _ui_package "${f%/*}"; echo "$pkg"; } ;;
      esac
    done < <(_ui_ls '*tauri.conf.json' '*package.json')
    while IFS= read -r f; do _ui_package "$f"; echo "$pkg"; done \
      < <((( ${#all[@]} == 0 )) || _ui_batch grep -lsE '"electron"[[:space:]]*:' :: "${all[@]}"); } | sort -u
}

_ui_titled() { # files -> the ones that set a title; metadata with only a description or icons does not
  perl -0777 -ne '
    s{<svg\b.*?</svg>|/\*.*?\*/|(?<![:"\x27`])//[^\n]*}{}gs; s/["\x27]title["\x27]\s*:/title:/g; my $top = sub { my $o = $_[0]; $o =~ s/(["\x27`])(?:\\.|(?!\1).)*\1/""/gs; $o =~ s/^\{|\}$//g; 1 while $o =~ s/\{[^{}]*\}//g; $o =~ /(?<![\w.])title\b|\.\.\./ };
    my $ok = /document\.title|<title[>{ ]/ || /export\s*\{[^}]*\b(?:metadata|generateMetadata)\b/;
    if (!$ok && /\bgenerateMetadata\b\s*(?:=\s*(?:async\s*)?)?(.*)/s) { my $g = $1; my $n = 0;
      # only what it returns: an object needs its own title, and anything else may bring one
      if ($g =~ /^(\((?:[^()]|(?1))*\)|\w+)\s*(?::[^{=]*)?(?:=>\s*)?(\(\s*)?(\{(?:[^{}]|(?3))*\})/) { my ($arrow, $b) = ($2, $3);
        if ($arrow) { $n = 1; $ok = 1 if $top->($b) }
        else { while ($b =~ /\breturn\b\s*(?:(\{(?:[^{}]|(?1))*\})|(\S))/g) { $n++; $ok = 1 if defined $2 || $top->($1) } } }
      $ok = 1 unless $n }
    while (!$ok && /\bmetadata\b[^=\n;(]*=(?!=)\s*(?:(\{(?:[^{}]|(?1))*\})|(\S))/g) { $ok = 1 if defined $2 || $top->($1) }
    print "$ARGV\n" if $ok' "$@"
}

_ui_untitled_routes() { # page files of a Next.js app folder that end up with the root layout's title
  local f d i top titled own
  local -a pages=() tops=() sib=() heads=()
  for f in "$@"; do
    [[ "$f" =~ ^(.*/)?app/(.+/)?page\.(tsx|jsx|js|ts)$ ]] || continue
    top="${BASH_REMATCH[1]}app"; d="${f%/*}"
    [[ "$d" == "$top" || "$d" == *"/@"* || "$d" == *"/(."* ]] && continue
    pages+=("$f"); tops+=("$top"); sib+=("$d"/*.tsx "$d"/*.jsx "$d"/*.ts "$d"/*.js)
    while [[ "$d" == "$top"/* ]]; do heads+=("$d"/layout.* "$d"/head.*); d="${d%/*}"; done
  done
  (( ${#pages[@]} )) || return 0
  # one pass for each: folders whose page or its neighbors set a title, and titled layouts
  own=$'\n'"$({ _ui_batch grep -lsE 'redirect\(' :: "${sib[@]}" || true; _ui_batch _ui_titled :: "${sib[@]}" 2>/dev/null || true; } | sed 's|/[^/]*$||')"$'\n'
  titled=$'\n'"$({ _ui_batch _ui_titled :: "${heads[@]}" 2>/dev/null || true; } | sed 's|/[^/]*$||')"$'\n'
  for (( i = 0; i < ${#pages[@]}; i++ )); do
    d="${pages[i]%/*}"; [[ "$own" == *$'\n'"$d"$'\n'* ]] && continue
    while [[ "$d" == "${tops[i]}"/* && "$titled" != *$'\n'"$d"$'\n'* ]]; do d="${d%/*}"; done
    [[ "$d" == "${tops[i]}" ]] && printf '%s\n' "${pages[i]}"
  done
  return 0
}
