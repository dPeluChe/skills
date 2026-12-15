# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT/REPO_DIR come from 00-helpers.sh via the runner
# ── seo-scan --json: one schema-valid document on stdout, stable fingerprints, text and exit codes kept ──

seo_json_check() { python3 -I "$REPO_DIR/scripts/tests/seo_json_check.py" "$@"; } # $1 json, $2 tool, $3 status
fps() { python3 -I -c 'import json,sys; print("\n".join(f["fingerprint"] for f in json.load(open(sys.argv[1]))["findings"]))' "$1"; }

SJ="$TMP/seo-json"; mkdir -p "$SJ"
( cd "$SJ" && bash "$REPO_DIR/evals/seo-review-landing/fixture.sh" ) > /dev/null 2>&1
rc=0; "$FLOWKIT" seo-scan "$SJ" > "$TMP/sj-text.log" 2>&1 || rc=$?
rj=0; "$FLOWKIT" seo-scan --json "$SJ" > "$TMP/sj1.json" 2> "$TMP/sj1.err" || rj=$?
rj2=0; "$FLOWKIT" seo-scan "$SJ" --json > "$TMP/sj2.json" 2> /dev/null || rj2=$?
n_text="$(grep -c '^  x ' "$TMP/sj-text.log")"
n_json="$(python3 -I -c 'import json,sys; print(len(json.load(open(sys.argv[1]))["findings"]))' "$TMP/sj1.json" 2>/dev/null)"
if [[ "$rc" -eq 1 && "$rj" -eq 1 && "$rj2" -eq 1 ]] && seo_json_check "$TMP/sj1.json" seo-scan findings > "$TMP/sj-schema.log" 2>&1 \
   && [[ "$n_text" -gt 0 && "$n_text" == "$n_json" ]] && grep -q '^-- seo-scan (' "$TMP/sj1.err" \
   && [[ "$(python3 -I "$REPO_DIR/scripts/tests/seo_json_check.py" --text "$TMP/sj1.json")" == "$(grep '^  x ' "$TMP/sj-text.log")" ]] \
   && ! grep -q '^-- seo-scan (' "$TMP/sj1.json"; then
  ok "seo-scan --json: schema-valid document on stdout, the header on stderr, the text run's x lines rebuilt from it, exit 1"
else nope "seo-scan --json: document (rc=$rc/$rj/$rj2, text=$n_text json=$n_json, $(cat "$TMP/sj-schema.log" 2>/dev/null), see $TMP/sj1.json)"; fi

# same input, same fingerprints; the message is not hashed, the rule, place and evidence are
if [[ "$(fps "$TMP/sj1.json")" == "$(fps "$TMP/sj2.json")" ]] && python3 -I - "$REPO_DIR" > "$TMP/sj-fp.log" 2>&1 <<'PY'
import sys
sys.path.insert(0, sys.argv[1] + "/scripts/lib")
from seo_json import fingerprint as fp, norm_url as nu
base = fp("SEO-05", "about.html", "xx")
checks = {
    "rule changes it": fp("SEO-06", "about.html", "xx") != base,
    "place changes it": fp("SEO-05", "pricing.html", "xx") != base,
    "evidence changes it": fp("SEO-05", "about.html", "yy") != base,
    "a repeat gets its own": fp("SEO-05", "about.html", "xx", 2) != base,
    "whitespace in evidence does not": fp("SEO-05", "about.html", " x x ") == base,
    "url normalized": nu("HTTPS://WWW.Example.com/a/?utm_source=x&id=2#top") == "https://example.com/a?id=2",
    "bare host keeps no slash": nu("https://example.com/") == "https://example.com",
    "path loses its slash": nu("/about/") == "/about" and nu("/") == "/" and nu("") == "",
    "only http(s) is a URL": nu("og:image") == "og:image" and nu("PerplexityBot") == "PerplexityBot",
}
import seo_checks
r = seo_checks.Report()
r.x("L-01", "http://example.com/", "settles elsewhere", "elsewhere")
r.x("L-01", "http://www.example.com/", "settles elsewhere", "elsewhere")
fps = [fp(f[4], f[2], f[5], f[6]) for f in r.found]
checks["www and bare host get two fingerprints"] = len(set(fps)) == 2 and r.found[0][0] != r.found[1][0]
bad = [k for k, v in checks.items() if not v]
print("fingerprint:", ", ".join(bad) or "ok")
sys.exit(1 if bad else 0)
PY
then ok "seo-scan --json: fingerprints equal across two runs; rule, place and evidence change them; URLs normalized"
else nope "seo-scan --json: fingerprints ($(cat "$TMP/sj-fp.log"))"; fi

# not run stays exit 2 with one document; ignored findings are listed, not dropped silently
rn=0; "$FLOWKIT" seo-scan --json "$TMP/seo-json-none" > "$TMP/sj3.json" 2> "$TMP/sj3.err" || rn=$?
mkdir -p "$SJ/.seo-review"
python3 -I -c 'import json,sys; f=json.load(open(sys.argv[1]))["findings"][0]; print("- %s: accepted" % f["id"])' "$TMP/sj1.json" > "$SJ/.seo-review/ignore.md"
ri=0; "$FLOWKIT" seo-scan --json "$SJ" > "$TMP/sj4.json" 2> /dev/null || ri=$?
ru=0; "$FLOWKIT" seo-scan --jsn "$SJ" > "$TMP/sj6.out" 2> "$TMP/sj6.err" || ru=$?
nul="$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["ignore_file"])' "$TMP/sj1.json" 2>/dev/null)"
ign="$(python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); print(len(d["ignored"]), len(d["findings"]))' "$TMP/sj4.json" 2>/dev/null)"
if [[ "$rn" -eq 2 && "$ri" -eq 1 && "$ru" -eq 2 && "$nul" == None ]] && [[ ! -s "$TMP/sj6.out" ]] && grep -q '^usage: flowkit seo-scan' "$TMP/sj6.err" \
   && seo_json_check "$TMP/sj3.json" seo-scan not_run > /dev/null 2>&1 && grep -q 'no such directory' "$TMP/sj3.err" \
   && [[ "$ign" == "1 $((n_json - 1))" ]] && seo_json_check "$TMP/sj4.json" seo-scan findings > /dev/null 2>&1; then
  ok "seo-scan --json: not run is exit 2 with a document; an ignored id moves to ignored (exit 1); no ignore file is null; a bad flag is usage, exit 2"
else nope "seo-scan --json: not run / ignored / usage (rc=$rn/$ri/$ru, ignore_file=$nul, ignored+found='$ign' of $n_json, see $TMP/sj3.json $TMP/sj4.json $TMP/sj6.err)"; fi

# a crash under --json is exit 2 with a not_run document on stdout, the reason on stderr, no traceback
rc=0; python3 -I -c "import sys; sys.path.insert(0, '$REPO_DIR/scripts/lib'); import seo_scan as s; s.Scan.load = lambda self: 1 / 0
s.seo_json.JSON = True; sys.argv = ['seo_scan', '$SJ']; sys.exit(s.seo_json.run(s.main, 'seo-scan'))" > "$TMP/sj5.json" 2> "$TMP/sj5.err" || rc=$?
if [[ "$rc" -eq 2 ]] && seo_json_check "$TMP/sj5.json" seo-scan not_run > /dev/null 2>&1 \
   && grep -q 'not run: ZeroDivisionError' "$TMP/sj5.err" && ! grep -q Traceback "$TMP/sj5.err"; then
  ok "seo-scan --json: an unexpected exception is exit 2 with a not_run document, never a traceback"
else nope "seo-scan --json: crash (rc=$rc, see $TMP/sj5.json $TMP/sj5.err)"; fi
