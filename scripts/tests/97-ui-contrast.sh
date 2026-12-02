# shellcheck shell=bash
# shellcheck disable=SC2154  # REPO_DIR/TMP come from the runner
# ── ui-review's contrast snippet, run in headless Chrome against known ratios ──
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
if [[ ! -x "$CHROME" ]] || ! command -v python3 >/dev/null 2>&1; then
  echo "· Google Chrome or python3 not found -- contrast snippet test skipped (non-fatal)"
else
  UC="$TMP/ui-contrast"; mkdir -p "$UC"
  python3 - "$REPO_DIR/skills/ui-review/references/rendered.md" "$UC/t.html" <<'PY'
import json, re, sys
js = re.search(r"```js\n(.*?)```", open(sys.argv[1]).read(), re.S).group(1)
body = """<p style="color:oklab(0.25 0 0)">OKLAB</p>
<div style="background:rgb(37 99 235 / 0.2)"><p style="color:rgb(37 99 235)">SEMI</p></div>
<div style="background:linear-gradient(90deg,#1e3a8a,#fde68a)"><p style="color:#fff">GRADIENT</p></div>
<div style="background:url(x.png) #000"><p style="color:#fff">IMAGE</p></div>"""
out = "document.body.insertAdjacentHTML('beforeend','<pre id=out>'+JSON.stringify(%s)+'</pre>')" % js
open(sys.argv[2], "w").write('<!doctype html><body style="margin:0;background:#fff">%s<script>%s</script>' % (body, out))
PY
  "$CHROME" --headless=new --disable-gpu --user-data-dir="$UC/profile" --dump-dom "file://$UC/t.html" 2>/dev/null \
    | sed -n 's:.*<pre id="out">\(.*\)</pre>.*:\1:p' > "$UC/out.txt"
  got="$(python3 -c 'import html,json,sys; print(" ".join("%s=%s" % (r["sample"], r["ratio"]) for r in json.loads(html.unescape(open(sys.argv[1]).read()))))' "$UC/out.txt" 2>/dev/null)"
  # oklab dark text passes, blue on its own 20% tint and white over a light gradient stop fail
  if [[ "$got" == *"OKLAB=15.9"* && "$got" == *"SEMI=3.89"* && "$got" == *"GRADIENT=1.25"* && "$got" == *"IMAGE=image"* ]]; then
    ok "ui-review contrast snippet: oklab, semi-transparent layers, gradient stops and image rows measured"
  else
    nope "ui-review contrast snippet: unexpected ratios: $got"
  fi
fi
