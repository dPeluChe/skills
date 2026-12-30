# shellcheck shell=bash
# ios-checks: the perl that ios-scan.sh runs or splices into its pass over app Swift: #if DEBUG
# tracking, the render path of a SwiftUI view (IOS-12), credentials, ATS and mocks (IOS-29), and
# the privacy manifest of each extension target (IOS-07). Sourced before ios-scan.sh.

# dbg($line): true inside #if DEBUG. code($line): the line split into its code and its // comment.
# nb($code): the code without the braces inside its strings, for the passes that count depth.
# shellcheck disable=SC2016  # perl code, not shell
_IOS_LINE_PL='
  sub kind { $_[0] =~ /!\s*DEBUG\b/ ? "R" : $_[0] =~ /\bDEBUG\b/ ? "D" : "N" }
  sub dbg { my $l = shift;
    if ($l =~ /^\s*#if\b/) { push @if, kind($l) }
    elsif ($l =~ /^\s*#else\b/ && @if) { $if[-1] = $if[-1] eq "D" ? "R" : $if[-1] eq "R" ? "D" : "N" }
    elsif ($l =~ /^\s*#elseif\b/ && @if) { $if[-1] = kind($l) }
    elsif ($l =~ /^\s*#endif\b/) { pop @if }
    return scalar grep { $_ eq "D" } @if }
  sub code { $_[0] =~ m{^((?:[^"/]++|"(?:[^"\\]++|\\.)*+"|/(?!/))*+)//(.*)$} ? ($1, $2) : ($_[0], "") }
  sub nb { $_[0] =~ s/"((?:[^"\\]|\\.)*)"/"\"" . ($1 =~ tr|{}||dr) . "\""/ger }
'

# IOS-12: view($code, $line) walks a View struct brace by brace. A costly call counts when its
# member is a "some View", the init, or something those call; a closure that runs later (Task,
# .task, .onAppear, a Button action) and a stored property are not part of a render.
# shellcheck disable=SC2016
_IOS_VIEW_PL='
  BEGIN { $exp = qr/(?:UI|NS)Image\((?:data|contentsOf(?:File)?):|CIContext\(|(?:Date|Number|ISO8601Date|ByteCount|Measurement|DateComponents)Formatter\(\)|JSON(?:De|En)coder\(\)|Data\(contentsOf:/;
    $later = qr/(?:\bTask(?:\.detached)?\s*(?:\([^)]*\))?|\.(?:task|refreshable|fileImporter|fileExporter|dropDestination|on[A-Z]\w*)\b.*|\bButton\b(?!\s*\(action:).*|\bDispatchQueue\b.*|\b(?:action|perform|set|operation|on[A-Z]\w*|\w*[hH]andler|\w*[cC]ompletion)\s*[:=])\s*$/;
    $once = qr/\b(?:let|var)\b[^=]*=\s*$/ }
  sub view_reset { @cx = @cand = (); %root = %ref = (); $view = $seg = $mem = "" }
  sub view_end { my (%ok, $m); my @q = keys %root;
    while (defined($m = shift @q)) { push @q, keys %{ $ref{$m} || {} } unless $ok{$m}++ }
    $ok{ $_->[0] } and out("IOS-12", @$_[1 .. 3]) for @cand; view_reset() }
  sub view { my ($c, $l) = (nb($_[0]), $_[1]);
    if ($view eq "") { return unless $c =~ /\bstruct\s+(\w+)[^{]*:[^{]*\bView\b[^{]*\{/; $view = $1 }
    for my $p (split /([{}])/, $c) {
      if ($p eq "{") { push @cx, (@cx && $cx[-1]) || $seg =~ $later || (@cx == 1 && $seg =~ $once) ? 1 : 0; $seg = "" }
      elsif ($p eq "}") { pop @cx; $seg = ""; return view_end() unless @cx }
      elsif (@cx < 2) { $seg .= $p;
        $mem = defined $3 ? "init" : $1 eq "func" ? "$2(" : $2 while $p =~ /\b(func|var|enum|struct|class|actor)\s+(\w+)|(?<!\.)\b(init)\b/g;
        $root{$mem} = 1 if @cx && ($mem eq "body" || $mem eq "init" || $p =~ /\bsome\s+View\b/) }
      else { $seg .= $p; next if $cx[-1];
        $ref{$mem}{ $1 . ($2 ? "(" : "") } = 1 while $p =~ /(?:\b(?:[sS]elf\??|\Q$view\E)\.|(?<![\w.)\]?]))(\w+)(\s*\()?/g;
        push @cand, [$mem, $1, $., $l] if $p =~ /($exp)/ } }
    $seg = "" if ($seg =~ tr/(//) <= ($seg =~ tr/)//) }
'

# IOS-29 in Swift. The end of the key decides: most keys that name a token hold a count or a flag.
# A mock counts where Release code constructs it: a bare declaration is often a library's public
# test support. Files on STDIN, one pass, since a mock can be declared anywhere.
# shellcheck disable=SC2016
_IOS_SEC_PL='
  BEGIN { chomp(@ARGV = <STDIN>); $mk = qr/(?:Mock|Fake|Stub)[A-Z]\w*|[A-Z]\w*(?:Mock|Fake|Stub)/; $pv = qr/[pP]review|PREVIEW/;
    $key = qr/"(?:[^"\\]|\\.)*"|[\w.]+/;
    $flag = qr/^(?:k )?(?:has|had|have|is|are|did|does|should|shows?|hide|uses?|needs?|requires?|remember|saves?|allow|enabled?|disabled?|skip|last|max|min|num|total) /;
    $cred = qr/\b(?:pass ?words?|passwd|pass ?code|pass ?phrase|pin ?code|secrets?|jwt|bearer|credentials?|mnemonic|(?:seed|recovery) phrase|(?:\w*api|private|secret|access|auth|encryption|signing) ?keys?|(?:access|auth|refresh|session|bearer|id) ?tokens|token|(?:session|auth) ?cookies?)$/;
    $plain = qr/\b(?:device|push|apns?|fcm|voip|notification|activity|page|pagination|next|prev|previous|sync|changes?|history|cursor|continuation|resume|ubiquity|ubiquity identity|observer|cancel\w*|design|colou?r|theme|font|stop|pad|special|schema|migration|generation|version) token$/ }
  sub words { my $k = shift; $k =~ s/^"|"$//g; $k =~ s/\\\([^)]*\)//g; $k =~ s/\.(?:rawValue|key|name)$//; $k =~ s/[\W_\d]+$//;
    $k =~ s{^.*\.(?=[^.]+$)}{}; $k =~ s/([a-z0-9])([A-Z])/$1 $2/g; $k =~ s/([A-Z]+)([A-Z][a-z])/$1 $2/g; $k =~ s/[\W_]+/ /g; lc $k }
  sub cred { my $w = words(shift); return 0 if $w =~ $flag;
    for my $x ($w, $w =~ /^(.+?)(?: (?:user )?defaults| storage)? key$/ ? $1 : ()) {
      return 1 if $x =~ $cred && $x !~ $plain; return 2 if $x =~ /^(?:(?:auth|user|login|current) )?session$/ }
    0 }
  sub store { my ($n, $l, $v, $k) = @_;
    return if $v =~ /^(?:true|false|nil|-?[\d.]+|"")$|^!|\.(?:isEmpty|count)$|[eE]ncrypt|[cC]ipher|[sS]ealed|[hH]ash/ || $l =~ /[kK]eychain/;
    my $c = cred($k); my $b = $k;
    if (!$c && $v =~ /^[\w.?!]+$/ && words($v =~ s/[?!]//gr) ne "token") { $c = cred($v =~ s/[?!]//gr) == 1; $b = $v }
    $c == 2 ? push @held, [$b, $n, $l] : $c && out("IOS-29", "defaults-$b", $n, $l) }
  sub out { my ($r, $b, $n, $t) = @_;
    push @row, join "\t", $r, $ARGV, $n, "credential stored in UserDefaults (a plain file; use the Keychain)", $b, $t }
  if ($. == 1) { @if = @held = (); $auth = $skip = $d = $xct = 0; $acc = ""; $app = $ARGV !~ /$ENV{IOS_TESTS}/ && $ARGV !~ m{(?:Preview|Testing|TestSupport|Example|Demo|Sample)[^/]*/} }
  chomp(my $l = $_); my $dbg = dbg($l); $xct = 1 if /^\s*import\s+(?:XCTest|Testing)\b/;
  if ($l !~ m{^\s*(?://|\*|/\*)}) { my ($c) = code($l); $c = nb($c);
    $auth = 1 if $c =~ /\b(?:access|refresh|auth|bearer|id)_?[tT]oken\b/;
    if ($c =~ /\b(?:class|struct|actor|enum)\s+($mk)\b[^:{]*:\s*([^{]+)/ && $2 !~ /\bView\b/ && !$dbg) { $made{$1} = 1 }
    if (!$dbg && $app) {
      if ($acc ne "") { $acc .= " $c"; $acn-- } elsif ($c =~ /[dD]efaults\b.*\.set\w*\(/) { ($acc, $at, $al, $acn) = ($c, $., $l, 4) }
      if ($acc =~ /[dD]efaults\b.*?\.set\w*\(\s*(.+?),\s*forKey:\s*($key)/) { store($at, $al, $1, $2); $acc = "" }
      $acc = "" if $acc ne "" && !$acn;
      store($., $l, "stored", $1) if $c =~ /\@AppStorage\(\s*(?:wrappedValue:[^,]+,\s*)?($key)[^)]*\)(.*)/ && $2 !~ /:\s*(?:Bool|Int|Double|Date)\b|=\s*(?:true|false|-?\d)/;
      push @use, [$1, $ARGV, $., $l] if !$skip && !$xct && $c !~ $pv && $c !~ /\b(?:class|struct|actor|enum|extension)\s+$mk/ && $c =~ /\b($mk)\s*(?:\.init\s*)?\(/;
    }
    $skip = $d + 1 if !$skip && $c =~ /\{/ && $c =~ /$pv|\b(?:class|struct|actor|enum|extension)\s+(?:$mk)\b/;
    $d += ($c =~ tr/{//) - ($c =~ tr/}//); $skip = 0 if $skip && $d < $skip;
  }
  if (eof) { if ($auth) { out("IOS-29", "defaults-$$_[0]", @$_[1, 2]) for @held } close ARGV }
  END { print "$_\n" for @row; my %s;
    for (@use) { my ($m, $f, $n, $t) = @$_; next if !$made{$m} || $s{"$f|$m"}++;
      print join("\t", "IOS-29", $f, $n, "test double built in Release (outside #if DEBUG)", "mock-$m", $t), "\n" } }
'

# IOS-29 in plists and project.yml: NSAllowsArbitraryLoads true. iOS 10+ ignores it when a
# narrower key sits beside it, so that pair is not a finding; per-domain exceptions never are.
# shellcheck disable=SC2016
_IOS_ATS_PL='
  my $narrow = qr/NSAllows(?:ArbitraryLoads(?:ForMedia|InWebContent)|LocalNetworking)\b/;
  sub out { print join("\t", "IOS-29", $_[0], $_[1], "App Transport Security off for every domain", "arbitrary-loads", $_[2]), "\n" }
  for my $f (@ARGV) { next if $f =~ /[dD]ebug/; open my $h, "<", $f or die "$f: $!\n"; my @l = <$h>; chomp @l;
    if ($f =~ /\.yml$/) {
      for my $i (0 .. $#l) { next unless $l[$i] =~ /^([^#]*?)\bNSAllowsArbitraryLoads["\x27]?\s*:\s*["\x27]?(?:true|yes|on)\b/i;
        my ($in, $wide) = (length(($l[$i] =~ /^(\s*)/)[0]), $l[$i]);
        for my $step (-1, 1) { for (my $j = $i + $step; $j >= 0 && $j <= $#l; $j += $step) {
          next if $l[$j] !~ /\S/ || $l[$j] =~ /^\s*#/; last if length(($l[$j] =~ /^(\s*)/)[0]) < $in; $wide .= "\n$l[$j]" } }
        out($f, $i + 1, $l[$i]) if $wide !~ $narrow }
      next }
    my $t = join "\n", @l; $t =~ s{<!--(.*?)-->}{"\n" x ($1 =~ tr/\n//)}gse;
    while ($t =~ m{<key>NSAppTransportSecurity</key>\s*(?=<dict>)}g) { my ($s, $d) = (pos $t, 0);
      while ($t =~ m{<(/?)dict>}g) { $d += $1 ? -1 : 1; last if !$d }
      my $ats = substr $t, $s, (pos($t) // length $t) - $s; pos($t) //= length $t;
      next if $ats =~ $narrow || $ats !~ m{<key>NSAllowsArbitraryLoads</key>\s*<true\s*/>};
      out($f, 1 + (substr($t, 0, $s + $-[0]) =~ tr/\n//), "NSAllowsArbitraryLoads true") }
  }
'

# IOS-07 per extension target. STDIN: S<TAB>project.yml or pbxproj, W<TAB>Swift, M<TAB>manifest.
# Prints a row per API family an extension uses that its own manifest lacks, then X<TAB>file for
# what only extensions compile. Package code counts only when reached by type name: a linked
# package is stripped to what is used. macOS extensions need no manifest.
# shellcheck disable=SC2016
_IOS_EXT_PL='
  my (%in, @t); while (<STDIN>) { chomp; my ($k, $f) = split /\t/, $_, 2; push @{ $in{$k} }, $f }
  my @re = map { [split /\t/] } split /\n/, $ENV{IOS_REASONS};
  sub slurp { open my $h, "<", $_[0] or die "$_[0]: $!\n"; local $/; my $x = <$h>; $x // "" }
  sub norm { my @o; for (split m{/}, join "/", @_) { next if $_ eq "" || $_ eq "."; if ($_ eq ".." && @o) { pop @o } else { push @o, $_ } } join "/", @o }
  sub under { my ($f, $p) = @_; $p eq "" || $f eq $p || index($f, "$p/") == 0 }
  sub glob_re { my $g = quotemeta shift; $g =~ s{\\\*\\\*\\/}{(?:.*/)?}g; $g =~ s{\\\*\\\*}{.*}g; $g =~ s{\\\*}{[^/]*}g; qr{^$g(?:/|$)} }
  sub yml { my $f = shift; my $base = $f =~ m{^(.*)/} ? $1 : ""; my ($sec, $ti, $ki, $k, $t, $src, $ex) = ("");
    for (split /\n/, slurp($f)) { s/(?:^|\s)#.*//; next unless /\S/; my ($sp, $x) = /^(\s*)(.*?)\s*$/; my $in = length $sp; $x =~ s/["\x27]//g;
      if (!$in && $x !~ /^-/) { ($sec) = $x =~ /^([\w-]+):/; undef $t; undef $ti; next } next if ($sec // "") ne "targets";
      $ti //= $in; if ($in == $ti) { $x =~ /^(.+?):/ or next; push @t, $t = { name => $1, base => $base, src => [], pk => [] }; undef $ki; $k = ""; next }
      next unless $t; $ki //= $in; my $v = $x;
      if ($in == $ki && $x =~ /^(\w+):\s*(.*)$/) { ($k, $v) = ($1, $2); undef $ex; $t->{$k} = $v if $k eq "type" || $k eq "platform" }
      if ($k eq "sources") { $v =~ s/^\[|\]$//g;
        if ($ex && $v =~ /^-\s*([^:]+)$/ && $in > $ex) { push @{ $src->{ex} }, $1; next } undef $ex;
        if ($v =~ /^excludes:\s*(.*)$/) { $ex = $in; push @{ $src->{ex} }, grep { length } split /\s*,\s*/, $1 =~ s/[\[\]]//gr if $src; next }
        next if $v =~ /^(?!path:)\w+:/; $v =~ s/^-\s*//; $v =~ s/^\{?\s*path:\s*//; next if $v =~ /^\w+:/;
        for (split /\s*,\s*/, $v) { s/\}$//; push @{ $t->{src} }, $src = { p => norm($base, $_), ex => [] } if length } }
      if ($k eq "dependencies") { push @{ $t->{pk} }, $1 if $v =~ /^-\s*\{?\s*package:\s*([\w-]+)/;
        splice @{ $t->{pk} }, -1, 1, $1 =~ /[\w-]+/g if @{ $t->{pk} } && $v =~ /\bproducts?:\s*([^}]+)/ }
    } }
  sub pbx { my $f = shift; (my $base = $f) =~ s{(?:^|/)[^/]*\.xcodeproj/[^/]*$}{}; my $s = slurp($f); pos($s) = 0; my $v;
    my $sp = sub { $s =~ m{\G(?:\s+|/\*.*?\*/|//[^\n]*)*}gcs };
    my $tok = sub { $s =~ /\G"((?:[^"\\]|\\.)*)"/gc ? $1 : $s =~ /\G([^\s;,=(){}"]+)/gc ? $1 : die "$f: unreadable project\n" };
    $v = sub { $sp->(); if ($s =~ /\G\{/gc) { my %h; while (1) { $sp->(); return \%h if $s =~ /\G\}/gc; my $k = $tok->(); $sp->(); $s =~ /\G=/gc; $h{$k} = $v->(); $sp->(); $s =~ /\G;/gc } }
      if ($s =~ /\G\(/gc) { my @a; while (1) { $sp->(); return \@a if $s =~ /\G\)/gc; push @a, $v->(); $sp->(); $s =~ /\G,/gc } } $tok->() };
    my $o = $v->()->{objects} || {}; my %up; for my $g (keys %$o) { $up{$_} = $g for @{ $o->{$g}{children} || [] } }
    my $path; $path = sub { my $x = $o->{ $_[0] } or return ""; my $p = $x->{path} // ""; my $tr = $x->{sourceTree} // "";
      $tr eq "<group>" && $up{ $_[0] } ? norm($path->($up{ $_[0] }), $p) : norm($base, $p) };
    my $sdk = sub { join " ", map { grep { defined } @{ $o->{$_}{buildSettings} }{"SDKROOT", "SUPPORTED_PLATFORMS"} } @{ ($o->{ $_[0] // "" } || {})->{buildConfigurations} || [] } };
    my ($proj) = grep { ($_->{isa} // "") eq "PBXProject" } values %$o;
    for my $id (sort keys %$o) { my $n = $o->{$id}; next if ($n->{isa} // "") ne "PBXNativeTarget";
      push @t, my $t = { name => $n->{name}, type => $n->{productType}, platform => $sdk->($n->{buildConfigurationList}) || $sdk->($proj->{buildConfigurationList}), src => [] };
      push @{ $t->{src} }, map { { p => $path->($o->{$_}{fileRef} // ""), ex => [] } } map { @{ $o->{$_}{files} || [] } } @{ $n->{buildPhases} || [] };
      for my $g (@{ $n->{fileSystemSynchronizedGroups} || [] }) { my $p = $path->($g);
        push @{ $t->{src} }, { p => $p, ex => [map { @{ $o->{$_}{membershipExceptions} || [] } } grep { ($o->{$_}{target} // "") eq $id } @{ $o->{$g}{exceptions} || [] }] } }
      for my $g (grep { ($o->{$_}{isa} // "") eq "PBXFileSystemSynchronizedRootGroup" } keys %$o) { next if grep { $_ eq $g } @{ $n->{fileSystemSynchronizedGroups} || [] };
        push @{ $t->{src} }, map { { p => norm($path->($g), $_), ex => [] } } map { @{ $o->{$_}{membershipExceptions} || [] } } grep { ($o->{$_}{target} // "") eq $id } @{ $o->{$g}{exceptions} || [] } }
      $t->{pk} = [map { $o->{$_}{productName} // () } @{ $n->{packageProductDependencies} || [] }] } }
  my @yml = grep { /\.yml$/ } @{ $in{S} }; my %yd = map { (m{^(.*)/} ? $1 : "") => 1 } @yml; yml($_) for @yml;
  for (grep { /\.pbxproj$/ } @{ $in{S} }) { pbx($_) unless $yd{ m{^(.*)/[^/]+\.xcodeproj/} ? $1 : "" } }
  my (%app, %ext); my @ex;
  for my $t (@t) { my @s = grep { length $_->{p} } @{ $t->{src} };
    my $has = sub { my $f = shift; grep { my $s = $_; under($f, $s->{p}) && !grep { substr($f, length($s->{p}) + 1) =~ glob_re($_) } $f eq $s->{p} ? () : @{ $s->{ex} } } @s };
    $t->{$_} = [grep { $has->($_) } @{ $in{$_} || [] }] for "W", "M";
    my $is = ($t->{type} // "") =~ /extension/; my @pf = grep { $_ ne "auto" } ($t->{platform} // "") =~ /\w+/g;
    next if $is && @pf && !grep { !/^mac/i } @pf;
    push @ex, $t if $is; ($is ? \%ext : \%app)->{$_} = 1 for @{ $t->{W} }, @{ $t->{M} } }
  for my $t (@ex) { my @pk = grep { length } @{ $t->{pk} || [] };
    my $linked = sub { my ($k, $n) = @_; grep { m{(?:^|/)Sources/\Q$n\E/} } @{ $in{$k} || [] } };
    my $decl = join "", map { slurp($_) } @{ $t->{M} }, map { $linked->("M", $_) } @pk;
    my @own = sort @{ $t->{W} }; my (%hit, %via, %types); my @q = map { [$_, ""] } @own; $via{$_} = 1 for @own;
    for my $p (@pk) { for my $f ($linked->("W", $p)) { next if $via{$f}; my @n = slurp($f) =~ /^(?:(?:public|open|package|final|indirect|nonisolated|\@\w+)\s+)*(?:struct|class|enum|actor|protocol)\s+(\w+)/mg;
      $types{$f} = [$p, qr/\b(?:@{[join "|", @n]})\b/] if @n } }
    while (my $u = shift @q) { my ($f, $p) = @$u; my ($n, $s) = (0, "");
      for my $l (split /\n/, slurp($f)) { $n++; next if $l =~ m{^\s*(?://|\*|/\*)}; $s .= "$l\n";
        for (@re) { $hit{ $_->[0] } //= [$f, $n, $l, $p] if $l =~ /$_->[1]/ } }
      for my $g (sort keys %types) { push @q, [$g, delete($types{$g})->[0]] if $s =~ $types{$g}[1] } }
    for (map { $_->[0] } @re) { my $h = $hit{$_}; next if !$h || $decl =~ /NSPrivacyAccessedAPICategory$_\b/;
      print join("\t", "IOS-07", @$h[0, 1], "required-reason API in extension $t->{name}" . ($h->[3] ne "" ? " (package $h->[3])" : "") . (@{ $t->{M} } ? ", not declared in its own" : ", which has no") . " PrivacyInfo.xcprivacy ($_)", "ext-$t->{name}-$_", $h->[2] =~ s/\t/ /gr), "\n" } }
  if (%app) { print "X\t$_\n" for grep { !$app{$_} } sort keys %ext }
'
