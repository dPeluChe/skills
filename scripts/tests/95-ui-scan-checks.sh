# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT come from 00-helpers.sh via the runner
# ── flowkit ui-scan: checks that need more than one line, scope flags, token contrast ──

UK="$TMP/ui-checks"; make_repo "$UK"; mkdir -p "$UK/src" "$UK/tests-data/fixtures" "$UK/app/(shop)/cart" "$UK/app/about" "$UK/app/api"
echo '{"dependencies":{"next":"15.0.0"}}' > "$UK/package.json"
cat > "$UK/src/focus.css" <<'CSS'
button { outline: none; }
button:focus-visible { box-shadow: 0 0 0 2px #000; }
input { outline: none; }
input:focus { border-color: #000; }
.lost {
  outline: none;
}
.ok-scroll { overflow-x: auto; }
.bad-scroll { overflow-x: auto; }
.ghost-scroll { overflow-x: auto; }
CSS
cat > "$UK/src/Labels.tsx" <<'TSX'
export const L = () => (
  <>
    <th>Yes</th>
    <button>OK</button>
    <div className="ok-scroll" role="region" tabIndex={0}>a</div>
    <div className="bad-scroll" role="region">b</div>
    <p className="text-[10px]">small</p>
    <p className="bg-[#333]">dark</p>
    <a className="outline-none focus-visible:after:ring-2" href="/x">x</a>
    <h1 tabIndex={-1} className="outline-none">Title</h1>
  </>
);
TSX
cat > "$UK/src/Widgets.tsx" <<'TSX'
export const W = () => (
  <>
    <div className="hidden group-hover:block">1,204 visits</div>
    <div className="hidden group-hover:block group-focus-within:block">1,204 visits</div>
    <div className="opacity-0 group-hover:opacity-100"><EyeIcon /></div>
    <button className="opacity-60 group-hover:opacity-100">Edit</button>
    <div role="tablist">tabs</div>
    <li draggable onDragStart={go}>row</li>
    {/* biome-ignore lint/a11y/useKeyWithClickEvents: legacy */}
  </>
);
TSX
cat > "$UK/src/Keys.tsx" <<'TSX'
export const K = () => <div role="tablist" onKeyDown={move}>tabs</div>;
TSX
cat > "$UK/src/theme.css" <<'CSS'
:root { --background: 0 0% 100%; --foreground: 222 84% 5%; --ring: 222 84% 5%; }
.dark { --background: 222 84% 5%; --foreground: 210 40% 98%; --ring: 217 33% 17%; }
CSS
echo '<a href="#">saved page</a>' > "$UK/tests-data/fixtures/page.html"
echo 'export const metadata = { title: "Shop" }' > "$UK/app/layout.tsx"
echo '"use client"; export default () => null' > "$UK/app/(shop)/cart/page.tsx"
echo 'export const metadata = { title: "About" }; export default () => null' > "$UK/app/about/page.tsx"
git_t "$UK" add -A; git_t "$UK" commit -qm init

"$FLOWKIT" ui-scan "$UK" > "$TMP/uk.log" 2>&1; rc=$?
m="$(missing_ids "$TMP/uk.log" 'UI-11|src/focus.css:6' 'UI-16|src/Labels.tsx:4' 'UI-26|src/Labels.tsx:8' \
  'UI-30|src/focus.css:9' 'UI-48|src/Widgets.tsx:3' 'UI-50|src/Widgets.tsx:7' 'UI-51|src/Widgets.tsx:8' \
  'UI-52|src/Widgets.tsx:9' 'UI-53|src/theme.css:2' 'UI-49|app/(shop)/cart/page.tsx')"
count() { grep -cE "^ *$1-" "$TMP/uk.log"; }
if [[ "$rc" -eq 1 && -z "$m" ]]; then
  ok "ui-scan: lost outline, generic button label, hover-only content, tabs without keys, drag only, silenced a11y rule, untitled route and a dark ring under 3:1 are found"
else nope "ui-scan: multi-line checks (rc=$rc, missing:$m, see $TMP/uk.log)"; fi

if [[ "$(count UI-11) $(count UI-16) $(count UI-26) $(count UI-48) $(count UI-50) $(count UI-53)" == "1 1 1 1 1 1" ]]; then
  ok "ui-scan: a focus style elsewhere in the sheet, a table header, text-[10px], an icon overlay, a dimmed button, a tablist with keys and a readable pair are left alone"
else nope "ui-scan: near misses reported (see $TMP/uk.log)"; fi

if [[ "$(count UI-30)" -eq 2 ]] && ! grep -q 'focus.css:8 ' "$TMP/uk.log" && grep 'focus.css:10 ' "$TMP/uk.log" | grep -q 'not confirmed' \
   && grep -E 'UI-49' "$TMP/uk.log" | grep -q '1 route(s)'; then
  ok "ui-scan: a scroller is cleared by the tabindex of the elements that use its class, role=region alone does not, an unused class is not confirmed"
else nope "ui-scan: scrollers in CSS (see $TMP/uk.log)"; fi

"$FLOWKIT" ui-scan --fixtures "$UK" > "$TMP/ukf.log" 2>&1
if ! grep -q 'fixtures/page.html' "$TMP/uk.log" && grep -q 'fixtures/page.html' "$TMP/ukf.log"; then
  ok "ui-scan: test fixtures are out of scope, and back with --fixtures"
else nope "ui-scan: fixtures (see $TMP/uk.log $TMP/ukf.log)"; fi

UG="$TMP/ui-nogit"; mkdir -p "$UG/src"; cp "$UK/src/Labels.tsx" "$UG/src/"
"$FLOWKIT" ui-scan "$UG" > "$TMP/ug1.log" 2>&1; rc1=$?
"$FLOWKIT" ui-scan --no-git "$UG" > "$TMP/ug2.log" 2>&1; rc2=$?
if [[ "$rc1" -eq 2 && "$rc2" -eq 1 ]] && grep -q -- '--no-git' "$TMP/ug1.log" && grep -q 'UI-16' "$TMP/ug2.log"; then
  ok "ui-scan: --no-git reads a folder that is not a repo, and the error without it names the flag"
else nope "ui-scan: --no-git (rc=$rc1/$rc2, see $TMP/ug1.log $TMP/ug2.log)"; fi

UC="$TMP/ui-cascade"; make_repo "$UC"; mkdir -p "$UC/src"
cat > "$UC/src/focus.css" <<'CSS'
.early { outline: none; }
:focus-visible { outline: 2px solid #111; }
.late { outline: none; }
a.strong { outline: none; }
@media (min-width: 1024px) { .desktop:focus-visible { outline: 2px solid #111; } }
.desktop { outline: none; }
.shadow:focus { outline: none; }
.shadow:focus-visible { box-shadow: 0 0 0 2px #111; }
.undone:focus-visible { outline: 2px solid #111; }
.undone:focus { outline: none; }
@media (min-width: 1024px) { .both { outline: none; } .both:focus { outline: 2px solid #111; } }
.ok-scroll, .bad-scroll { overflow-x: auto; }
CSS
printf 'export const S = () => <><div className="ok-scroll" tabIndex={0}>a</div><div className="bad-scroll">b</div></>;\n' > "$UC/src/S.tsx"
cat > "$UC/src/upper.css" <<'CSS'
:root { --background: #ffffff; --foreground: #111111; }
@media (PREFERS-COLOR-SCHEME: DARK) { :root { --background: #000000; --foreground: #333333; } }
CSS
echo ':root[data-theme=light] { --background: white; --foreground: #777777; }' > "$UC/src/light.css"
cat > "$UC/src/weight.css" <<'CSS'
:root { --background: #ffffff; --foreground: #111111; }
:root[data-theme=dark] { --background: #ffffff; }
.dark { --foreground: #777777; --background: #000000; }
CSS
echo ':root { --background: lightgray; --foreground: white; }' > "$UC/src/names.css"
cat > "$UC/src/gone.css" <<'CSS'
.a:focus { outline: none; box-shadow: none; }
.b:focus { outline: 0; border: 0; }
.c:focus { outline: none; border:  none; background: transparent; }
.d:focus { outline: none; box-shadow:  0 0 0 2px #111; }
.e:focus { outline: none; border-color: #111; }
CSS
cat > "$UC/src/ring.css" <<'CSS'
.rem { outline: none; }
.rem:focus-visible { outline: 0.125rem solid #111; }
.under:focus { outline: none; border-width: 0 0 2px; }
.mouse:focus:not(:focus-visible) { outline: none; }
.mouse:focus-visible { outline: 2px solid #111; }
.util:focus { @apply outline-none ring-2 ring-blue-500; }
.zero:focus { outline: none; border: 0px; }
.round:focus { outline: none; border-radius: 4px; }
.nothing:focus { @apply outline-none ring-0; }
CSS
cat > "$UC/src/Ring.tsx" <<'TSX'
const A = styled.input`&:focus { outline: none; box-shadow: 0 0 0 2px #111; }`;
export const R = () => <>
  <input aria-label="a" className="border-0 outline-none focus:ring-0" />
  <input aria-label="b" className="focus:outline-none focus:shadow-none focus:border-transparent" />
  <input aria-label="c" className="outline-none focus:ring-0 focus:border-neutral-900" />
  <input aria-label="d" className="outline-none focus:ring-2" />
  <input aria-label="e" className="outline-none focus:border-teal-600" />
  <input aria-label="f" className="outline-none focus:ring-tremor-brand focus:border-none" />
  <input aria-label="g" className="outline-none focus:border-nord-8" />
  <input aria-label="h" className={`outline-none focus:ring-${color}-500`} /></>;
const B = styled.input`&:focus { outline: none; border-color: ${c}; }`;
const C = styled.button`
  &:focus {
    outline: none;
  }
`;
const D = styled.input`&:focus { outline: none; box-shadow: 0 0 0 2px ${({ theme }) => theme.ring}; }`;
const E = styled.button`&:focus:not(:focus-visible) { outline: none; }`;
TSX
git_t "$UC" add -A; git_t "$UC" commit -qm init
"$FLOWKIT" ui-scan "$UC" > "$TMP/uc.log" 2>&1
m="$(missing_ids "$TMP/uc.log" 'UI-11|src/focus.css:3' 'UI-11|src/focus.css:4' 'UI-11|src/focus.css:6' 'UI-11|src/focus.css:10' 'UI-30|src/focus.css:12' \
  'UI-53|src/upper.css:2' 'UI-53|src/light.css:1' 'UI-53|src/weight.css:3' 'UI-53|src/names.css:1' 'UI-11|src/gone.css:1' 'UI-11|src/gone.css:2' 'UI-11|src/gone.css:3' \
  'UI-11|src/ring.css:7' 'UI-11|src/ring.css:8' 'UI-11|src/ring.css:9' 'UI-11|src/Ring.tsx:3' 'UI-11|src/Ring.tsx:4' 'UI-11|src/Ring.tsx:14')"
if [[ -z "$m" && "$(grep -cE '^ *UI-11-' "$TMP/uc.log")" -eq 13 && "$(grep -cE '^ *UI-53-' "$TMP/uc.log")" -eq 4 ]] \
   && grep 'upper.css' "$TMP/uc.log" | grep -q 'dark theme'; then
  ok "ui-scan: the cascade, a media condition and a selector list decide whether a focus style or a tabindex counts; a shadow or a border taken out with the outline is no focus style; themes by case, compound selector, named color and weight"
else nope "ui-scan: cascade (missing:$m, see $TMP/uc.log)"; fi

# one rule per line; the ones with BAD in the comment leave no focus that anyone can see
UP="$TMP/ui-paint"; make_repo "$UP"; mkdir -p "$UP/src"; echo '{"dependencies":{"react":"19.0.0"}}' > "$UP/package.json"
cat > "$UP/src/a.css" <<'CSS'
.a:focus { outline: none; box-shadow: 0 0 0 2px transparent; } /* BAD */
.b:focus { outline: none; border: 2px solid transparent; } /* BAD */
.b2:focus { outline: none; box-shadow: 0 0 0 0 red; } /* BAD */
.c:focus { outline: none; outline: 2px solid red; }
.d:focus { outline: none; box-shadow: 0 0 0 2px rgba(0,0,0,0); } /* BAD */
.e:focus { outline: none; box-shadow: 0 0 0 2px #ff000000; } /* BAD */
.f:focus { outline: none; box-shadow: 0 0 0 2px rgb(0 0 0 / 0%); } /* BAD */
.g:focus { outline: none; box-shadow: 0 0 0 2px red; }
.h:focus { outline: 2px solid red; outline: none; } /* BAD */
.i:focus { outline: none; outline-offset: 2px; outline: 1px solid blue; }
.j:focus { outline: none; box-shadow: 0 0 0 2px rgb(0,0,0); }
.k:focus { outline: none; box-shadow: 0 0 0 2px #000; }
.l:focus { outline: none; box-shadow: 0 0 0 2px #112200; }
.m:focus { outline: none; box-shadow: 0 0 0 2px rgba(var(--c), 0); } /* BAD */
.n:focus { outline: none; box-shadow: 0 0 0 2px rgba(var(--c), 0.3); }
.o:focus { outline: none; box-shadow: var(--ring); }
.p:focus { outline: none; box-shadow: 0 0 0 var(--w) red; }
.q:focus { outline: none; box-shadow: 0 0 0 2px transparent, 0 0 0 4px rgb(0 0 0 / 50%); }
.r:focus { outline: none; border-color: transparent; } /* BAD */
.s:focus { outline: none; border-color: transparent transparent red; }
.t:focus { outline: none; border-width: 0 0 2px; }
.u:focus { outline: none; border-width: 0 var(--w) 2px; }
.v:focus { outline: none; background: none; } /* BAD */
.w:focus { outline: none; background: linear-gradient(transparent, red); }
.x:focus { outline: none; background-color: hsl(0, 0%, 0%); }
.y:focus { outline: none; background: url(a.png) 0 0; }
.z:focus { outline: none !important; outline: 2px solid red; } /* BAD */
.aa:focus { outline: none; border-radius: 4px; border-top-left-radius: 2px; } /* BAD */
.ab:focus { outline: none; box-shadow: 0 0 0 0.125rem blue; }
.ac:focus { outline: none; box-shadow: 0 0 0 .1em blue; }
.ad:focus { outline: none; box-shadow: none !important; box-shadow: 0 0 0 2px red; } /* BAD */
.ae { outline: none; } /* BAD */
.ae:focus { outline: 2px solid transparent; }
.af { outline: none; }
.af:focus { outline: 2px solid red; }
.ag:focus { outline: none; text-decoration: underline; }
.ah:focus { outline: none; text-decoration: underline transparent; } /* BAD */
.ai:focus { outline: none; box-shadow: inset 0 -2px var(--accent); }
.aj:focus { outline: none; border: 1px solid color-mix(in srgb, red 50%, transparent); }
.ak:focus { outline: none; border-bottom: 2px solid rgb(0 0 0/0.5); }
.al:focus { outline: none; outline-color: red; outline-style: solid; }
.am:focus { outline: none; box-shadow: 0 0 0 2px oklch(0.7 0.1 200 / 0); } /* BAD */
.an:focus { outline: none; box-shadow: 0 0 0 2px oklch(0.7 0.1 0); }
.ao:focus { outline: none; box-shadow: 0 0 0 2px hsl(var(--ring)); }
.ap:focus { outline: none; box-shadow: 0 0 0 2px hsl(var(--ring) / 0.4); }
.aq:focus { outline: none; box-shadow: 0 0 0 1px theme(colors.red.500); }
.ar:focus { outline: none; outline: 2px solid red; outline-color: transparent; } /* BAD */
.as:focus { outline: none; outline: 2px solid red; outline-style: none; } /* BAD */
.at:focus { outline: none; outline: 2px solid red; outline-width: 0; } /* BAD */
.au:focus { outline: none; outline: 2px solid transparent; outline-color: red; }
.av:focus { outline: none; outline: 2px solid red !important; outline-color: transparent; }
.aw:focus { outline: none; outline-color: transparent; outline: 2px solid red; }
.ax:focus { outline: none; outline: 2px solid; outline-color: var(--ring); outline-offset: 0; }
.ay:focus { outline: none; outline-style: solid; outline-color: transparent; } /* BAD */
CSS
git_t "$UP" add -A; git_t "$UP" commit -qm init
"$FLOWKIT" ui-scan "$UP" > "$TMP/up.log" 2>&1
got="$(grep -oE 'UI-11-[0-9a-f]+ +src/a.css:[0-9]+' "$TMP/up.log" | sed 's/.*://' | sort -n | tr '\n' ' ')"
want="$(grep -n BAD "$UP/src/a.css" | cut -d: -f1 | tr '\n' ' ')"
if [[ -n "$want" && "$got" == "$want" ]]; then
  ok "ui-scan: a focus style counts only if it paints something: not transparent, alpha zero, zero size or overridden in its own rule"
else nope "ui-scan: focus styles that paint nothing (got $got want $want, see $TMP/up.log)"; fi

# what clears UI-11 and UI-50, one case per line of a list: BAD is reported
UN="$TMP/ui-near"; make_repo "$UN"; mkdir -p "$UN/src"; echo '{"dependencies":{"react":"19.0.0"}}' > "$UN/package.json"
cat > "$UN/src/Styled.tsx" <<'TSX'
const A = styled.button`
  outline: none; // the ring comes below
  color: ${({ theme }) => theme.ink};
  &:focus-visible { box-shadow: 0 0 0 2px ${ring}; }
`;
const B = styled.button`
  outline: none; /* BAD */
`;
const C = `
  .c:focus { outline: none; }
  .c:focus-visible { box-shadow: 0 0 0 2px red; }
`;
const D = styled(Link).attrs({ a: 1 })`
  outline: none; /* BAD */
  &:hover { box-shadow: 0 0 0 2px red; }
`;
TSX
cat > "$UN/src/near.css" <<'CSS'
.a { outline: none; }
:is(.a, .b):focus-visible { box-shadow: 0 0 0 2px red; }
button.c { outline: none; }
.c:focus-visible { box-shadow: 0 0 0 2px red; }
.d { outline: none; }
.d:focus-visible .knob { box-shadow: 0 0 0 2px red; }
.e { outline: none; }
.e::after { content: ""; }
.e:focus-visible::after { outline: 2px solid red; }
.m { outline: none; } /* BAD */
@media (min-width: 1200px) { .m::after { content: ""; } }
.m:focus-visible::after { outline: 2px solid red; }
.l { outline: none; } /* BAD */
.l:focus-visible::after { outline: 2px solid red; }
.f:hover, .f:focus-visible { outline: none; background: #eee; }
.g { outline: none; } /* BAD */
.g[data-on]:focus-visible { box-shadow: 0 0 0 2px red; }
.h { outline: none; } /* BAD */
.wrap:focus-within { box-shadow: 0 0 0 2px red; }
.i { outline: none; } /* BAD */
.i .deep:focus-visible { box-shadow: 0 0 0 2px red; }
button.j.k { outline: none; } /* BAD */
.j:focus-visible { outline: 2px solid red; }
CSS
n=0; while IFS= read -r line; do n=$((n + 1)); printf '%s\n' "$line" > "$UN/src/Tabs$n.tsx"; done <<'TSX'
const X = () => <div role="tablist" onKeyDown={(e) => move(e.key)}><a/></div>
const X = () => <div role="tablist" onKeyDown={(e) => { const d = STEP[e.key]; if (d) go(d) }}><a/></div>
const X = () => <div role="tablist" onKeyDown={(e) => { if (e.key === KEYS.LEFT) go(-1) }}><a/></div>
const X = () => <div role="tablist" onKeyDownCapture={onKey}><a/></div>
const { tabListProps } = useTabList(p); const X = () => <div role="tablist" {...tabListProps}><a/></div>
const X = () => <div role="tablist" {...tabs.getListProps()}><a/></div>
const X = () => { const listProps = useMemo(() => ({ onKeyDown: (e) => move(e) }), []); return <div role="tablist" {...listProps}><a/></div> }
const X = () => { const listProps = useMemo(() => ({ className: "tabs" }), []); return <div role="tablist" {...listProps}><a onKeyDown={(e) => move(e)}/></div> }
function useT() { return { listProps: { onKeyDown: (e) => { if (e.key === "Enter") pick() } } } } const X = () => { const { listProps } = useT(); return <div role="tablist" {...listProps}><a/></div> } // BAD
function useT() { return { listProps: { role: "x", onKeyDown } } } const X = () => { const { listProps } = useT(); return <div role="tablist" {...listProps}><a/></div> }
function useT() { return { listProps: { onKeyDown(e) { if (["Enter", " "].includes(e.key)) pick() } } } } const X = () => { const { listProps } = useT(); return <div role="tablist" {...listProps}><a/></div> } // BAD
const X = () => { const group = useGroup(3); return <div role="tablist" {...group.listProps}><a/></div> }
const X = () => { const listProps = useMemo(() => ({ className: "tabs" }), []); return <div role="tablist" {...listProps}><a/></div> } // BAD
const X = ({ restProps }: any) => { const a = useState(1); return <div role="tablist" {...restProps}><a/></div> } // BAD
const X = () => <div role="tablist" onKeyDown={(e) => { if (e.key === "Escape") close() }}><a/></div> // BAD
const X = () => <div role="tablist" onKeyDown={(e) => { if (["Enter", " "].includes(e.key)) pick() }}><a/></div> // BAD
const X = () => <div role="tablist" onKeyDown={({ key }) => { switch (key) { case "Escape": close() } }}><a/></div> // BAD
const X = () => <div role="tablist" {...debugAttrs({ id })}><a/></div> // BAD
TSX
git_t "$UN" add -A; git_t "$UN" commit -qm init
"$FLOWKIT" ui-scan "$UN" > "$TMP/un.log" 2>&1
got="$(grep -oE 'UI-(11|50)-[0-9a-f]+ +src/[A-Za-z0-9.]+:[0-9]+' "$TMP/un.log" | awk '{print $2}' | sort | tr '\n' ' ')"
want="$(cd "$UN" && grep -n BAD src/* | cut -d: -f1,2 | sort | tr '\n' ' ')"
if [[ -n "$want" && "$got" == "$want" ]]; then
  ok "ui-scan: a focus style in a template, on the same element by another selector or on a part of it clears UI-11, and a handler that gives the key away clears UI-50"
else nope "ui-scan: near misses of UI-11 and UI-50 (got $got want $want, see $TMP/un.log)"; fi
if grep 'UI-52-' "$TMP/uk.log" | grep -q 'not checked'; then ok "ui-scan: a silenced rule says that nobody checked whether the comment still works"
else nope "ui-scan: UI-52 (see $TMP/uk.log)"; fi

# a folder per case: the page (or its layout) and whether the route keeps the title of the root layout
UR="$TMP/ui-routes"; make_repo "$UR"; mkdir -p "$UR/app"; echo '{"dependencies":{"next":"15.0.0"}}' > "$UR/package.json"
echo 'export const metadata = { title: "Root" }' > "$UR/app/layout.tsx"; want=""
while IFS='|' read -r say name code; do
  mkdir -p "$UR/app/$name"; printf '%b\nexport default function P() { return null }\n' "$code" > "$UR/app/$name/page.tsx"
  [[ "$say" == bad ]] && want="$want $name/page.tsx"
done <<'PAGES'
bad|a-none|
bad|b-description|export const metadata = { description: "the title of this" }
bad|c-graph|export const metadata: Metadata = {\n  openGraph: { title: "Shared" },\n}
bad|d-function|export async function generateMetadata() {\n  return { description: "x" }\n}
bad|e-arrow|export const generateMetadata = async ({ params }) => ({ twitter: { title: "x" } })
bad|e-logo|const L = () => <svg viewBox="0 0 1 1"><title>Logo</title></svg>
bad|e-returned|export async function generateMetadata() {\n  return { openGraph: { title: "Shared" }, description: "x" } // the title\n}
ok|e-typed|export async function generateMetadata({ params }: P): Promise<Metadata> {\n  const p = await get(params)\n  if (!p) return {}\n  return { title: p.name, openGraph: { title: p.name } }\n}
ok|e-value|export async function generateMetadata() {\n  const meta = await seo()\n  return meta\n}
ok|f-title|export const metadata: Metadata = {\n  description: "x",\n  title: { absolute: "F" },\n}
ok|g-spread|export const metadata = { ...base, description: "x" }
ok|h-call|export const metadata = seo("H")
ok|i-function|export function generateMetadata({ params }) {\n  const title = find(params)\n  return { title }\n}
ok|j-built|export const generateMetadata = (p) => buildSeo(p)
ok|k-again|export { metadata } from "./seo"
ok|l-tag|const T = () => <title>L</title>
PAGES
mkdir -p "$UR/app/m/n"; echo 'export const metadata = { icons: "/i.png" }' > "$UR/app/m/layout.tsx"; echo 'export default () => null' > "$UR/app/m/n/page.tsx"; want="$want m/n/page.tsx"
mkdir -p "$UR/app/o/p"; echo 'export const metadata = { title: "O" }' > "$UR/app/o/layout.tsx"; echo 'export default () => null' > "$UR/app/o/p/page.tsx"
git_t "$UR" add -A; git_t "$UR" commit -qm init
"$FLOWKIT" ui-scan "$UR" > "$TMP/ur.log" 2>&1
routes="$(wc -w <<< "$want" | tr -d ' ')" # the row cuts a long list, so the names come from the function
# shellcheck disable=SC1091
got="$(cd "$UR" && source "$REPO_DIR/scripts/lib/util.sh" && source "$REPO_DIR/scripts/lib/ui-checks.sh" && source "$REPO_DIR/scripts/lib/ui-scan.sh" \
  && git ls-files | grep page | tr '\n' '\0' | { f=(); while IFS= read -r -d '' p; do f+=("$p"); done; _ui_untitled_routes "${f[@]}"; } | sed 's/^app/ /;s|^ /| |' | tr -d '\n')"
if [[ "$got" == "$want" ]] && grep -q "$routes route(s) share" "$TMP/ur.log"; then
  ok "ui-scan: metadata with only a description, a shared card or icons gives a route no title"
else nope "ui-scan: routes with no title (got $got want$want, see $TMP/ur.log)"; fi

# a file per case; the ones named bad have tabs, or a drag, that the keyboard cannot move
UT="$TMP/ui-keys"; make_repo "$UT"; mkdir -p "$UT/src"; echo '{"dependencies":{"react":"19.0.0"}}' > "$UT/package.json"; n=0
while IFS='|' read -r say code; do n=$((n + 1)); printf '%b\n' "$code" > "$UT/src/$say$n.tsx"; done <<'KEYS'
bad|const close = (e) => { if (e.key === "Escape") shut() }\nexport const T = () => <div onKeyDown={close}><div role="tablist"><button role="tab">a</button></div></div>
bad|export const T = () => <><input onKeyDown={(e) => { if (e.key === "Enter") send() }} /><div role="tablist"><div><button>a</button></div></div></>
bad|useEffect(() => { const k = (e) => { if (e.key === "Escape") shut() }; addEventListener("keydown", k) })\nexport const T = () => <div role="radiogroup">a</div>
bad|const close = (e) => { if (e.key === "Escape") shut() }\nexport const T = () => <ul onKeyDown={close}><li draggable onDragStart={go}>a</li></ul>
bad|export const T = () => <li draggable onKeyDown={(e) => { if (e.key === "Escape") stop() }}>a</li>
ok|export const T = () => <div role="tablist" onKeyDown={move}>a</div>
ok|const go = (e) => { if (e.key === "ArrowRight") next() }\nexport const T = () => <div role="tablist" onKeyDown={go}>a</div>
ok|const go = (e) => step(e)\nexport const T = () => <div role="tablist"><div><button role="tab" onKeyDown={go}>a</button></div></div>
ok|export const T = () => <li draggable><button onKeyDown={(e) => { if (e.key === "Enter") lift() }}>move</button></li>
bad|import { ArrowRight } from "icons"\nexport const T = () => <div role="tablist"><ArrowRight />a</div>
ok|export const T = () => <div role="tablist" onKeyDown={(e) => { const to = { ArrowRight: 1, ArrowLeft: -1 }[e.key]; go(to) }}>a</div>
bad|const close = () => shut()\nexport const T = () => <div role="tablist" onKeyDown={close}><button role="tab">a</button></div>
bad|export const T = () => <div role="tablist" onKeyDown={(e) => { e.preventDefault(); shut() }}>a</div>
ok|export const T = () => <div role="tablist" onKeyDown={(e: KeyboardEvent<HTMLDivElement>) => step(e, 1)}>a</div>
ok|export const T = (p) => <div role="tablist" onKeyDown={p.onKeyDown}>a</div>
ok|function go(e) {\n  step(e)\n}\nexport const T = () => <div role="tablist" onKeyDown={go}>a</div>
ok|const s = useSensors(useSensor(KeyboardSensor))\nexport const T = () => <li draggable>a</li>
KEYS
git_t "$UT" add -A; git_t "$UT" commit -qm init
"$FLOWKIT" ui-scan "$UT" > "$TMP/ut.log" 2>&1
got="$(grep -E 'UI-5[01]-' "$TMP/ut.log" | grep -oE 'src/[a-z]+[0-9]+' | sort | tr '\n' ' ')"
if [[ "$got" == "src/bad1 src/bad10 src/bad12 src/bad13 src/bad2 src/bad3 src/bad4 src/bad5 " ]]; then
  ok "ui-scan: a key handler about something else (Escape, a form) does not clear tabs or a drag"
else nope "ui-scan: keys for tabs and drags (got $got, see $TMP/ut.log)"; fi
