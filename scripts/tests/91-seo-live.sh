# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT/REPO_DIR come from 00-helpers.sh via the runner
# ── flowkit seo-live against a local fixture server (offline); severity table vs the docs ──

if python3 -I - "$REPO_DIR" > "$TMP/sev.log" 2>&1 <<'PY'
import re, sys
root = sys.argv[1]
sys.path.insert(0, root + "/scripts/lib")
from seo_checks import SEVERITY
lv = lambda t: set(re.findall(r"blocks|weakens|polish", t))
docs = {}
checks = open(root + "/skills/seo-review/references/checks.md").read().split("## Severity by id")[1]
for row in re.findall(r"^\| (blocks|weakens|polish) \|([^|]+)\|", checks, re.M):
    for i in re.findall(r"SEO-\d\d", row[1]):
        docs.setdefault(i, set()).add(row[0])
for row in re.findall(r"^\| (L-\d\d) \|.*\|([^|]+)\|\s*$", open(root + "/skills/seo-review/references/live.md").read(), re.M):
    docs[row[0]] = lv(row[1])
code = {k: set().union(*(lv(x) for x in (v.values() if isinstance(v, dict) else [v]))) for k, v in SEVERITY.items()}
bad = sorted(k for k in set(docs) | set(code) if docs.get(k) != code.get(k))
print("disagree:", ", ".join("%s docs=%s code=%s" % (k, sorted(docs.get(k, ())), sorted(code.get(k, ()))) for k in bad) or "none")
sys.exit(1 if bad or len(docs) < 23 else 0)
PY
then ok "seo severity: SEVERITY in seo_checks.py matches checks.md § Severity by id and live.md's L- table"
else nope "seo severity: table and docs disagree ($(cat "$TMP/sev.log"))"; fi

# L-01 hops: http to https on the same host does not count, any other extra hop does
if python3 -I - "$REPO_DIR" > "$TMP/hops.log" 2>&1 <<'PY'
import argparse, sys
sys.path.insert(0, sys.argv[1] + "/scripts/lib")
from seo_live import Live
A, S, W = "http://a.example/", "https://a.example/", "https://www.a.example/"
cases = [([A, S, W], False), ([A, W], False), (["http://www.a.example/", W], False), ([S, W], False),
         (["http://www.a.example/", W, W + "es"], True), ([A, W, W + "es"], True), ([A, S, W, W + "es"], True), ([S, "https://b.example/", W], True)]
bad = []
for urls, want in cases:
    live = Live("https://www.a.example", argparse.Namespace(redirect_from=[]), [])
    live.chain = lambda entry, urls=urls: ([(u, 301) for u in urls[:-1]] + [(urls[-1], 200)], {}, "", None)
    said = []
    live.x = lambda rule, where, text, key: said.append(key)
    live.redirects(urls[0])
    if said != (["hops"] if want else []):
        bad.append("%s said %s" % (" -> ".join(urls), said))
print("; ".join(bad) or "all as expected")
sys.exit(bool(bad))
PY
then ok "seo-live: L-01 leaves out the http to https hop on the same host and still names every other extra hop"
else nope "seo-live: L-01 hops ($(cat "$TMP/hops.log"))"; fi

seo_server() { # $1 mode; returns once the server listens; port and PID in $TMP/sl-$1.port, output in $TMP/sl-$1.err
  rm -f "$TMP/sl-$1.port"
  python3 -u -I "$REPO_DIR/scripts/tests/seo_live_server.py" "$1" "$TMP/sl-$1.port" > "$TMP/sl-$1.err" 2>&1 \
    || nope "seo-live: the $1 fixture server did not start: $(cat "$TMP/sl-$1.err")"
}
seo_server broken; seo_server clean
PB="$(cut -d' ' -f1 "$TMP/sl-broken.port" 2>/dev/null)"; PC="$(cut -d' ' -f1 "$TMP/sl-clean.port" 2>/dev/null)"
live() { # $1 port, $2 log; the fixture serves 127.0.0.1 and localhost as two hosts
  rc=0; NO_PROXY='*' no_proxy='*' "$FLOWKIT" seo-live "http://127.0.0.1:$1" --noindex /admin --also "http://localhost:$1/" \
    --from "http://127.0.0.1:$1/old" > "$2" 2>&1 || rc=$?
}
live "$PB" "$TMP/sl1.log"
m="$(missing_lines "$TMP/sl1.log" '/old: 2 hops to' 'temporary redirect (302)' '[weakens] /seo-live-missing-page-check: a path that does not exist answers 200' \
  '[blocks] /robots.txt: answers 200 with text/html' '[polish] /llms.txt: answers 200 with text/html' '/admin: answers 200 with neither X-Robots-Tag' \
  "http://localhost:$PB/: serves the site with 200, no noindex" 'not assessed: L-06 HSTS (the canonical URL is not https)' \
  '/about and /about/ both answer 200' 'og:image: /og-missing.png answers 200, text/html' 'twitter:image: /og-heavy.png weighs over 5 MB' 'canonical: http://www.127.0.0.1' '[polish] icon: /icon-missing.svg answers 200, text/html' '[polish] manifest: /site.webmanifest answers 200, text/html' \
  '[blocks for that engine] PerplexityBot: refused to this user-agent (403' 'note: L-10 a WAF can refuse a spoofed user-agent')"
if [[ "$rc" -eq 1 && -z "$m" ]] && ! grep -qE 'x L-10-[0-9a-f]+ .*(Googlebot|Bingbot)|JSON-LD (url|logo)' "$TMP/sl1.log"; then
  ok "seo-live: one planted defect per L- id is found with its severity; the other bots and same-host JSON-LD pass"
else nope "seo-live: broken fixture (rc=$rc, port '$PB', missing:$m, see $TMP/sl1.log; server: $(cat "$TMP/sl-broken.err"))"; fi
m="$(missing_lines "$TMP/sl1.log" 'x L-02-' 'x L-03-' 'x L-05-' 'x L-07-' 'x L-08-' 'x L-09-')"
if [[ -z "$m" ]]; then
  ok "seo-live: L-02, L-03, L-05, L-07, L-08 and L-09 ids are pinned on the broken fixture"
else nope "seo-live: L- ids on the broken fixture (missing:$m, see $TMP/sl1.log)"; fi
live "$PC" "$TMP/sl2.log"
if [[ "$rc" -eq 0 ]] && grep -q 'ok seo-live: no findings among what was assessed' "$TMP/sl2.log" && ! grep -q ' x L-' "$TMP/sl2.log"; then
  ok "seo-live: a clean fixture exits 0 (301 and 308 redirects, 404, text/plain, X-Robots-Tag, image types)"
else nope "seo-live: clean fixture (rc=$rc, port '$PC', see $TMP/sl2.log; server: $(cat "$TMP/sl-clean.err"))"; fi
rc=0; NO_PROXY='*' no_proxy='*' "$FLOWKIT" seo-live "http://127.0.0.1:$PC" --from "http://127.0.0.1:$PC/evil" --also=-K/etc/passwd \
  --page about > "$TMP/sl5.log" 2>&1 || rc=$?
m="$(missing_lines "$TMP/sl5.log" "note: L-01 http://127.0.0.1:$PC/evil: no answer (refused: file:///etc/passwd is not an http(s) URL)" \
  'note: L-04 -K/etc/passwd: no answer (refused: -K/etc/passwd is not an http(s) URL)')"
if [[ "$rc" -eq 0 && -z "$m" ]] && ! grep -qE 'root:|Traceback' "$TMP/sl5.log"; then
  ok "seo-live: a redirect to file:// and a value starting with - are refused before curl, nothing read"
else nope "seo-live: untrusted URLs (rc=$rc, port '$PC', missing:$m, see $TMP/sl5.log; server: $(cat "$TMP/sl-clean.err"))"; fi
# --json on the live fixture: same findings and exit as the text run, stable fingerprints, not run still a document
jl() { rc=0; NO_PROXY='*' no_proxy='*' "$FLOWKIT" seo-live "http://127.0.0.1:$PB" --noindex /admin --also "http://localhost:$PB/" \
  --from "http://127.0.0.1:$PB/old" --json > "$1" 2> /dev/null || rc=$?; }
jl "$TMP/slj1.json"; r1=$rc; jl "$TMP/slj2.json"; r2=$rc
fp() { python3 -I -c 'import json,sys; print(" ".join(f["fingerprint"] for f in json.load(open(sys.argv[1]))["findings"]))' "$1" 2>/dev/null; }
rc=0; NO_PROXY='*' no_proxy='*' "$FLOWKIT" seo-live "http://127.0.0.1:$PC" --json > "$TMP/slj4.json" 2> /dev/null || rc=$?; rcl=$rc
rn=0; "$FLOWKIT" seo-live notaurl --json > "$TMP/slj3.json" 2> /dev/null || rn=$?
chk="$REPO_DIR/scripts/tests/seo_json_check.py"
if [[ "$r1" -eq 1 && "$r2" -eq 1 && "$rn" -eq 2 ]] && python3 -I "$chk" "$TMP/slj1.json" seo-live findings > "$TMP/slj.log" 2>&1 \
   && [[ -n "$(fp "$TMP/slj1.json")" && "$(fp "$TMP/slj1.json")" == "$(fp "$TMP/slj2.json")" ]] \
   && [[ "$(python3 -I "$chk" --text "$TMP/slj1.json")" == "$(grep '^  x ' "$TMP/sl1.log")" ]] \
   && python3 -I "$chk" "$TMP/slj3.json" seo-live not_run >> "$TMP/slj.log" 2>&1 \
   && [[ "$rcl" -eq 0 ]] && python3 -I "$chk" "$TMP/slj4.json" seo-live clean >> "$TMP/slj.log" 2>&1; then
  ok "seo-live --json: schema-valid, the text run's x lines rebuilt from it, fingerprints equal across runs, clean exit 0, not run exit 2"
else nope "seo-live --json (rc=$r1/$r2/$rcl/$rn, $(cat "$TMP/slj.log" 2>/dev/null), see $TMP/slj1.json)"; fi

# coverage: the live checks that ran are listed per place; L-04 without --also stays not_assessed with its rule id
NO_PROXY='*' no_proxy='*' "$FLOWKIT" seo-live "http://127.0.0.1:$PC" --page /down --json > "$TMP/slj5.json" 2> /dev/null || true
lc="$(python3 -I -c 'import json,sys
ids = lambda p, k: {r["rule_id"] for r in json.load(open(p))["coverage"][k]}
print(all(x in ids(sys.argv[1], "assessed") for x in ("L-01", "L-02", "L-03", "L-04", "L-05", "L-08", "L-10")),
      "L-04" in ids(sys.argv[2], "not_assessed") and "L-04" not in ids(sys.argv[2], "assessed") and "L-07" in ids(sys.argv[2], "assessed"),
      "L-07" not in ids(sys.argv[3], "not_assessed") | ids(sys.argv[3], "assessed") and "L-02" in ids(sys.argv[3], "assessed"))' \
  "$TMP/slj1.json" "$TMP/slj4.json" "$TMP/slj5.json" 2>/dev/null)"
if [[ "$lc" == "True True True" ]]; then
  ok "seo-live --json: coverage lists L-01..L-05, L-08 and L-10 where they ran; L-04 with no --also is not assessed, tagged; L-07 only when an inner 200 was compared"
else nope "seo-live --json: coverage ($lc, see $TMP/slj1.json)"; fi
kill "$(cut -d' ' -f2 "$TMP/sl-broken.port")" "$(cut -d' ' -f2 "$TMP/sl-clean.port")" 2>/dev/null
rc=0; NO_PROXY='*' no_proxy='*' "$FLOWKIT" seo-live "http://127.0.0.1:$PB" > "$TMP/sl3.log" 2>&1 || rc=$?
rc2=0; "$FLOWKIT" seo-live notaurl > "$TMP/sl4.log" 2>&1 || rc2=$?
if [[ "$rc" -eq 2 && "$rc2" -eq 2 ]] && grep -q 'seo-live: not run: .* did not answer 200' "$TMP/sl3.log" \
   && grep -q 'not an http(s) URL' "$TMP/sl4.log" && ! grep -q Traceback "$TMP/sl3.log"; then
  ok "seo-live: a host that does not answer and a non-URL exit 2 (not run), never 0 or 1"
else nope "seo-live: not run (rc=$rc/$rc2, see $TMP/sl3.log $TMP/sl4.log)"; fi
