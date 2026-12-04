# shellcheck shell=bash
# shellcheck disable=SC2154  # REPO_DIR/TMP come from the runner
# ── ui-review's contrast snippet, run in headless Chrome against known ratios ──
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
if [[ ! -x "$CHROME" ]]; then
  CHROME="$(command -v google-chrome || command -v chromium || command -v chromium-browser || true)"
fi
UCT=""
if [[ -z "$CHROME" ]] || [[ ! -x "$CHROME" ]] || ! command -v python3 >/dev/null 2>&1; then
  echo "· Google Chrome or python3 not found -- contrast snippet test skipped (non-fatal)"
else
  UCT="$TMP/ui-contrast"; mkdir -p "$UCT"
  python3 - "$REPO_DIR/skills/ui-review/references/rendered.md" "$UCT/t.html" <<'PY'
import json, re, sys
js = re.search(r"```js\n(.*?)```", open(sys.argv[1]).read(), re.S).group(1)
body = """<p style="color:oklab(0.25 0 0)">OKLAB</p>
<div style="background:rgb(37 99 235 / 0.2)"><p style="color:rgb(37 99 235)">SEMI</p></div>
<div style="background:linear-gradient(90deg,#1e3a8a,#fde68a)"><p style="color:#fff">GRADIENT</p></div>
<div style="background:url(x.png) #000"><p style="color:#fff">IMAGE</p></div>
<div style="background:rgb(37 99 235 / 0.2)"><div style="background:rgb(37 99 235 / 0.2)"><p style="color:rgb(37 99 235)">TWICE</p></div></div>
<div style="opacity:0.4"><p style="color:#000">FADING</p></div>
<div style="background:url(x.png) #fff"><div style="background:linear-gradient(#000,#000)"><p style="color:#fff">OPAQUEGRAD</p></div></div>"""
out = "document.body.insertAdjacentHTML('beforeend','<pre id=out>'+JSON.stringify(%s)+'</pre>')" % js
open(sys.argv[2], "w").write('<!doctype html><body style="margin:0;background:#fff">%s<script>%s</script>' % (body, out))
PY
  uct_dump() { # $1 = page, $2 = out; python's timeout SIGKILLs a Chrome that hangs (no dbus, no sandbox)
    python3 -c 'import subprocess, sys
with open(sys.argv[3], "wb") as out:
    try: subprocess.run([sys.argv[1], "--headless=new", "--disable-gpu", "--user-data-dir=" + sys.argv[4],
                         "--dump-dom", "file://" + sys.argv[2]], stdout=out, stderr=subprocess.DEVNULL, timeout=60)
    except subprocess.TimeoutExpired: pass' "$CHROME" "$1" "$2" "$UCT/profile"
  }
  echo '<!doctype html><p id=probe>alive</p>' > "$UCT/probe.html"
  uct_dump "$UCT/probe.html" "$UCT/probe.out"
fi
if [[ -n "${UCT:-}" ]] && ! grep -q '>alive<' "$UCT/probe.out" 2>/dev/null; then
  echo "· headless Chrome did not render a trivial page here -- contrast snippet test skipped (non-fatal)"
elif [[ -n "${UCT:-}" ]]; then
  uct_dump "$UCT/t.html" "$UCT/dom.html"
  sed -n 's:.*<pre id="out">\(.*\)</pre>.*:\1:p' "$UCT/dom.html" > "$UCT/out.txt"
  got="$(python3 -c 'import html,json,sys; print(" ".join("%s=%s" % (r["sample"], r["ratio"]) for r in json.loads(html.unescape(open(sys.argv[1]).read()))))' "$UCT/out.txt" 2>/dev/null)"
  # hand-computed: oklab 16.0, blue on its 20% tint 3.89, on two stacked tints 3.04 (canvas
  # rounds to 8 bits, hence 3.0 prefix), white over the light gradient stop 1.26
  if [[ "$got" == *"OKLAB=15.9"* && "$got" == *"SEMI=3.89"* && "$got" == *"GRADIENT=1.25"* && "$got" == *"IMAGE=image"* \
     && "$got" == *"TWICE=3.0"* && "$got" == *"FADING=opacity"* \
     && "$got" == *"OPAQUEGRAD=21"* ]]; then
    ok "ui-review contrast snippet: oklab, semi-transparent layers, stacked translucent layers, gradient stops (an opaque one stops the walk), image and fading rows"
  else
    nope "ui-review contrast snippet: unexpected ratios: $got"
  fi
fi
