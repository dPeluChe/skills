"""css_color: CSS color text to sRGB and the WCAG ratio, for design-health and ui-scan (stdlib only)."""
import math
import re


def num(s, scale=1.0):
    s = s.strip()
    return float(s[:-1]) / 100 * scale if s.endswith("%") else float(re.sub(r"deg$", "", s))


def enc(c):
    c = min(max(c, 0.0), 1.0)
    return 12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055


def color(v): # channels clamped: an out-of-range rgb() must not reach lum() as a negative power
    c = parse(v)
    return c and [min(max(x, 0.0), 1.0) for x in c]


def parse(v):
    v = v.strip().lower()
    m = re.fullmatch(r"#([0-9a-f]{3,4}|[0-9a-f]{6}|[0-9a-f]{8})", v)
    if m:
        h = m.group(1)
        if len(h) in (3, 4): h = "".join(c * 2 for c in h)
        p = [int(h[i:i + 2], 16) / 255 for i in range(0, len(h), 2)]
        return (p + [1.0])[:4]
    m = re.fullmatch(r"(rgba?|hsla?|oklch|oklab)\((.*)\)", v)
    if not m: return None
    f, body = m.groups()
    parts = re.split(r"[\s,/]+", body.strip())
    if len(parts) not in (3, 4): return None
    try:
        a = num(parts[3]) if len(parts) > 3 else 1.0
        if f.startswith("rgb"): return [num(x, 255) / 255 for x in parts[:3]] + [a]
        if f.startswith("hsl"):
            h, s, l = num(parts[0]) % 360, num(parts[1]), num(parts[2])
            k = lambda n: (n + h / 30) % 12
            c = s * min(l, 1 - l)
            return [l - c * max(-1, min(k(n) - 3, 9 - k(n), 1)) for n in (0, 8, 4)] + [a]
        L = num(parts[0])
        if f == "oklch":
            C, H = num(parts[1], 0.4), num(parts[2])
            A, B = C * math.cos(math.radians(H)), C * math.sin(math.radians(H))
        else: A, B = num(parts[1], 0.4), num(parts[2], 0.4)
        l_ = (L + 0.3963377774 * A + 0.2158037573 * B) ** 3
        m_ = (L - 0.1055613458 * A - 0.0638541728 * B) ** 3
        s_ = (L - 0.0894841775 * A - 1.2914855480 * B) ** 3
        lin = (4.0767416621 * l_ - 3.3077115913 * m_ + 0.2309699292 * s_,
               -1.2684380046 * l_ + 2.6097574011 * m_ - 0.3413193965 * s_,
               -0.0041960863 * l_ - 0.7034186147 * m_ + 1.7076147010 * s_)
        return [enc(c) for c in lin] + [a]
    except (ValueError, IndexError): return None


def over(t, b): return [t[i] * t[3] + b[i] * (1 - t[3]) for i in range(3)] + [1.0]


def lum(c):
    g = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c[:3]]
    return 0.2126 * g[0] + 0.7152 * g[1] + 0.0722 * g[2]


def ratio(fg, bg, under=(1.0, 1.0, 1.0, 1.0)):
    """WCAG contrast of fg painted on bg; a translucent bg sits on `under`."""
    bg = over(bg, under)
    x, y = sorted((lum(over(fg, bg)), lum(bg)), reverse=True)
    return (x + 0.05) / (y + 0.05)
