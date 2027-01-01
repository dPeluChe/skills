# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT/REPO_DIR come from 00-helpers.sh via the runner
# ── flowkit screen-map: routes and edges, graph findings, honesty when nothing was visited ──

SM="$TMP/screen-map"
mkdir -p "$SM"
( cd "$SM" && bash "$REPO_DIR/evals/_fixtures/screen-map-app.sh" ) > /dev/null
"$FLOWKIT" screen-map "$SM" > "$TMP/sm1.log" 2>&1; rc=$?
m="$(missing_lines "$TMP/sm1.log" '-- screen-map: next-app' 'observation: not run' 'verdict: incomplete' \
  'SM-ORPHAN-' '/archive no incoming link' 'SM-DEADEND-' '/thanks no outgoing link' \
  'SM-CYCLE-' '/trap/a, /trap/b' 'SM-BROKEN-' '/missing' 'SM-DUP-' 'Open' \
  'SM-DESTRUCTIVE-' 'Delete' 'dynamic edge(s) left unresolved' 'hash-only href')"
if [[ "$rc" -eq 1 && -z "$m" ]] && ! grep 'SM-BROKEN-' "$TMP/sm1.log" | grep -q '/logo.svg\|/invoices/42\|/orders/' \
   && ! grep 'SM-ORPHAN-' "$TMP/sm1.log" | grep -q 'friction /admin \|friction /thanks \|friction /invoices '; then
  ok "screen-map: orphan, dead end, closed cycle, broken target and duplicate label; assets, param urls and dynamic hrefs are not guessed"
else
  nope "screen-map: fixture (rc=$rc, missing:$m, see $TMP/sm1.log)"
fi

"$FLOWKIT" screen-map "$SM" > "$TMP/sm1b.log" 2>&1
if diff -q <(grep '^x ' "$TMP/sm1.log") <(grep '^x ' "$TMP/sm1b.log") >/dev/null; then
  ok "screen-map: finding ids are stable across runs"
else
  nope "screen-map: ids moved (see $TMP/sm1.log $TMP/sm1b.log)"
fi

"$FLOWKIT" screen-map --write "$SM" > "$TMP/smw.log" 2>&1
if [[ -f "$SM/docs/ux/screen-map/screens.json" && -f "$SM/docs/ux/screen-map/edges.json" \
   && -f "$SM/docs/ux/screen-map/map.md" && -f "$SM/docs/ux/screen-map/baseline.json" ]] \
   && grep -q 'flowchart TD' "$SM/docs/ux/screen-map/map.md" \
   && grep -q '"target": "dynamic"' "$SM/docs/ux/screen-map/edges.json" \
   && grep -q 'order.href' "$SM/docs/ux/screen-map/edges.json" \
   && grep -q '"condition": "isAdmin"' "$SM/docs/ux/screen-map/edges.json" \
   && grep -q '"/legacy"' "$SM/docs/ux/screen-map/edges.json" \
   && grep -q 'since: first run' "$TMP/smw.log"; then
  ok "screen-map --write: json, mermaid and baseline; dynamic stays dynamic; redirect and condition kept"
else
  nope "screen-map --write (see $TMP/smw.log)"
fi

id="$(grep 'SM-ORPHAN-' "$TMP/sm1.log" | awk '{print $2}' | head -1)"
printf -- '- %s reached from a weekly email\n' "$id" > "$SM/docs/ux/screen-map/ignore.md"
"$FLOWKIT" screen-map "$SM" > "$TMP/smig.log" 2>&1
if ! grep -q "$id" "$TMP/smig.log" && grep -q 'ignored: 1 finding' "$TMP/smig.log"; then
  ok "screen-map: an id in docs/ux/screen-map/ignore.md is dropped and counted"
else
  nope "screen-map: ignore (see $TMP/smig.log)"
fi

ed="$(cat "$SM/src/app/page.tsx")"
printf '%s\n' 'import Link from "next/link";' 'export default function Home() {' \
  '  return <div><Link href="/invoices">Invoices</Link><Link href="/archive">Archive</Link></div>;' '}' \
  > "$SM/src/app/page.tsx"
"$FLOWKIT" screen-map --since "$SM/docs/ux/screen-map/baseline.json" "$SM" > "$TMP/smd.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && grep -q 'since: added 1, removed 0' "$TMP/smd.log" \
   && grep -q '+ / -> /archive "Archive"' "$TMP/smd.log"; then
  ok "screen-map --since: a new edge is added, a removed one would be listed"
else
  nope "screen-map --since (rc=$rc, see $TMP/smd.log)"
fi
printf '%s\n' "$ed" > "$SM/src/app/page.tsx"

mkdir -p "$SM/docs/ux/screen-map/flows"
cat > "$SM/docs/ux/screen-map/flows/pay.yaml" <<'YML'
name: pay
steps:
  - at: /invoices
    label: Pay
    to: /no-such
YML
"$FLOWKIT" screen-map "$SM" > "$TMP/smf.log" 2>&1
if grep -q 'SM-FLOW-' "$TMP/smf.log" && grep -q '/no-such has no route' "$TMP/smf.log"; then
  ok "screen-map: a declared flow step to an unknown route is a finding"
else
  nope "screen-map: flow (see $TMP/smf.log)"
fi

cat > "$TMP/sm-obs.json" <<'JSON'
{"ran": true, "routes": [
  {"path": "/thanks", "status": 404, "h1": "Thanks", "links": [], "buttons": [], "forms": []},
  {"path": "/settings", "status": 503, "h1": "", "links": [], "buttons": [], "forms": []},
  {"path": "/", "status": 200, "h1": "Home", "links": [{"href": "/invoices", "label": "Invoices"}], "buttons": [{"label": "Open", "type": "button"}], "forms": []}
]}
JSON
"$FLOWKIT" screen-map --observed "$TMP/sm-obs.json" --write "$SM" > "$TMP/smo.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && grep -q 'observation: ran' "$TMP/smo.log" && grep -qE '^x SM-404-[0-9a-f]{6} broken /thanks ' "$TMP/smo.log" \
   && grep -qE '^x SM-ERROR-[0-9a-f]{6} broken /settings HTTP 503' "$TMP/smo.log" && ! grep -qE 'SM-ERROR-[0-9a-f]{6} broken /thanks' "$TMP/smo.log" && ! grep -qE 'SM-404-[0-9a-f]{6} broken /settings' "$TMP/smo.log" \
   && grep -q 'verdict: findings' "$TMP/smo.log" && grep -q '"provenance": "both"' "$SM/docs/ux/screen-map/edges.json"; then
  ok "screen-map --observed: a 404 is SM-404, a 503 is SM-ERROR, a link seen in both layers is both, verdict is not incomplete"
else
  nope "screen-map --observed (rc=$rc, see $TMP/smo.log)"
fi

"$FLOWKIT" screen-map --observe http://127.0.0.1:9 "$SM" > "$TMP/smp.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && grep -q 'observation: not run: playwright is not installed' "$TMP/smp.log" \
   && grep -q 'verdict: incomplete' "$TMP/smp.log" && grep -q 'SM-BROKEN-' "$TMP/smp.log"; then
  ok "screen-map --observe: missing Playwright is not run, and the code findings still print"
else
  nope "screen-map --observe (rc=$rc, see $TMP/smp.log)"
fi

"$FLOWKIT" screen-map --bogus "$SM" > "$TMP/smb.log" 2>&1; rc1=$?
"$FLOWKIT" screen-map --since > "$TMP/sms.log" 2>&1; rc2=$?
mkdir -p "$TMP/not-a-router-dir"
"$FLOWKIT" screen-map "$TMP/not-a-router-dir" > "$TMP/smn.log" 2>&1; rc3=$?
if [[ "$rc1" -eq 2 && "$rc2" -eq 2 && "$rc3" -eq 2 ]] \
   && grep -q 'unknown flag: --bogus' "$TMP/smb.log" && grep -q -- '--since needs a value' "$TMP/sms.log" \
   && grep -q 'no supported router' "$TMP/smn.log"; then
  ok "screen-map: unknown flag, --since without a file, and no router all exit 2"
else
  nope "screen-map: bad flags (rc $rc1/$rc2/$rc3)"
fi

ASTRO="$TMP/screen-astro"
mkdir -p "$ASTRO/src/pages"
printf '%s\n' '{ "dependencies": { "astro": "5.0.0" } }' > "$ASTRO/package.json"
printf '<a href="/about">About</a>\n' > "$ASTRO/src/pages/index.astro"
printf '<h1>About</h1>\n' > "$ASTRO/src/pages/about.astro"
printf '<h1>Lost</h1>\n' > "$ASTRO/src/pages/lost.astro"
"$FLOWKIT" screen-map "$ASTRO" > "$TMP/sma.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && grep -q 'screen-map: astro' "$TMP/sma.log" \
   && grep -q '/lost no incoming link' "$TMP/sma.log" && grep -q '/about no outgoing link' "$TMP/sma.log"; then
  ok "screen-map: Astro pages, an orphan and a dead end"
else
  nope "screen-map: astro (rc=$rc, see $TMP/sma.log)"
fi

SV="$TMP/screen-svelte"
mkdir -p "$SV/src/routes/hi" "$SV/src/routes/data"
printf '%s\n' '{ "dependencies": { "@sveltejs/kit": "2.0.0" } }' > "$SV/package.json"
printf '<a href="/hi">Hi</a>\n<a href="/data">Export</a>\n' > "$SV/src/routes/+page.svelte"
printf '<a href="/">Home</a>\n' > "$SV/src/routes/hi/+page.svelte"
printf 'export function GET() { return new Response("ok"); }\n' > "$SV/src/routes/data/+server.ts"
"$FLOWKIT" screen-map "$SV" > "$TMP/smsv.log" 2>&1; rc=$?
if [[ "$rc" -eq 0 ]] && ! grep -q '^x ' "$TMP/smsv.log" && grep -q 'verdict: incomplete' "$TMP/smsv.log"; then
  ok "screen-map: SvelteKit handler is a route, and a two-screen loop of the whole app is not a trap"
else
  nope "screen-map: sveltekit (rc=$rc, see $TMP/smsv.log)"
fi

RX="$TMP/screen-remix"
mkdir -p "$RX/app/routes"
printf '%s\n' '{ "dependencies": { "@remix-run/react": "2.0.0" } }' > "$RX/package.json"
printf 'export default function I(){return <a href="/invoices/1">Open</a>}\n' > "$RX/app/routes/_index.tsx"
printf 'export default function D(){return <h1>One</h1>}\n' > "$RX/app/routes/invoices.\$id.tsx"
"$FLOWKIT" screen-map --write "$RX" > "$TMP/smr.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && grep -q '/invoices/\[id\]' "$RX/docs/ux/screen-map/screens.json" \
   && ! grep -q 'SM-BROKEN-' "$TMP/smr.log"; then
  ok "screen-map: Remix flat routes, a param url matches [id] and is not broken"
else
  nope "screen-map: remix (rc=$rc, see $TMP/smr.log)"
fi

RR="$TMP/screen-rr"
mkdir -p "$RR/src"
printf '%s\n' '{ "dependencies": { "react-router-dom": "6.0.0" } }' > "$RR/package.json"
cat > "$RR/src/App.tsx" <<'TSX'
import { Route, Link } from "react-router-dom";
export function App() {
  return (
    <div>
      <Route path="/app" />
      <Route path="/app/settings" />
      <Route path="settings" />
      <Link to="/app/missing">Missing</Link>
    </div>
  );
}
TSX
"$FLOWKIT" screen-map "$RR" > "$TMP/smrr.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && grep -q '/app/missing' "$TMP/smrr.log" && grep -q 'relative Route path' "$TMP/smrr.log"; then
  ok "screen-map: React Router absolute paths; a relative path is counted, not joined"
else
  nope "screen-map: react-router (rc=$rc, see $TMP/smrr.log)"
fi

COL="$TMP/screen-col"
mkdir -p "$COL/app/about" "$COL/pages"
printf '%s\n' '{ "dependencies": { "next": "15.0.0" } }' > "$COL/package.json"
printf 'export default function A(){return null}\n' > "$COL/app/about/page.tsx"
printf 'export default function A(){return null}\n' > "$COL/pages/about.tsx"
"$FLOWKIT" screen-map "$COL" > "$TMP/smc.log" 2>&1
if [[ "$(grep -c 'SM-COLLISION-' "$TMP/smc.log")" -eq 1 && "$(grep -c 'SM-DEADEND-' "$TMP/smc.log")" -eq 1 ]]; then
  ok "screen-map: app and pages owning /about is one collision, not two dead ends"
else
  nope "screen-map: collision (see $TMP/smc.log)"
fi

CL="$TMP/screen-clean"
mkdir -p "$CL/app/ok"
printf '%s\n' '{ "dependencies": { "next": "15.0.0" } }' > "$CL/package.json"
printf 'import Link from "next/link";\nexport default function H(){return <Link href="/ok">Ok</Link>}\n' > "$CL/app/page.tsx"
printf 'import Link from "next/link";\nexport default function O(){return <Link href="/">Home</Link>}\n' > "$CL/app/ok/page.tsx"
printf 'export default function NF(){return <h1>Not found</h1>}\n' > "$CL/app/not-found.tsx"
cat > "$TMP/sm-clean.json" <<'JSON'
{"ran": true, "routes": [
  {"path": "/", "status": 200, "h1": "Home", "links": [{"href": "/ok", "label": "Ok"}], "buttons": [], "forms": []},
  {"path": "/ok", "status": 200, "h1": "Ok", "links": [{"href": "/", "label": "Home"}], "buttons": [], "forms": []}
]}
JSON
"$FLOWKIT" screen-map --observed "$TMP/sm-clean.json" "$CL" > "$TMP/smcl.log" 2>&1; rc=$?
if [[ "$rc" -eq 0 ]] && grep -q 'verdict: clean' "$TMP/smcl.log" && ! grep -q '^x ' "$TMP/smcl.log"; then
  ok "screen-map: verdict clean only when the browser pass ran and the graph has no findings"
else
  nope "screen-map: clean (rc=$rc, see $TMP/smcl.log)"
fi

cat > "$TMP/sm-part.json" <<'JSON'
{"ran": true, "routes": [
  {"path": "/", "status": 200, "h1": "Home", "links": [{"href": "/ok", "label": "Ok"}], "buttons": [], "forms": []}
]}
JSON
"$FLOWKIT" screen-map --observed "$TMP/sm-part.json" "$CL" > "$TMP/smpt.log" 2>&1; rc=$?
if [[ "$rc" -eq 0 ]] && grep -q 'verdict: incomplete' "$TMP/smpt.log" && grep -q 'note: 1 screen(s) not visited: /ok' "$TMP/smpt.log"; then
  ok "screen-map: a screen the browser pass never visited keeps the verdict incomplete"
else
  nope "screen-map: unvisited (rc=$rc, see $TMP/smpt.log)"
fi

# a protected screen answers 200 with the login page: the login's links are not this screen's
sed 's#"path": "/ok", "status": 200#"path": "/ok", "status": 200, "final_path": "/login"#; s#"path": "/", "status": 200#"path": "/", "status": 200, "final_path": "/es"#' \
  "$TMP/sm-clean.json" > "$TMP/sm-login.json"
"$FLOWKIT" screen-map --observed "$TMP/sm-login.json" "$CL" > "$TMP/smlg.log" 2>&1; rc=$?
if [[ "$rc" -eq 0 ]] && grep -q 'verdict: incomplete' "$TMP/smlg.log" && grep -q 'note: /ok redirected to /login' "$TMP/smlg.log" \
   && grep -q 'note: 1 screen(s) not visited: /ok$' "$TMP/smlg.log"; then
  ok "screen-map: a screen that redirected to the login is not visited; a locale prefix is the same screen"
else
  nope "screen-map: redirected visit (rc=$rc, see $TMP/smlg.log)"
fi

if python3 -I - "$REPO_DIR/scripts/lib" <<'PY2'
import sys
sys.path.insert(0, sys.argv[1])
from screen_observed import redirected
same = [("/x", "/es/x"), ("/es", "/"), ("/x", "/x/"), ("/", "/pt-BR"), ("/x", "/x?a=1"), ("/x", None)]
moved = [("/me", "/"), ("/me/settings", "/settings"), ("/me", "/en"), ("/ui", "/"), ("/x", "/login"), ("/", "/login")]
sys.exit(any(redirected({"path": p, "final_path": f}) for p, f in same)
         or not all(redirected({"path": p, "final_path": f}) for p, f in moved))
PY2
then ok "screen-map: only a real locale prefix is the same screen; /me to / is a redirect"
else nope "screen-map: redirected() misreads a locale prefix"; fi

mkdir -p "$CL/app/item/[id]"
printf 'import Link from "next/link";\nexport default function I(){return <Link href="/">Home</Link>}\n' > "$CL/app/item/[id]/page.tsx"
printf 'import Link from "next/link";\nexport default function O(){return <><Link href="/">Home</Link><Link href="/item/1">Item</Link></>}\n' > "$CL/app/ok/page.tsx"
"$FLOWKIT" screen-map --observed "$TMP/sm-clean.json" "$CL" > "$TMP/smdy.log" 2>&1; rc=$?
if [[ "$rc" -eq 0 ]] && grep -q 'verdict: clean' "$TMP/smdy.log" && grep -q 'note: 1 dynamic route(s) not visited' "$TMP/smdy.log"; then
  ok "screen-map: a clean verdict still says which dynamic routes the browser pass skipped"
else
  nope "screen-map: dynamic skipped (rc=$rc, see $TMP/smdy.log)"
fi

DX="$TMP/screen-destr"
mkdir -p "$DX/app/ok"
printf '%s\n' '{ "dependencies": { "next": "15.0.0" } }' > "$DX/package.json"
printf 'import Link from "next/link";\nexport default function H(){return <><Link href="/ok">Ok</Link><button onClick={del}>Delete</button><button onClick={onClose}>Cancel</button></>}\n' > "$DX/app/page.tsx"
printf 'import Link from "next/link";\nexport default function O(){return <Link href="/">Try again</Link>}\n' > "$DX/app/ok/page.tsx"
"$FLOWKIT" screen-map --write "$DX" > "$TMP/smdx.log" 2>&1
if ! grep -q 'SM-DESTRUCTIVE-' "$TMP/smdx.log" && grep -q '"retry"' "$DX/docs/ux/screen-map/edges.json"; then
  ok "screen-map: a plain Cancel button counts as the way out of a Delete; a Try again link is a retry"
else
  nope "screen-map: cancel/retry buttons (see $TMP/smdx.log)"
fi

# an arrow handler's > is not the end of <button ...>: the label is the text, Cancelar counts
AR="$TMP/screen-arrow"; mkdir -p "$AR/app/residentes"
printf '%s\n' '{ "dependencies": { "next": "15.0.0" } }' > "$AR/package.json"
cat > "$AR/app/residentes/page.tsx" <<'TSX'
export default function R(){const [open,setOpen]=useState(false);return <>
<button onClick={() => setOpen(true)}>Eliminar residente</button>
{open && <div role="dialog" aria-modal="true"><p>¿Eliminar a Ada North?</p><button onClick={() => setOpen(false)}>Cancelar</button><button>Eliminar</button></div>}
</>}
TSX
mkdir -p "$AR/app/solo"
printf 'export default function S(){return <button onClick={() => del(1)}>Eliminar</button>}\n' > "$AR/app/solo/page.tsx"
"$FLOWKIT" screen-map --write "$AR" > "$TMP/smar.log" 2>&1
if ! grep -q 'SM-DESTRUCTIVE-.*/residentes' "$TMP/smar.log" && grep -q 'SM-DESTRUCTIVE-.*/solo' "$TMP/smar.log" \
   && grep -q '"Eliminar residente"' "$AR/docs/ux/screen-map/edges.json" && ! grep -q 'setOpen' "$AR/docs/ux/screen-map/edges.json"; then
  ok "screen-map: an arrow onClick keeps the button label clean and a Cancelar with one is the way out; Eliminar alone is still SM-DESTRUCTIVE"
else
  nope "screen-map: arrow handlers in buttons (see $TMP/smar.log)"
fi

# a comment with > inside a <button> tag is not its end; a link named Borrar only navigates
CM="$TMP/screen-comment"; mkdir -p "$CM/app/residentes" "$CM/app/borrar"
printf '%s\n' '{ "dependencies": { "next": "15.0.0" } }' > "$CM/package.json"
cat > "$CM/app/residentes/page.tsx" <<'TSX'
export default function R(){const [open,setOpen]=useState(false);return <>
<button /* n > 3 */ onClick={() => setOpen(true)}>Eliminar residente</button>
{open && <div role="dialog" aria-modal="true"><button // a > b
 onClick={() => setOpen(false)}>Cancelar</button><button>Eliminar</button></div>}
</>}
TSX
printf 'import Link from "next/link"\nexport default function H(){return <Link href="/borrar">Borrar</Link>}\n' > "$CM/app/page.tsx"
printf 'export default function B(){return <button onClick={() => del()}>Borrar cuenta</button>}\n' > "$CM/app/borrar/page.tsx"
mkdir -p "$CM/app/nuevo"; printf 'export default function N(){return <p>n</p>}\n' > "$CM/app/nuevo/page.tsx"
printf 'import Link from "next/link"\nexport default function A(){return <Link href={/* "/viejo" */ "/nuevo"}>Ir</Link>}\n' > "$CM/app/borrar/layout.tsx"
"$FLOWKIT" screen-map --write "$CM" > "$TMP/smcm.log" 2>&1
if grep -q '"Eliminar residente"' "$CM/docs/ux/screen-map/edges.json" && ! grep -q 'onClick' "$CM/docs/ux/screen-map/edges.json" \
   && ! grep -qE 'SM-DESTRUCTIVE-.*(/residentes|"Borrar")' "$TMP/smcm.log" && grep -q 'SM-DESTRUCTIVE-.*Borrar cuenta' "$TMP/smcm.log" \
   && ! grep -q '/viejo' "$TMP/smcm.log" "$CM/docs/ux/screen-map/edges.json"; then
  ok "screen-map: comments with > inside <button> keep the label and the Cancelar; a link named Borrar is not SM-DESTRUCTIVE, a Borrar button alone is; a commented href is not an edge"
else
  nope "screen-map: comments in buttons, destructive links (see $TMP/smcm.log)"
fi

# a bare <button> wrapped by a Link only navigates; generic type args are not the end of the tag
GN="$TMP/screen-generic"; mkdir -p "$GN/app/borrar" "$GN/app/residentes"
printf '%s\n' '{ "dependencies": { "next": "15.0.0" } }' > "$GN/package.json"
printf 'import Link from "next/link"\nexport default function H(){return <main><Link href="/borrar"><button>Borrar</button></Link><Link href="/cuentas">Cuentas</Link></main>}\n' > "$GN/app/page.tsx"
printf 'export default function B(){return <main><button>Confirmar</button><button>Cancelar</button></main>}\n' > "$GN/app/borrar/page.tsx"
printf 'export default function R(){return <><button<Props<() => void>> onClick={() => setOpen(true)}>Eliminar residente</button></>}\n' > "$GN/app/residentes/page.tsx"
"$FLOWKIT" screen-map --write "$GN" > "$TMP/smgn.log" 2>&1
if ! grep -q 'SM-DESTRUCTIVE-.*"Borrar"' "$TMP/smgn.log" && grep -q 'SM-DESTRUCTIVE-.*/residentes destructive "Eliminar residente"' "$TMP/smgn.log" \
   && ! grep -q 'onClick' "$GN/docs/ux/screen-map/edges.json"; then
  ok "screen-map: a <button> inside a Link is not SM-DESTRUCTIVE; <button<Props>> keeps its label clean"
else
  nope "screen-map: button in link, generic button (see $TMP/smgn.log)"
fi

# a tag that already closed does not enclose a later href= or to= (no crash, no span, no label made of code)
CT="$TMP/screen-closed-tag"; mkdir -p "$CT/app/iconos"
printf '%s\n' '{ "dependencies": { "next": "15.0.0" } }' > "$CT/package.json"
printf 'export default function P(){ const icon = <Icon />; const href = "/foo"; return icon; }\n' > "$CT/app/iconos/page.tsx"
printf 'import Link from "next/link"\nexport default function H(){ const l = <Link />; const to = "/y"; return <main><button>Borrar</button><Link href="/k">K</Link></main> }\n' > "$CT/app/page.tsx"
"$FLOWKIT" screen-map --write "$CT" > "$TMP/smct.log" 2>&1; rc=$?
if [[ "$rc" -ne 2 ]] && ! grep -q 'Traceback\|Error' "$TMP/smct.log" && grep -q 'SM-DESTRUCTIVE-.* / destructive "Borrar"' "$TMP/smct.log" \
   && ! grep -q 'const to' "$CT/docs/ux/screen-map/edges.json"; then
  ok "screen-map: a tag closed before href= or to= is not its element; the Borrar button after it is still SM-DESTRUCTIVE"
else
  nope "screen-map: closed tag before an attribute (rc=$rc, see $TMP/smct.log)"
fi

# #317: a child's => or a literal < does not cut the link label; #318: `to = ...` outside a tag
# (after <Link />, a<b or x <y, or cfg.to) is no edge
CL="$TMP/screen-child-arrow"; mkdir -p "$CL/app/borrar" "$CL/app/cuentas" "$CL/app/salir"
printf '%s\n' '{ "dependencies": { "next": "15.0.0" } }' > "$CL/package.json"
for d in borrar cuentas; do printf 'export default function P(){return <p>x</p>}\n' > "$CL/app/$d/page.tsx"; done
cat > "$CL/app/salir/page.tsx" <<'TSX'
export default function S(){ const cfg = {}; cfg.to = "/z1"; cfg.href = "/z5"; const state = {}; state.action = "/z2";
  if (a<b) { return null; } const to = "/z3"; const ok = x <y; const href = "/z4"; const n: Array<T> = [];
  return <main><Link href="/cuentas"><span>{n < 3 ? "Poco" : "Mucho"}</span> Precio < 10 <b>Ver</b>mas<br/></Link></main> }
TSX
cat > "$CL/app/page.tsx" <<'TSX'
import Link from "next/link";
export default function H(){ const l = <Link />; const to = "/y"; const a = <a />; const href = "/cuentas";
  function out(){ window.location.href = "/salir" }
  return <main><button>Borrar</button>
    <Link href="/borrar"><button onClick={() => del()}>Quitar</button></Link>
    <Link href="/borrar"><span onKeyDown={(e) => { if (e.key) { run(() => del()) } }}>Anidada</span></Link>
    <Link href="/borrar"><b title="a => b">Texto</b></Link>
    <Link icon={<Icon />} href="/cuentas">Cuentas</Link>
    <NavLink className="p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 p-4 " to="/borrar">Ir</NavLink>
  </main> }
TSX
"$FLOWKIT" screen-map --write "$CL" > "$TMP/smcl.log" 2>&1
got="$(python3 -I -c 'import json,sys; print(sorted((e["target"], e["label"]) for e in json.load(open(sys.argv[1])) if e["type"] == "link"))' "$CL/docs/ux/screen-map/edges.json" 2>&1)"
want="[('/borrar', 'Anidada'), ('/borrar', 'Ir'), ('/borrar', 'Quitar'), ('/borrar', 'Texto'), ('/cuentas', 'Cuentas'), ('/cuentas', 'Precio < 10 Ver mas'), ('/salir', '')]"
if [[ "$got" == "$want" ]] && ! grep -q 'SM-BROKEN' "$TMP/smcl.log" && grep -q 'SM-DESTRUCTIVE-.* / destructive "Borrar"' "$TMP/smcl.log"; then
  ok "screen-map: a child's => or a literal < keeps the link label; to/href/action outside a tag (after <Link />, a<b, x <y, cfg.to, cfg.href) is no edge; a nested tag in an attribute or a long open tag keeps its Link; location.href still navigates"
else
  nope "screen-map: arrow labels and stray to= (got $got, see $TMP/smcl.log)"
fi

# a wizard's Continuar advances by state (humanize register); Ver with no destination is still friction
WZ="$TMP/screen-wizard"; mkdir -p "$WZ/app/alta"
printf '%s\n' '{ "dependencies": { "next": "15.0.0" } }' > "$WZ/package.json"
printf 'export default function A(){return <><p>Paso 1 de 3</p><button onClick={() => setStep(step + 1)}>Continuar</button></>}\n' > "$WZ/app/alta/page.tsx"
printf 'export default function H(){return <h1>Home</h1>}\n' > "$WZ/app/page.tsx"
cat > "$TMP/sm-wz.json" <<'JSON'
{ "ran": true, "routes": [
  {"path": "/", "status": 200, "h1": "Home", "links": [{"href": "/alta", "label": "Alta"}], "buttons": [{"label": "Ver", "type": "button"}], "forms": []},
  {"path": "/alta", "status": 200, "h1": "Alta", "links": [{"href": "/", "label": "Inicio"}], "buttons": [{"label": "Continuar", "type": "button"}], "forms": []}
] }
JSON
"$FLOWKIT" screen-map --observed "$TMP/sm-wz.json" "$WZ" > "$TMP/smwz.log" 2>&1
if ! grep -q 'SM-BUTTON.*Continuar' "$TMP/smwz.log" && grep -q 'SM-BUTTON.*"Ver"' "$TMP/smwz.log"; then
  ok "screen-map: a wizard Continuar is not SM-BUTTON; a Ver with no destination still is"
else
  nope "screen-map: wizard Continuar (see $TMP/smwz.log)"
fi

SMO="$TMP/screen-map-out"
git_t "$SM" init -q 2>/dev/null; git_t "$SM" add -A; git_t "$SM" commit -qm init >/dev/null 2>&1
"$FLOWKIT" screen-map --out "$SMO" "$SM" > "$TMP/smo.log" 2>&1
"$FLOWKIT" screen-map --out "$SMO" "$SM" > "$TMP/smo2.log" 2>&1
if [[ -f "$SMO/map.md" && -f "$SMO/baseline.json" && -z "$(git_t "$SM" status --porcelain)" ]] \
   && grep -q 'since: added 0, removed 0' "$TMP/smo2.log"; then
  ok "screen-map: --out writes and compares outside the repo, which stays clean"
else
  nope "screen-map: --out (see $TMP/smo.log $TMP/smo2.log)"
fi
