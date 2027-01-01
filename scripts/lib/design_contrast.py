"""design_contrast: DESIGN.md component pairs under WCAG, for design-health.

Reads `path<US>value` lines on stdin; prints `x<US>msg` (under the ratio) and `n<US>msg` (half a pair, unreadable).
"""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from css_color import color, ratio  # noqa: E402

vals = dict(l.rstrip("\n").split("\x1f", 1) for l in sys.stdin if "\x1f" in l)


def res(v, d=0):
    m = re.fullmatch(r"\{([A-Za-z0-9_.-]+)\}", (v or "").strip())
    if not m: return (v or "").strip() or None
    return res(vals.get(m.group(1)), d + 1) if d < 8 else None


def px(v):
    m = re.fullmatch(r"(\d+(?:\.\d+)?|\.\d+)(px|rem|em)?", (v or "").strip())
    return float(m.group(1)) * (16 if m.group(2) in ("rem", "em") else 1) if m else 0.0


comps = sorted({k.split(".")[1] for k in vals if k.startswith("components.") and k.count(".") >= 2})
for n in comps:
    if n.endswith("-disabled"): continue
    p = "components." + n
    fg_v, bg_v = vals.get(p + ".textColor"), vals.get(p + ".backgroundColor")
    if not fg_v and not bg_v: continue
    if not (fg_v and bg_v):
        has, lacks = ("textColor", "backgroundColor") if fg_v else ("backgroundColor", "textColor")
        print("n\x1f%s has %s but no %s: contrast not checked" % (p, has, lacks)); continue
    fg_r, bg_r = res(fg_v), res(bg_v)
    if fg_r is None or bg_r is None: continue
    fg, bg = color(fg_r), color(bg_r)
    if not fg or not bg:
        print("n\x1f%s: %s on %s is not a color this check reads: contrast not checked" % (p, fg_r, bg_r)); continue
    got = ratio(fg, bg)
    t = (vals.get(p + ".typography") or "").strip()
    t = t[1:-1] if t.startswith("{") else ""
    size = px(res(vals.get(p + ".fontSize")) or res(vals.get(t + ".fontSize")))
    w = str(res(vals.get(p + ".fontWeight")) or res(vals.get(t + ".fontWeight")) or "400").lower()
    w = 700 if w == "bold" else float(w) if re.fullmatch(r"[\d.]+", w) else 400
    need = 3.0 if size >= 24 or (size >= 18.66 and w >= 700) else 4.5
    if got < need:
        print("x\x1f%s: text %s on %s is %.2f:1, under %g:1 (WCAG 1.4.3)" % (p, fg_r, bg_r, got, need))
