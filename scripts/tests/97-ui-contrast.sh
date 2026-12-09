# shellcheck shell=bash
# shellcheck disable=SC2154  # REPO_DIR/TMP come from the runner
# ── ui-review's contrast and a11y snippets, run in headless Chrome against known pages ──
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
if [[ ! -x "$CHROME" ]]; then
  CHROME="$(command -v google-chrome || command -v chromium || command -v chromium-browser || true)"
fi
if [[ -z "$CHROME" ]] || [[ ! -x "$CHROME" ]] || ! command -v python3 >/dev/null 2>&1; then
  echo "· Google Chrome or python3 not found -- contrast snippet test skipped (non-fatal)"
else
  UCT="$TMP/ui-contrast"; mkdir -p "$UCT"
  python3 - "$REPO_DIR/skills/ui-review/references/rendered.md" "$UCT/t.html" "$UCT/dark.html" "$REPO_DIR/skills/ui-review/references/a11y.md" "$UCT/a11y.html" <<'PY'
import json, re, sys
snips = lambda p: re.findall(r"```js\n(.*?)```", open(p).read(), re.S)
js = snips(sys.argv[1])[0]
body = """<p style="color:oklab(0.25 0 0)">OKLAB</p>
<div style="background:rgb(37 99 235 / 0.2)"><p style="color:rgb(37 99 235)">SEMI</p></div>
<div style="background:linear-gradient(90deg,#1e3a8a,#fde68a)"><p style="color:#fff">GRADIENT</p></div>
<div style="background:url(x.png) #000"><p style="color:#fff">IMAGE</p></div>
<div style="background:rgb(37 99 235 / 0.2)"><div style="background:rgb(37 99 235 / 0.2)"><p style="color:rgb(37 99 235)">TWICE</p></div></div>
<div style="opacity:0.4"><p style="color:#000">FADING</p></div>
<div style="background:url(x.png) #fff"><div style="background:linear-gradient(#000,#000)"><p style="color:#fff">OPAQUEGRAD</p></div></div>
<style>.sr{position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0,0,0,0)}.ph::placeholder{color:#999}.bf::before{content:"BEFORE";color:#c00}</style>
<span class="sr" style="color:#fff">SRONLY</span>
<p style="background:linear-gradient(90deg,#000,#777);-webkit-background-clip:text;background-clip:text;-webkit-text-fill-color:transparent">GRADTEXT</p>
<button disabled style="color:#aaa;background:#fff;border:0">DISABLED</button>
<input class="ph" placeholder="PLACEHOLDER" style="background:#fff;border:1px solid #000">
<span class="bf"></span>"""
out = "document.body.insertAdjacentHTML('beforeend','<pre id=out>'+JSON.stringify(%s)+'</pre>')" % js
open(sys.argv[2], "w").write('<!doctype html><body style="margin:0;background:#fff"><p>alive</p>%s<script>%s</script>' % (body, out))
# a dark color-scheme with no background of its own: the canvas is dark, not white
open(sys.argv[3], "w").write('<!doctype html><html style="color-scheme:dark"><body style="margin:0"><p>alive</p><p style="color:#555">DARK</p><script>%s</script>' % out)
sem, probe = snips(sys.argv[4])[:2]
# no lang, no <main>; one field under a fixed header, one button with no ring
gif = 'src="data:image/gif;base64,R0lGODlhAQABAAAAACw=" width="10" height="10"'
page = """<!doctype html><html><body style="margin:0"><p>alive</p>
<div style="position:fixed;top:0;left:0;right:0;height:80px;background:#000;z-index:10">HEADER</div>
<input id="covered" aria-label="Covered" style="position:absolute;top:20px;left:10px">
<div style="margin-top:120px"><label for="ok">Email</label><input id="ok"><input id="nolabel" placeholder="Search">
<button aria-label="Close"><svg width="10" height="10"></svg></button><button id="icon"><svg width="10" height="10"></svg></button>
<button id="plain" style="outline:none;box-shadow:none">Plain</button><img %s><img alt="" %s>
<h1>Title</h1><h3>Skip</h3><h1>Again</h1><span id="dup">a</span><span id="dup">b</span><input aria-invalid="true" aria-label="Bad"></div>
<script>const sem = %s; const probe = () => %s;
document.getElementById('covered').focus(); const f1 = probe();
document.getElementById('plain').focus(); const f2 = probe();
const o = document.createElement('pre'); o.id = 'out'; o.textContent = JSON.stringify({sem, f1, f2}); document.body.append(o)</script>""" % (gif, gif, sem, probe)
open(sys.argv[5], "w").write(page)
PY
  # python's timeout SIGKILLs a Chrome that hangs (no dbus, no sandbox); <p>alive</p> renders without JS.
  # A healthy Chrome renders in a few seconds, so a hung one costs 20s, not a minute.
  for page in t dark a11y; do
    python3 -c 'import subprocess, sys
with open(sys.argv[3], "wb") as out:
    try: subprocess.run([sys.argv[1], "--headless=new", "--disable-gpu", "--user-data-dir=" + sys.argv[4],
                         "--dump-dom", "file://" + sys.argv[2]], stdout=out, stderr=subprocess.DEVNULL, timeout=int(sys.argv[5]))
    except subprocess.TimeoutExpired: pass' "$CHROME" "$UCT/$page.html" "$UCT/$page.dom" "$UCT/profile" "${FLOWKIT_CHROME_TIMEOUT:-20}"
    grep -q '<p>alive</p>' "$UCT/$page.dom" || break
  done
fi
if [[ -n "${UCT:-}" ]] && ! { grep -q '<p>alive</p>' "$UCT/t.dom" && grep -q '<p>alive</p>' "$UCT/dark.dom"; } 2>/dev/null; then
  echo "· headless Chrome did not render the page here -- contrast snippet test skipped (non-fatal)"
elif [[ -n "${UCT:-}" ]]; then
  got="$(for page in t dark; do sed -n 's:.*<pre id="out">\(.*\)</pre>.*:\1:p' "$UCT/$page.dom" 2>/dev/null \
    | python3 -c 'import html,json,sys; print(" ".join("%s=%s" % (r["sample"], r["ratio"]) for r in json.loads(html.unescape(sys.stdin.read()))))' 2>/dev/null; done | tr '\n' ' ')"
  # hand-computed: oklab 16.0, blue on its 20% tint 3.89, on two stacked tints 3.04 (canvas
  # rounds to 8 bits, hence 3.0 prefix), white over the light gradient stop 1.26
  if [[ "$got" == *"OKLAB=15.9"* && "$got" == *"SEMI=3.89"* && "$got" == *"GRADIENT=1.25"* && "$got" == *"IMAGE=image"* \
     && "$got" == *"TWICE=3.0"* && "$got" == *"FADING=opacity"* \
     && "$got" == *"OPAQUEGRAD=21"* ]]; then
    ok "ui-review contrast snippet: oklab, semi-transparent layers, stacked translucent layers, gradient stops (an opaque one stops the walk), image and fading rows"
  else
    nope "ui-review contrast snippet: unexpected ratios: $got"
  fi
  # gradient text measures its own stops (#777 on white 4.48); dark canvas #555 on Chrome's #121212 2.51 (7.46 on white)
  if [[ "$got" != *SRONLY* && "$got" == *"GRADTEXT=4.48"* && "$got" == *"DISABLED=inactive"* \
     && "$got" == *"PLACEHOLDER=2.85"* && "$got" == *"BEFORE=5.8"* && "$got" == *"DARK=2.5"* ]]; then
    ok "ui-review contrast snippet: sr-only skipped, gradient text, disabled as inactive, placeholder, ::before text, dark color-scheme canvas"
  else
    nope "ui-review contrast snippet: new cases wrong: $got"
  fi
fi
if [[ -n "${UCT:-}" ]] && ! grep -q '<p>alive</p>' "$UCT/a11y.dom" 2>/dev/null; then
  echo "· headless Chrome did not render the a11y page -- a11y snippet test skipped (non-fatal)"
elif [[ -n "${UCT:-}" ]]; then
  a11y="$(sed -n 's:.*<pre id="out">\(.*\)</pre>.*:\1:p' "$UCT/a11y.dom" | python3 -c 'import html, json, sys
o = json.loads(html.unescape(sys.stdin.read()))
print(" ".join(sorted("%s:%s" % (r["check"], r["id"] or r["detail"]) for r in o["sem"])),
      "f1=%s/%s f2=%s/%s" % (o["f1"]["obscured"], o["f1"]["ring"], o["f2"]["obscured"], o["f2"]["ring"]))' 2>/dev/null)"
  want="alt: duplicate-id:dup error-link: h1-count:2 h1 heading-skip:h1 -> h3 label:nolabel landmark:no <main> lang: name:icon"
  if [[ "$a11y" == "$want f1=True/"* && "$a11y" == *" f2=False/False" ]]; then
    ok "ui-review a11y snippets: label, name, alt, lang, landmark, heading skip, duplicate id, error link; focus under a fixed header is obscured, a ring-less button is caught"
  else
    nope "ui-review a11y snippets: got '$a11y', want '$want f1=True/* f2=False/False'"
  fi
fi
