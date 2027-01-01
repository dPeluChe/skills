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
