# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT come from 00-helpers.sh via the runner
# ── flowkit ui-scan: planted signs found, traps skipped, ids stable, ignore file honored ──

US="$TMP/ui-scan"
make_repo "$US"
mkdir -p "$US/src" "$US/src/__tests__"
cat > "$US/src/Page.tsx" <<'TSX'
export function Page() {
  const confirm = useMutation("orders:confirm");
  return (
    <main>
      <h1 className="bg-clip-text text-transparent bg-gradient-to-r from-indigo-500 to-violet-600">Hi</h1>
      <p>Seamless, next-gen planning.</p>
      <a href="#">More</a>
      <input className="outline-none" />
      <input className="outline-none focus-visible:ring-2" />
      <button onClick={() => confirm({ id: 1 })}>🚀 Submit</button>
      <div className="skeleton animate-pulse" />
      <input className="focus:outline-none" />
      <blockquote className="border-l-2 border-gray-200">q</blockquote>
    </main>
  );
}
TSX
printf 'it("x", () => { window.alert("test only"); });\n' > "$US/src/__tests__/page.test.tsx"
printf 'const q = useInfiniteQuery(key);\nmodal.confirm("Delete?");\n' > "$US/src/data.ts"
git_t "$US" add -A; git_t "$US" commit -qm init

"$FLOWKIT" ui-scan "$US" > "$TMP/us1.log" 2>&1; rc=$?
m="$(missing_lines "$TMP/us1.log" 'x ui-scan: ' 'UI-01-' 'UI-02-' 'UI-07-' 'UI-10-' 'UI-16-')"
if [[ "$rc" -eq 1 && -z "$m" ]] && [[ "$(grep -c 'UI-11-' "$TMP/us1.log")" -eq 2 ]] \
   && ! grep -qE 'UI-1[47]-|UI-03-|__tests__' "$TMP/us1.log"; then
  ok "ui-scan: planted signs found (incl. focus:outline-none); focus-visible, confirm mutation/method, skeleton, useInfiniteQuery, thin divider and test files skipped"
else
  nope "ui-scan: wrong candidates (rc=$rc, missing:$m, see $TMP/us1.log)"
fi

id="$(grep -oE 'UI-10-[0-9a-f]{6}' "$TMP/us1.log" | head -1)"
sed -i.bak 's/^export function Page() {$/\/\/ moved down a line\nexport function Page() {/' "$US/src/Page.tsx" && rm -f "$US/src/Page.tsx.bak"
mkdir -p "$US/.ui-review"; printf -- '- %s accepted: placeholder until the docs page exists\n' "$id" > "$US/.ui-review/ignore.md"
git_t "$US" add -A; git_t "$US" commit -qm "move lines, accept one"
"$FLOWKIT" ui-scan "$US" > "$TMP/us2.log" 2>&1
if [[ -n "$id" ]] && ! grep -q -- "$id" "$TMP/us2.log" && grep -q 'ignored: 1 finding' "$TMP/us2.log" \
   && grep -q "$(grep -oE 'UI-07-[0-9a-f]{6}' "$TMP/us1.log")" "$TMP/us2.log"; then
  ok "ui-scan: finding ids survive line moves; an id in .ui-review/ignore.md is dropped and counted"
else
  nope "ui-scan: ids not stable or ignore not applied (see $TMP/us1.log, $TMP/us2.log)"
fi

US5="$TMP/ui-since"; make_repo "$US5"; mkdir -p "$US5/src" "$US5/.ui-review"
printf 'export const P = () => (<main><p>Seamless.</p><a href="#">More</a><button>Submit</button><i className="font-black" /></main>);\n' > "$US5/src/P.tsx"
git_t "$US5" add -A; git_t "$US5" commit -qm init
"$FLOWKIT" ui-scan "$US5" > "$TMP/us5a.log" 2>&1
s07="$(grep -oE 'UI-07-[0-9a-f]{6}' "$TMP/us5a.log")"; s10="$(grep -oE 'UI-10-[0-9a-f]{6}' "$TMP/us5a.log")"
s18="$(grep -oE 'UI-18-[0-9a-f]{6}' "$TMP/us5a.log")"
cat > "$US5/.ui-review/261201-home-01.md" <<MD
| Id | Severity | Where | What | Fix |
|---|---|---|---|---|
| $s07 | polish | src/P.tsx:1 | hype | cut |
| \`$s10\` | broken | \`src/P.tsx:1\` | dead link | link it |
| UI-16-000000 | friction | src/P.tsx:9 (button) | generic label | name it |
| $s18 | polish | src/P.tsx:1 | heavy | lighter |
| J-hero-generic-stat | polish | hero | stat | real number |
MD
printf -- '- %s accepted: brand weight\n' "$s18" > "$US5/.ui-review/ignore.md"
sed -i.bak 's|<a href="#">More</a>||; s|<main>|<main className="transition-all">|' "$US5/src/P.tsx" && rm -f "$US5/src/P.tsx.bak"
git_t "$US5" add -A; git_t "$US5" commit -qm fix
(cd "$US5" && "$FLOWKIT" ui-scan --since .ui-review/261201-home-01.md .) > "$TMP/us5b.log" 2>&1; rc=$?
m="$(missing_lines "$TMP/us5b.log" "still open     $s07" "fixed          $s10" 'renamed?       UI-16-000000 -> UI-16-' \
  "accepted       $s18" 'check by hand  J-hero-generic-stat' 'new            UI-12-' 'since: 1 fixed, 2 still open, 1 new, 1 to check by hand')"
"$FLOWKIT" ui-scan --since "$TMP/no-such-report.md" "$US5" > /dev/null 2>&1; rc2=$?
if [[ -n "$s07" && -n "$s10" && -n "$s18" && "$rc" -eq 1 && "$rc2" -eq 2 && -z "$m" ]]; then
  ok "ui-scan --since: a past report's ids come back fixed / still open / renamed? / accepted / new; R- and J- ids left to the skill; a missing report exits 2"
else
  nope "ui-scan --since: wrong matching (rc=$rc, missing report rc=$rc2, missing:$m, see $TMP/us5b.log)"
fi

US6="$TMP/ui-since-pair"; make_repo "$US6"; mkdir -p "$US6/src" "$US6/.ui-review"
printf 'export const Q = () => (\n  <form>\n    <button>Submit</button>\n  </form>\n);\n' > "$US6/src/Q.tsx"
git_t "$US6" add -A; git_t "$US6" commit -qm init
"$FLOWKIT" ui-scan "$US6" > "$TMP/us6a.log" 2>&1
s16="$(grep -oE 'UI-16-[0-9a-f]{6}' "$TMP/us6a.log")"
printf '| Id | Severity | Where | What | Fix |\n|---|---|---|---|---|\n| UI-16-000000 | friction | src/Q.tsx:2-4 | old label | name it |\n| %s | friction | src/Q.tsx:3 | label | name it |\n' "$s16" > "$US6/.ui-review/r.md"
"$FLOWKIT" ui-scan --since "$US6/.ui-review/r.md" "$US6" > "$TMP/us6b.log" 2>&1
m="$(missing_lines "$TMP/us6b.log" 'fixed          UI-16-000000 (src/Q.tsx)' "still open     $s16" 'since: 1 fixed, 1 still open, 0 new')"
if [[ -n "$s16" && -z "$m" ]] && ! grep -q 'renamed?' "$TMP/us6b.log"; then
  ok "ui-scan --since: an id the report already lists is never a rename target; a line range in Where is stripped"
else
  nope "ui-scan --since: same-rule pair or line range mismatched (missing:$m, see $TMP/us6b.log)"
fi

"$FLOWKIT" ui-scan "$US6" --since > "$TMP/us6c.log" 2>&1; rc1=$?
"$FLOWKIT" ui-scan --since --bogus "$US6" > "$TMP/us6d.log" 2>&1; rc2=$?
"$FLOWKIT" ui-scan --bogus "$US6" > "$TMP/us6e.log" 2>&1; rc3=$?
if [[ "$rc1" -eq 2 && "$rc2" -eq 2 && "$rc3" -eq 2 ]] && grep -q 'x ui-scan: --since needs a value' "$TMP/us6c.log" \
   && grep -q 'x ui-scan: --since needs a value' "$TMP/us6d.log" && grep -q 'x ui-scan: unknown flag: --bogus' "$TMP/us6e.log"; then
  ok "ui-scan: --since without a path, --since followed by a flag, and an unknown flag all exit 2 with a message"
else
  nope "ui-scan: bad flags (rc $rc1/$rc2/$rc3, see $TMP/us6c.log $TMP/us6d.log $TMP/us6e.log)"
fi

CLEAN="$TMP/ui-scan-clean"
make_repo "$CLEAN"
printf 'export const A = () => <button className="focus-visible:ring-2">Save changes</button>;\n' > "$CLEAN/A.tsx"
git_t "$CLEAN" add -A; git_t "$CLEAN" commit -qm init
"$FLOWKIT" ui-scan "$CLEAN" > "$TMP/us3.log" 2>&1; rc=$?
if [[ "$rc" -eq 0 ]] && grep -q 'ok ui-scan: no candidates' "$TMP/us3.log"; then
  ok "ui-scan: clean source exits 0"
else
  nope "ui-scan: clean source flagged (rc=$rc, see $TMP/us3.log)"
fi

"$FLOWKIT" ui-scan "$TMP/not-a-repo-ui" > /dev/null 2>&1; rc=$?
if [[ "$rc" -eq 2 ]]; then ok "ui-scan: not a git repo exits 2"; else nope "ui-scan: non-repo exit $rc, want 2"; fi

lib="$(dirname "$FLOWKIT")/../scripts/lib/ui-scan.sh"; libs=("$lib" "${lib%-scan.sh}-checks.sh" "${lib%-scan.sh}_tokens.py"); doc="$(dirname "$FLOWKIT")/../skills/ui-review/references/signs.md"
code_ids="$( { grep -ohE '^UI-[0-9]{2}' "${libs[@]}"; grep -ohE '(_scan_emit |"|\\t)UI-[0-9]{2}' "${libs[@]}" | grep -oE 'UI-[0-9]{2}'; } | sort -u)"
doc_ids="$(grep -oE '^\| UI-[0-9]{2}' "$doc" | cut -c3- | sort -u)"
if [[ -n "$code_ids" && "$code_ids" == "$doc_ids" ]]; then ok "ui-scan: rule ids in the script match the signs.md Auto table"
else nope "ui-scan: rule ids drift between ui-scan.sh and signs.md: $(diff <(echo "$code_ids") <(echo "$doc_ids") | grep '^[<>]' | tr '\n' ' ')"; fi

UH="$TMP/ui-house"; make_repo "$UH"; mkdir -p "$UH/src"
cat > "$UH/src/Users.tsx" <<'TSX'
export function Users({ rows }) {
  return (
    <section>
      <button title="Add user"><PlusIcon /> Add user</button>
      <table><tbody>{rows.map((r) => <tr key={r.id}><td>{r.name}</td></tr>)}</tbody></table>
      <iframe title="Map" src="/map" /><Alert title="Heads up" /><abbr title="Value added tax">VAT</abbr>
      <a href="/download">Download</a>
      <img src="/a.png" width="64" height="64" alt="" />
      <img src="/hero.png" fetchpriority="high" className="aspect-video" alt="" />
      <p style={{ color: "#333" }}>x</p><p className="p-[13px]">y</p>
      <p style={{ display: "grid" }}>z</p>
    </section>
  );
}
TSX
cat > "$UH/src/Invoices.tsx" <<'TSX'
export function Invoices({ rows }) {
  if (rows.length === 0) return <EmptyState title="No invoices yet" />;
  return (
    <Card title="Invoices">
      <Tooltip content="New invoice"><button aria-label="New invoice"><FilePlusIcon /></button></Tooltip>
      <table><tbody>{rows.map((r) => <tr key={r.id} className="even:bg-muted"><td>{r.total}</td></tr>)}</tbody></table>
    </Card>
  );
}
TSX
mkdir -p "$UH/public"; head -c 600000 /dev/zero > "$UH/public/big.png"; head -c 1000 /dev/zero > "$UH/public/small.png"
git_t "$UH" add -A; git_t "$UH" commit -qm init
"$FLOWKIT" ui-scan "$UH" > "$TMP/us5.log" 2>&1
m="$(missing_lines "$TMP/us5.log" 'UI-21-' 'UI-22-' 'UI-23-' 'UI-24-' 'UI-25-' 'UI-26-' 'UI-27-')"
if [[ -z "$m" ]] && ! grep -qE 'Invoices.tsx|small.png' "$TMP/us5.log" && [[ "$(grep -c 'UI-2[12]-' "$TMP/us5.log")" -eq 2 ]] \
   && [[ "$(grep -c 'UI-25-' "$TMP/us5.log")" -eq 1 && "$(grep -c 'UI-26-' "$TMP/us5.log")" -eq 1 ]]; then
  ok "ui-scan: house rules UI-21..27 found; iframe/abbr/Alert titles, links, priority images, small images and a kit-based table are clean"
else nope "ui-scan: house rules (missing:$m, see $TMP/us5.log)"; fi

# card rules: each planted violation fires and its near miss does not
UK="$TMP/ui-card-rules"; make_repo "$UK"; mkdir -p "$UK/src"
cat > "$UK/src/Cards.tsx" <<'TSX'
export const Tight = () => <div className="rounded-3xl border p-4">tight</div>;
export const Roomy = () => <div className="rounded-3xl border p-6 md:p-4">roomy</div>;
export const Arb = () => <div className={cn("rounded-[20px] px-6 py-3", x)}>arb</div>;
export const Chip = () => <span className="badge rounded-2xl px-2">chip</span>;
export const Pill = () => <span className="rounded-full px-2 py-1">pill</span>;
export const Side = () => <aside className="sticky top-24 w-64">side</aside>;
export const Held = () => <aside className="sticky top-24 self-start w-64">held</aside>;
export const Head = () => <header className="sticky top-0 z-10">head</header>;
export const Bare = () => <img src="/bare.png" loading="lazy" alt="" />;
export const Ratio = () => <img src="/ratio.png" loading="lazy" className="aspect-video w-full" alt="" />;
export const Dims = () => <img src="/dims.png" loading="lazy" width={400} height={300} alt="" />;
export const Next = () => <Image src="/next.png" alt="" />;
export const Tall = () => <img src="/tall.png" loading="lazy" className="h-48 w-full object-cover" alt="" />;
export const Wide = () => <img src="/wide.png" loading="lazy" className="w-full h-[320px] object-cover" alt="" />;
export const Rating = () => <article><h3>Desk lamp</h3><span>4.8 ★</span><span>(212 reviews)</span></article>;
export const Hero = () => <section className="hero"><p>4.9★ from 10k users</p></section>;
export const New = () => <div className="rounded-3xl border p-4"><Badge>New</Badge></div>;
TSX
mkdir -p "$UK/src/components"
printf 'export const P = () => <article><h3>Lamp</h3><span>4.8 ★ (212 reviews)</span></article>;\n' > "$UK/src/components/ProductCard.tsx"
printf 'export const H = () => <section><p>4.9/5 on G2</p></section>;\n' > "$UK/src/components/Hero.tsx"
printf 'export const T = ({ items }) => <ul>{items.map((r) => <li key={r.id}>★★★★★ {r.text}</li>)}</ul>;\n' > "$UK/src/components/Testimonials.tsx"
git_t "$UK" add -A; git_t "$UK" commit -qm init
"$FLOWKIT" ui-scan "$UK" > "$TMP/us21.log" 2>&1
if grep -q 'UI-33-.*Cards.tsx:1 ' "$TMP/us21.log" && grep -q 'UI-33-.*Cards.tsx:3 ' "$TMP/us21.log" \
   && grep -q 'UI-33-.*Cards.tsx:17 ' "$TMP/us21.log" && [[ "$(grep -c 'UI-33-' "$TMP/us21.log")" -eq 3 ]] \
   && grep -q 'UI-34-.*Cards.tsx:6 ' "$TMP/us21.log" && [[ "$(grep -c 'UI-34-' "$TMP/us21.log")" -eq 1 ]] \
   && grep -q 'UI-25-.*Cards.tsx:9 .*reserved space' "$TMP/us21.log" && [[ "$(grep -c 'UI-25-' "$TMP/us21.log")" -eq 1 ]] \
   && grep -q 'UI-15-.*Cards.tsx:16 ' "$TMP/us21.log" && grep -q 'UI-15-.*components/Hero.tsx' "$TMP/us21.log" \
   && [[ "$(grep -c 'UI-15-' "$TMP/us21.log")" -eq 2 ]]; then
  ok "ui-scan: card rules: padding under radius (UI-33, also with a Badge child), sticky without self-start (UI-34), image with no reserved space (UI-25), hero ratings (UI-15); roomy padding, chips, pills, held sticky, sticky header, sized images (incl. h-* with w-full), <Image>, product-card and mapped ratings are clean"
else nope "ui-scan: card rules UI-15/25/33/34 (see $TMP/us21.log)"; fi

UC="$TMP/ui-cards"; make_repo "$UC"; mkdir -p "$UC/src"
cat > "$UC/src/Services.tsx" <<'TSX'
export function Services({ items }) {
  return (
    <div className="grid md:grid-cols-3 gap-6">
      {items.map((s) => (
        <div key={s.id} className="rounded-3xl border p-8">
          <div className="size-14 rounded-full bg-rose-50 grid place-items-center"><s.Icon /></div>
          <h3>{s.title}</h3><p>{s.text}</p>
        </div>
      ))}
    </div>
  );
}
TSX
cat > "$UC/src/Products.tsx" <<'TSX'
export function Products({ items }) {
  return (
    <div className="grid md:grid-cols-3 gap-6">
      {items.map((p) => (
        <article key={p.id}><img src={p.photo} loading="lazy" alt={p.name} />
          <h3 className="flex items-center gap-2"><p.Icon className="size-4" />{p.name}</h3>
          <img className="h-12 w-12 rounded-full bg-gray-100 object-cover" src={p.maker} alt="" loading="lazy" />
          <span className="rounded-full bg-amber-100 px-2 text-xs">{p.category}</span></article>
      ))}
    </div>
  );
}
TSX
git_t "$UC" add -A; git_t "$UC" commit -qm init
"$FLOWKIT" ui-scan "$UC" > "$TMP/us6.log" 2>&1
if grep -q 'UI-28-.*Services.tsx' "$TMP/us6.log" && ! grep -q 'UI-28-.*Products.tsx' "$TMP/us6.log"; then
  ok "ui-scan: icon tile card grid flagged (UI-28); image cards with an inline icon and a badge are clean"
else nope "ui-scan: UI-28 (see $TMP/us6.log)"; fi

UP="$TMP/ui-steps"; make_repo "$UP"; mkdir -p "$UP/src"
printf 'export const S = () => <section><h2>Cómo pedir</h2><ol><li>Arma tu pedido</li></ol></section>;\n' > "$UP/src/Steps.tsx"
printf 'export const N = () => <nav><a href="#como-funciona">Cómo funciona</a></nav>;\n' > "$UP/src/Nav.tsx"
printf 'export const O = () => <section><h2>Tu pedido</h2><p>Entrega en 5 dias habiles, minimo 50 piezas.</p></section>;\n' > "$UP/src/Order.tsx"
git_t "$UP" add -A; git_t "$UP" commit -qm init
"$FLOWKIT" ui-scan "$UP" > "$TMP/us7.log" 2>&1
if grep -q 'UI-29-.*Steps.tsx' "$TMP/us7.log" && ! grep -qE 'Order.tsx|Nav.tsx' "$TMP/us7.log"; then
  ok "ui-scan: 'how it works' heading flagged (UI-29); a functional order section and a nav link are clean"
else nope "ui-scan: UI-29 (see $TMP/us7.log)"; fi

US="$TMP/ui-scroll"; make_repo "$US"; mkdir -p "$US/src"
printf 'export const G = () => <div className="flex gap-4 overflow-x-auto snap-x"><img loading="lazy" src="a.webp" /></div>;\n' > "$US/src/Gallery.tsx"
printf 'export const C = () => <div className="flex overflow-x-auto snap-x scrollbar-none"><img loading="lazy" className="size-40" src="a.webp" /></div>;\n' > "$US/src/Carousel.tsx"
printf 'export const A = () => <aside className="w-64 h-screen overflow-y-auto">menu</aside>;\n' > "$US/src/Sidebar.tsx"
printf 'export const P = () => <div className="max-h-96 overflow-y-auto">rows</div>;\n' > "$US/src/Panel.tsx"
printf 'export const L = () => <main className="flex-1 overflow-y-auto">page</main>;\n' > "$US/src/Layout.tsx"
printf 'export const M = () => <main className="h-[calc(100vh-4rem)] overflow-y-auto">page</main>;\n' > "$US/src/Shell.tsx"
printf 'export const O = () => <ul role="listbox" className="max-h-60 overflow-auto">opts</ul>;\n' > "$US/src/Select.tsx"
# accessible scroll: a dialog body that scrolls under a fixed header, a focusable table wrapper
printf 'export const D = () => (\n  <DialogContent>\n    <header>Edit</header>\n    <div className="max-h-[60vh] overflow-y-auto">form</div>\n  </DialogContent>\n);\n' > "$US/src/EditDialog.tsx"
printf 'export const T = () => <div className="overflow-x-auto" tabIndex={0} role="region" aria-label="Invoices"><table /></div>;\n' > "$US/src/WideTable.tsx"
# Prettier splits the wrapper: tabIndex on its own line still counts; a child's tabIndex does not
printf 'export const T = () => (\n  <div\n    className="overflow-x-auto"\n    tabIndex={0}\n    role="region"\n  >\n    <table />\n  </div>\n);\n' > "$US/src/TableML.tsx"
printf 'export const R = () => (\n  <div\n    className="overflow-x-auto"\n    onClick={() => go()}\n  >\n    <p tabIndex={0}>x</p>\n  </div>\n);\n' > "$US/src/RowML.tsx"
printf 'export const S = () => (\n  <ul\n    className="max-h-60 overflow-auto"\n    role="listbox"\n  >\n    opts\n  </ul>\n);\n' > "$US/src/SelectML.tsx"
printf 'export const Q = () => (\n  <div\n    className="max-h-96 overflow-y-auto"\n    id="rows"\n  >\n    rows\n  </div>\n);\n' > "$US/src/PanelML.tsx"
git_t "$US" add -A; git_t "$US" commit -qm init
"$FLOWKIT" ui-scan "$US" > "$TMP/us8.log" 2>&1
if grep -q 'UI-30-.*Gallery.tsx' "$TMP/us8.log" && grep -q 'UI-31-.*Sidebar.tsx' "$TMP/us8.log" \
   && grep -q 'UI-31-.*Panel.tsx' "$TMP/us8.log" && grep -q 'UI-30-.*RowML.tsx' "$TMP/us8.log" && grep -q 'UI-31-.*PanelML.tsx' "$TMP/us8.log" \
   && ! grep -qE 'UI-3[01]-.*(Carousel|Layout|Shell|Select|SelectML|EditDialog|WideTable|TableML).tsx' "$TMP/us8.log"; then
  ok "ui-scan: X scroll (UI-30) and inner scroll boxes (UI-31) flagged; hidden-bar carousel, main areas, listbox, a scrolling dialog body and a focusable table wrapper are clean, also when Prettier splits the tag"
else nope "ui-scan: UI-30/31 (see $TMP/us8.log)"; fi

# field feedback: a tint from data still makes an icon tile; a typing indicator and a
# viewport calc are not findings
UF="$TMP/ui-field"; make_repo "$UF"; mkdir -p "$UF/src"
cat > "$UF/src/Features.tsx" <<'TSX'
const items = [{ bg: "bg-blue-100", t: "Fast" }, { bg: "bg-rose-100", t: "Safe" }];
export const F = () => <div className="grid grid-cols-3 gap-6">{items.map((f) => (
  <div><div className={`${f.bg} rounded-xl size-12 grid place-items-center`}><Icon /></div><h3>{f.t}</h3></div>))}</div>;
TSX
cat > "$UF/src/Avatars.tsx" <<'TSX'
export const A = ({ users }) => <div className="grid grid-cols-4">{users.map((u) => (
  <div className={`${u.tone} rounded-full size-10`} />))}</div>;
TSX
printf '.typing-dot { animation: blink 1.4s infinite; }\n' > "$UF/src/chat.css"
printf 'export const S = () => <main style={{ height: "calc(100dvh - 64px)" }}>x</main>;\n' > "$UF/src/Shell.tsx"
git_t "$UF" add -A; git_t "$UF" commit -qm init
"$FLOWKIT" ui-scan "$UF" > "$TMP/us9.log" 2>&1
if grep -q 'UI-28-.*Features.tsx' "$TMP/us9.log" && ! grep -qE 'Avatars.tsx|chat.css|Shell.tsx' "$TMP/us9.log"; then
  ok "ui-scan: data-driven icon tile flagged (UI-28); untinted avatars, typing dots and a dvh calc are clean"
else nope "ui-scan: field feedback cases (see $TMP/us9.log)"; fi

# the id hashes the match, so editing the rest of the line keeps it; a repeat gets its own id
UI5="$TMP/ui-stable"; make_repo "$UI5"; mkdir -p "$UI5/src"
printf 'export const B = () => <div className="absolute blur-3xl dark:bg-primary-900/20" />;\nexport const C = () => <div className="blur-3xl" />;\n' > "$UI5/src/Blob.tsx"
printf 'export const D = () => <p style={{ color: "#333" }}>a</p>;\nexport const E = () => <p style={{color:"#333"}}>b</p>;\n' > "$UI5/src/Ink.tsx"
git_t "$UI5" add -A; git_t "$UI5" commit -qm init
"$FLOWKIT" ui-scan "$UI5" > "$TMP/us10.log" 2>&1
sed -i.bak 's| dark:bg-primary-900/20||' "$UI5/src/Blob.tsx" && rm -f "$UI5/src/Blob.tsx.bak"
git_t "$UI5" commit -qam edit
"$FLOWKIT" ui-scan "$UI5" > "$TMP/us11.log" 2>&1
a="$(grep -oE 'UI-05-[0-9a-f]{6}' "$TMP/us10.log" | sort | tr '\n' ' ')"; b="$(grep -oE 'UI-05-[0-9a-f]{6}' "$TMP/us11.log" | sort | tr '\n' ' ')"
if [[ -n "$a" && "$a" == "$b" && "$(wc -w <<<"$a")" -eq 2 ]]; then
  ok "ui-scan: ids survive an edit elsewhere on the line; two identical matches keep two ids"
else nope "ui-scan: unstable ids (before: $a, after: $b)"; fi
if [[ "$(grep -c 'UI-26-.*Ink.tsx' "$TMP/us10.log")" -eq 2 ]]; then
  ok "ui-scan: matches that differ only in spaces keep two ids"
else nope "ui-scan: whitespace twins collapsed (see $TMP/us10.log)"; fi

# default fonts: next/font, @fontsource and CSS are flagged; a chosen face and the words are not
UFT="$TMP/ui-fonts"; make_repo "$UFT"; mkdir -p "$UFT/src"
printf 'import { Inter } from "next/font/google";\nexport const inter = Inter({ subsets: ["latin"] });\n' > "$UFT/src/fonts.ts"
printf 'import "@fontsource-variable/space-grotesk";\nexport const X = 1;\n' > "$UFT/src/main.ts"
printf 'h1 { font-family: "Instrument Serif", serif; }\n' > "$UFT/src/hero.css"
printf 'import { GeistSans } from "geist/font/sans";\nexport const g = GeistSans;\n' > "$UFT/src/geist.ts"
printf 'export default {\n  theme: { extend: { fontFamily: {\n    sans: ["Plus Jakarta Sans", "system-ui"],\n  } } },\n};\n' > "$UFT/src/tailwind.config.ts"
printf 'body { font-family: "Bricolage Grotesque", system-ui; }\np { font-family: inherit; }\n' > "$UFT/src/base.css"
printf 'export const C = () => <p>Interactive Lato-style copy about Roboto vacuums</p>;\n' > "$UFT/src/Copy.tsx"
git_t "$UFT" add -A; git_t "$UFT" commit -qm init
"$FLOWKIT" ui-scan "$UFT" > "$TMP/us12.log" 2>&1
if grep -q 'UI-32-.*fonts.ts' "$TMP/us12.log" && grep -q 'UI-32-.*main.ts' "$TMP/us12.log" \
   && grep -q 'UI-32-.*hero.css' "$TMP/us12.log" && grep -q 'UI-32-.*geist.ts' "$TMP/us12.log" \
   && grep -q 'UI-32-.*tailwind.config.ts' "$TMP/us12.log" && ! grep -qE 'base.css|Copy.tsx' "$TMP/us12.log"; then
  ok "ui-scan: default fonts flagged in next/font, geist/font, @fontsource, CSS and a multi-line Tailwind fontFamily (UI-32); a chosen face, inherit and prose are clean"
else nope "ui-scan: UI-32 (see $TMP/us12.log)"; fi

# tables: a HeroUI <Table> is checked through its props; a static <table> is layout
UT="$TMP/ui-tables"; make_repo "$UT"; mkdir -p "$UT/src"
cat > "$UT/src/Orders.tsx" <<'TSX'
import { Table, TableHeader, TableColumn, TableBody, TableRow, TableCell } from "@heroui/react";
export const O = ({ rows }) => <Table aria-label="Orders"><TableHeader><TableColumn>ID</TableColumn></TableHeader>
  <TableBody items={rows}>{(r) => <TableRow key={r.id}><TableCell>{r.id}</TableCell></TableRow>}</TableBody></Table>;
TSX
cat > "$UT/src/Invoices.tsx" <<'TSX'
import { Table, TableHeader, TableColumn, TableBody, TableRow, TableCell } from "@heroui/react";
export const I = ({ rows }) => <Table aria-label="Invoices" isStriped><TableHeader><TableColumn>ID</TableColumn></TableHeader>
  <TableBody items={rows} emptyContent="No invoices yet">{(r) => <TableRow key={r.id}><TableCell>{r.id}</TableCell></TableRow>}</TableBody></Table>;
TSX
printf 'export const P = () => <table><tbody><tr><td>Basic</td><td>9 USD</td></tr><tr><td>Pro</td><td>19 USD</td></tr></tbody></table>;\n' > "$UT/src/Pricing.tsx"
git_t "$UT" add -A; git_t "$UT" commit -qm init
"$FLOWKIT" ui-scan "$UT" > "$TMP/us13.log" 2>&1
if grep -q 'UI-23-.*Orders.tsx' "$TMP/us13.log" && grep -q 'UI-24-.*Orders.tsx' "$TMP/us13.log" \
   && ! grep -qE 'Invoices.tsx|Pricing.tsx' "$TMP/us13.log"; then
  ok "ui-scan: a HeroUI table without isStriped/emptyContent is flagged (UI-23/24); with them, and a static layout table, clean"
else nope "ui-scan: HeroUI and static tables (see $TMP/us13.log)"; fi

# shadcn: the page that feeds <Table> owns the empty state; the ui/table primitive owns zebra
US="$TMP/ui-shadcn"; make_repo "$US"; mkdir -p "$US/src/components/ui" "$US/src/app"
printf 'export const Table = (p) => <table className="w-full" {...p} />;\nexport const TableRow = (p) => <tr className="border-b" {...p} />;\n' > "$US/src/components/ui/table.tsx"
cat > "$US/src/app/Orders.tsx" <<'TSX'
import { Table, TableBody, TableRow, TableCell } from "@/components/ui/table";
export const O = ({ rows }) => <Table><TableBody>{rows.map((r) => <TableRow key={r.id}><TableCell>{r.id}</TableCell></TableRow>)}</TableBody></Table>;
TSX
git_t "$US" add -A; git_t "$US" commit -qm init
"$FLOWKIT" ui-scan "$US" > "$TMP/us14.log" 2>&1
if grep -q 'UI-23-.*ui/table.tsx' "$TMP/us14.log" && grep -q 'UI-24-.*Orders.tsx' "$TMP/us14.log" \
   && ! grep -q 'UI-23-.*Orders.tsx' "$TMP/us14.log" && ! grep -q 'UI-24-.*table.tsx' "$TMP/us14.log"; then
  ok "ui-scan: shadcn tables: zebra checked in ui/table.tsx (UI-23), empty state in the page that maps rows (UI-24)"
else nope "ui-scan: shadcn table split (see $TMP/us14.log)"; fi

# UI-24 looks in the parent that renders the table; a table hidden from assistive tech is a picture
UP="$TMP/ui-parent"; make_repo "$UP"; mkdir -p "$UP/src"
cat > "$UP/src/ModelConfigsTable.tsx" <<'TSX'
import { Table, TableBody, TableRow } from "@/components/ui/table";
export const ModelConfigsTable = ({ rows }) => <Table><TableBody>{rows.map((r) => <TableRow key={r.id}>{r.name}</TableRow>)}</TableBody></Table>;
TSX
cat > "$UP/src/ModelConfigsTab.tsx" <<'TSX'
import { ModelConfigsTable } from "./ModelConfigsTable";
export const Tab = ({ rows }) => rows.length === 0 ? <EmptyState title="No configs yet" /> : <ModelConfigsTable rows={rows} />;
TSX
git_t "$UP" add -A; git_t "$UP" commit -qm init
"$FLOWKIT" ui-scan "$UP" > "$TMP/us15.log" 2>&1
if ! grep -qE 'UI-2[34]-.*ModelConfigsTable' "$TMP/us15.log"; then
  ok "ui-scan: empty state in the parent that imports the table clears UI-24"
else nope "ui-scan: parent empty state or decorative table (see $TMP/us15.log)"; fi

# review: a generic Table.tsx is not cleared by an unrelated page's empty state; a multi-line
# aria-hidden table is decorative; a file with a decorative and a data table keeps the data one
UG="$TMP/ui-generic"; make_repo "$UG"; mkdir -p "$UG/src/orders"
printf 'export const Orders = ({ rows }) => <table><tbody>{rows.map((r) => <tr key={r.id}><td>{r.id}</td></tr>)}</tbody></table>;\n' > "$UG/src/orders/Table.tsx"
cat > "$UG/src/Users.tsx" <<'TSX'
import { Table } from "@/components/ui/table";
export const U = ({ rows }) => rows.length === 0 ? <EmptyState /> : <Table>{rows.map((r) => r.id)}</Table>;
TSX
cat > "$UG/src/Pitch.tsx" <<'TSX'
const cells = ["A", "B"];
export const Pitch = () => <table
  aria-hidden="true"
  className="opacity-60"><tbody>{cells.map((c) => <tr key={c}><td>{c}</td></tr>)}</tbody></table>;
TSX
cat > "$UG/src/Mixed.tsx" <<'TSX'
const cells = ["A"];
export const Mixed = ({ rows }) => <div><table aria-hidden><tbody>{cells.map((c) => <tr key={c}><td>{c}</td></tr>)}</tbody></table>
  <table><tbody>{rows.map((r) => <tr key={r.id}><td>{r.id}</td></tr>)}</tbody></table></div>;
TSX
git_t "$UG" add -A; git_t "$UG" commit -qm init
"$FLOWKIT" ui-scan "$UG" > "$TMP/us16.log" 2>&1
if grep -q 'UI-24-.*orders/Table.tsx' "$TMP/us16.log" && grep -q 'UI-24-.*Mixed.tsx' "$TMP/us16.log" \
   && ! grep -q 'Pitch.tsx' "$TMP/us16.log"; then
  ok "ui-scan: generic Table.tsx keeps UI-24; multi-line aria-hidden table skipped; a real table next to a decorative one is checked"
else nope "ui-scan: review cases (see $TMP/us16.log)"; fi

# #163: a grep that fails is "not run" (exit 2), never a clean scan; cursor-pointer is not a
# typing cursor; hand-written public/ pages are scanned; the font list exists once
UE="$TMP/ui-err"; make_repo "$UE"; mkdir -p "$UE/public/vendor" "$UE/src"
printf '<button className="animate-ping cursor-pointer">Go</button>\n<span className="cursor animate-ping" />\n' > "$UE/src/Dot.tsx"
printf '<body class="bg-gradient-to-r from-indigo-500 to-white"><h1>Hi</h1></body>\n' > "$UE/public/index.html"
printf 'const c = "from-indigo-500";\n' > "$UE/public/vendor/bundle.js"
printf 'body { font-family: "Fraunces", serif; }\n' > "$UE/src/f.css"
git_t "$UE" add -A; git_t "$UE" commit -qm init
"$FLOWKIT" ui-scan "$UE" > "$TMP/us17.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && [[ "$(grep -c 'UI-14-.*Dot.tsx' "$TMP/us17.log")" -eq 1 ]] \
   && grep -q 'UI-01-.*public/index.html' "$TMP/us17.log" && ! grep -q 'bundle.js' "$TMP/us17.log" \
   && grep -q 'UI-32-.*f.css' "$TMP/us17.log" && [[ "$(grep -o 'Fraunces' "$lib" | wc -l | tr -d ' ')" -eq 1 ]]; then
  ok "ui-scan: animate-ping cursor-pointer is UI-14 (a typing cursor is not); public/index.html scanned, public scripts skipped; the UI-32 font list is written once and matches"
else nope "ui-scan: UI-14 cursor, public/ or UI-32 font list (rc=$rc, see $TMP/us17.log)"; fi

FKC="$TMP/fk-broken-rule"; mkdir -p "$FKC"
cp -R "$REPO_DIR/bin" "$REPO_DIR/scripts" "$REPO_DIR/hooks" "$REPO_DIR/.lefthook" "$REPO_DIR/VERSION" "$FKC/"
perl -pi -e 's/^(UI-01\t)/UI-99\tbroken\t(unclosed\n$1/' "$FKC/scripts/lib/ui-scan.sh"
"$FKC/bin/flowkit" ui-scan "$UE" > "$TMP/us18.log" 2>&1; rc=$?
if [[ "$rc" -eq 2 ]] && grep -q 'x ui-scan: not run for rule(s) UI-99' "$TMP/us18.log" && ! grep -q 'ok ui-scan' "$TMP/us18.log"; then
  ok "ui-scan: a rule whose grep fails (invalid regex) exits 2 and names the rule"
else nope "ui-scan: failing grep not reported (rc=$rc, see $TMP/us18.log)"; fi

# files split across batches: same findings as one batch, the last batch included
UB="$TMP/ui-batch"; make_repo "$UB"; mkdir -p "$UB/src"
printf 'export const A = () => <p>ok</p>;\n' > "$UB/src/a.tsx"; printf 'export const B = () => <p>ok</p>;\n' > "$UB/src/b.tsx"
printf 'export const Z = ({ rows }) => <div className="bg-gradient-to-r from-violet-500"><table><tbody>{rows.map((r) => <tr key={r.id}><td>{r.id}</td></tr>)}</tbody></table></div>;\n' > "$UB/src/zz.tsx"
git_t "$UB" add -A; git_t "$UB" commit -qm init
FK_UI_BATCH=2 "$FLOWKIT" ui-scan "$UB" > "$TMP/us19.log" 2>&1; rc=$?
"$FLOWKIT" ui-scan "$UB" > "$TMP/us20.log" 2>&1
if [[ "$rc" -eq 1 ]] && grep -q 'UI-01-.*zz.tsx' "$TMP/us19.log" && grep -q 'UI-23-.*zz.tsx' "$TMP/us19.log" \
   && grep -q 'UI-24-.*zz.tsx' "$TMP/us19.log" && cmp -s "$TMP/us19.log" "$TMP/us20.log"; then
  ok "ui-scan: with batches of 2 files, rule greps and the table scan reach the last batch; output equals one batch"
else nope "ui-scan: batching changed the output (rc=$rc, see $TMP/us19.log vs $TMP/us20.log)"; fi

# UI-40: `ban:` / `ban-text:` under DESIGN.md ### Stop using become rules; other sections do not
UD="$TMP/ui-design-ban"; make_repo "$UD"; mkdir -p "$UD/src"
cat > "$UD/DESIGN.md" <<'MD'
## Do's and Don'ts

### Stop using
- Glass panels (`ban: backdrop-(filter|blur)`)
- The stock CTA: `ban-text: Get started`
- A prose line with no rule

### Preferences
- `ban: keptonpurpose`
MD
printf '<div className="backdrop-blur-md">x</div>\n<button>Get Started</button>\n<p>keptonpurpose</p>\n' > "$UD/src/A.tsx"
printf '.card { backdrop-filter: blur(8px); }\n' > "$UD/src/a.css"
git_t "$UD" add -A; git_t "$UD" commit -qm init
"$FLOWKIT" ui-scan "$UD" > "$TMP/us22.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && [[ "$(grep -c 'UI-40-' "$TMP/us22.log")" -eq 3 ]] && grep -q 'UI-40-.*A.tsx:2 .*ban-text: Get started' "$TMP/us22.log" \
   && grep -q 'UI-40-.*a.css:1 ' "$TMP/us22.log" && ! grep -q 'keptonpurpose' "$TMP/us22.log" \
   && grep -q '2 Stop using rule(s) checked' "$TMP/us22.log"; then
  ok "ui-scan: DESIGN.md Stop using \`ban:\` (regex) and \`ban-text:\` (literal, any case) lines become UI-40 findings; prose lines and other sections are not rules"
else nope "ui-scan: DESIGN.md ban rules (rc=$rc, see $TMP/us22.log)"; fi

# motion and viewport rules: ease-in (not ease-in-out), scale(0) (not 0.95), 100vh (not dvh)
UM="$TMP/ui-motion"; make_repo "$UM"; mkdir -p "$UM/src"
cat > "$UM/src/M.tsx" <<'TSX'
<div className="transition-opacity ease-in duration-150">a</div>
<div className="transition-transform ease-in-out">b</div>
<motion.div initial={{ scale: 0 }} animate={{ scale: 1 }} />
<motion.div initial={{ scale: 0.95, opacity: 0 }} />
<div className="scale-0 data-[open]:scale-100">c</div>
<div className="scale-95">d</div>
<main className="min-h-screen">e</main>
<main className="h-screen h-dvh">f</main>
<main className="min-h-svh">g</main>
TSX
printf '.p { transition: opacity 120ms ease-in; transform: scale(0); height: 100vh; }\n.q { transition: transform 200ms ease-in-out; }\n' > "$UM/src/m.css"
git_t "$UM" add -A; git_t "$UM" commit -qm init
"$FLOWKIT" ui-scan "$UM" > "$TMP/us23.log" 2>&1
if grep -q 'UI-35-.*M.tsx:1 ' "$TMP/us23.log" && grep -q 'UI-35-.*m.css:1 ' "$TMP/us23.log" && [[ "$(grep -c 'UI-35-' "$TMP/us23.log")" -eq 2 ]] \
   && grep -q 'UI-36-.*M.tsx:3 ' "$TMP/us23.log" && grep -q 'UI-36-.*M.tsx:5 ' "$TMP/us23.log" && grep -q 'UI-36-.*m.css:1 ' "$TMP/us23.log" \
   && [[ "$(grep -c 'UI-36-' "$TMP/us23.log")" -eq 3 ]] \
   && grep -q 'UI-37-.*M.tsx:7 ' "$TMP/us23.log" && grep -q 'UI-37-.*m.css:1 ' "$TMP/us23.log" && [[ "$(grep -c 'UI-37-' "$TMP/us23.log")" -eq 2 ]]; then
  ok "ui-scan: ease-in (UI-35), scale(0) entrances (UI-36) and 100vh/h-screen (UI-37) found; ease-in-out, scale 0.95, scale-95 and dvh/svh lines are clean"
else nope "ui-scan: motion/viewport rules (see $TMP/us23.log)"; fi

# UI-20 beyond the motion library: CSS keyframes with no reduced-motion guard anywhere
UM="$TMP/ui-keyframes"; make_repo "$UM"; mkdir -p "$UM/src"
printf '@keyframes rise { from { transform: translateY(8px) } }\n.hero { animation: rise .4s; }\n' > "$UM/src/hero.css"
git_t "$UM" add -A; git_t "$UM" commit -qm init
"$FLOWKIT" ui-scan "$UM" > "$TMP/us-motion.log" 2>&1
printf '@media (prefers-reduced-motion: reduce) { .hero { animation: none } }\n' >> "$UM/src/hero.css"
git_t "$UM" commit -qam guard
"$FLOWKIT" ui-scan "$UM" > "$TMP/us-motion2.log" 2>&1
if grep -q 'UI-20-.*hero.css' "$TMP/us-motion.log" && ! grep -q 'UI-20' "$TMP/us-motion2.log"; then
  ok "ui-scan: @keyframes without a reduced-motion guard is a UI-20 candidate; a prefers-reduced-motion block clears it"
else nope "ui-scan: UI-20 keyframes (see $TMP/us-motion.log, $TMP/us-motion2.log)"; fi
UG="$TMP/ui-gsap"; make_repo "$UG"; mkdir -p "$UG/src"
printf '{ "dependencies": { "gsap": "3.12.5" } }\n' > "$UG/package.json"
printf 'export const H = () => <h1>Hi</h1>;\n' > "$UG/src/Hero.tsx"
git_t "$UG" add -A; git_t "$UG" commit -qm init
"$FLOWKIT" ui-scan "$UG" > "$TMP/us-gsap.log" 2>&1
if grep -q 'UI-20-.*package.json' "$TMP/us-gsap.log"; then
  ok "ui-scan: GSAP with no reduced-motion guard is a UI-20 candidate"
else nope "ui-scan: UI-20 gsap (see $TMP/us-gsap.log)"; fi

# #243/#244: a face DESIGN.md declares is the brand's, not a default; Roboto and Lato are not on the list;
# Continue and Confirm are the right label in a wizard step
UB="$TMP/ui-brandfont"; make_repo "$UB"; mkdir -p "$UB/src"
printf -- '---\nname: Shelf\ntypography:\n  body: { fontFamily: "Inter", fontSize: 16px }\n  display:\n    fontFamily: Geist\n---\n\n# Shelf\n' > "$UB/DESIGN.md"
printf 'import { Inter } from "next/font/google";\nexport const inter = Inter({ subsets: ["latin"] });\n' > "$UB/src/fonts.ts"
printf 'import { GeistSans } from "geist/font/sans";\nexport const g = GeistSans;\n' > "$UB/src/geist.ts"
printf 'h1 { font-family: "Fraunces", serif; }\nbody { font-family: "Roboto", "Lato", sans-serif; }\n' > "$UB/src/h.css"
printf 'export const S = () => (<footer><button>Continue</button><button>Confirm</button><button>Submit</button></footer>);\n' > "$UB/src/Step.tsx"
git_t "$UB" add -A; git_t "$UB" commit -qm init
"$FLOWKIT" ui-scan "$UB" > "$TMP/us-brand.log" 2>&1
if grep -q 'UI-32-.*h.css' "$TMP/us-brand.log" && ! grep -qE 'UI-32-.*(fonts|geist).ts' "$TMP/us-brand.log" \
   && [[ "$(grep -c 'UI-32-' "$TMP/us-brand.log")" -eq 1 ]] && [[ "$(grep -c 'UI-16-' "$TMP/us-brand.log")" -eq 1 ]]; then
  ok "ui-scan: faces declared in DESIGN.md skip UI-32 (Inter, GeistSans), Fraunces still flagged, Roboto/Lato clean; Continue/Confirm are not UI-16"
else nope "ui-scan: DESIGN.md font skip or UI-16 labels (see $TMP/us-brand.log)"; fi

# a proposal under docs/designs/ is reviewed before anyone commits it; the root stays tracked-only
UD="$TMP/ui-untracked"; make_repo "$UD"; mkdir -p "$UD/src" "$UD/docs/designs/x"
printf 'export const P = () => <p>Invoices</p>;\n' > "$UD/src/P.tsx"
mkdir -p "$UD/app/[id]" "$UD/app/i"; printf 'export const R = () => <a href="#">Id</a>;\n' | tee "$UD/app/[id]/R.tsx" > "$UD/app/i/Glob.tsx"
printf 'export const Q = () => <a href="#">Tracked</a>;\n' > "$UD/app/Q.tsx"
git_t "$UD" add -A; git_t "$UD" commit -qm init
printf '<a href="#">More</a>\n<button>Submit</button>\n' > "$UD/docs/designs/x/proposal.html"
"$FLOWKIT" ui-scan "$UD/docs/designs" > "$TMP/us-untracked.log" 2>&1; rc=$?
"$FLOWKIT" ui-scan "$UD" > "$TMP/us-untracked-root.log" 2>&1; rc2=$?
"$FLOWKIT" ui-scan "$UD/app/[id]" > "$TMP/us-bracket.log" 2>&1 || true
if [[ "$rc" -eq 1 ]] && grep -q 'UI-10-.*proposal.html' "$TMP/us-untracked.log" \
   && grep -q 'UI-16-.*proposal.html' "$TMP/us-untracked.log" \
   && ! grep -q 'Q.tsx' "$TMP/us-untracked.log" \
   && grep -q 'R.tsx' "$TMP/us-bracket.log" && ! grep -q 'Glob.tsx' "$TMP/us-bracket.log" \
   && [[ "$rc2" -eq 1 ]] && grep -q 'Q.tsx' "$TMP/us-untracked-root.log" && ! grep -q 'proposal.html' "$TMP/us-untracked-root.log"; then
  ok "ui-scan: a subfolder path scans only that folder, its untracked proposal included; the repo root stays tracked-only"
else nope "ui-scan: untracked subfolder (rc=$rc rc2=$rc2, see $TMP/us-untracked.log)"; fi

# UI-20 is app-wide: its id does not move when another file with @keyframes sorts first
UW="$TMP/ui-appwide"; make_repo "$UW"; mkdir -p "$UW/src"
printf '@keyframes rise { from { opacity: 0 } }\n' > "$UW/src/zeta.css"
git_t "$UW" add -A; git_t "$UW" commit -qm init
"$FLOWKIT" ui-scan "$UW" > "$TMP/uw1.log" 2>&1
cp "$UW/src/zeta.css" "$UW/src/alpha.css"; git_t "$UW" add -A; git_t "$UW" commit -qm alpha
"$FLOWKIT" ui-scan "$UW" > "$TMP/uw2.log" 2>&1
u1="$(grep -oE 'UI-20-[0-9a-f]{6}' "$TMP/uw1.log")"; u2="$(grep -oE 'UI-20-[0-9a-f]{6}' "$TMP/uw2.log")"
if [[ -n "$u1" && "$u1" == "$u2" ]]; then
  ok "ui-scan: UI-20 keeps its id when a file that sorts first has keyframes too"
else nope "ui-scan: UI-20 id moved ($u1 -> $u2, see $TMP/uw2.log)"; fi
