"""ui_tokens: contrast between a stylesheet's color variables, per theme, for ui-scan (UI-53).

`python3 -I ui_tokens.py <css files>` prints one ui-scan row per pair under WCAG:
file<TAB>line<TAB>id<TAB>label<TAB>basis<TAB>text. Pairs follow the naming most kits share:
`x-foreground` on `x`, `foreground` and `muted-foreground` on `background`, `ring` and `input` on `background`.
"""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from css_color import color, ratio  # noqa: E402
from fsutil import read  # noqa: E402

RULE = re.compile(r"([^{};]+)\{([^{}]*)\}")
VAR = re.compile(r"(?:^|[;\s])(--[\w-]+)\s*:\s*([^;]+)")
DARK = re.compile(r"\.dark\b|(?:theme|mode|scheme)[\w-]*[~|^$*]?=\s*[\"']?[\w-]*dark", re.I)
LIGHT = re.compile(r"^(?:(?::root|html)(?::not\([^)]*dark[^)]*\))?|:host|@theme(?:\s+\w+)?"
                   r"|(?::root|html)?(?:\.light|\[data-(?:theme|mode|color-scheme)=[\"']?light[\"']?\]))$", re.I)
NAMED = {"white": "#fff", "black": "#000", "silver": "#c0c0c0", "gray": "#808080", "grey": "#808080", "red": "#f00",
         "maroon": "#800000", "yellow": "#ff0", "olive": "#808000", "lime": "#0f0", "green": "#008000", "aqua": "#0ff",
         "teal": "#008080", "blue": "#00f", "navy": "#000080", "fuchsia": "#f0f", "purple": "#800080", "orange": "#ffa500"}
BARE = re.compile(r"^[\d.]+(?:deg)?\s+[\d.]+%\s+[\d.]+%(?:\s*/\s*[\d.]+%?)?$")


def blocks(text):
    """(theme, name, value, line, weight of its selector) per variable; a :root inside prefers-color-scheme: dark is the dark theme."""
    text = re.sub(r"/\*.*?\*/", lambda m: re.sub(r"[^\n]", " ", m.group(0)), text, flags=re.S)
    media = []
    for m in re.finditer(r"@media[^{]*prefers-color-scheme:\s*dark[^{]*\{", text, re.I):
        depth, i = 1, m.end()
        while i < len(text) and depth:
            depth += {"{": 1, "}": -1}.get(text[i], 0)
            i += 1
        media.append((m.start(), i))
    for m in RULE.finditer(text):
        sels = [s.strip() for s in m.group(1).split(",")]
        if any(DARK.search(s) and ":not" not in s for s in sels):
            theme = "dark"
        elif any(a <= m.start() < b for a, b in media):
            theme = "dark"
        elif any(LIGHT.match(s) for s in sels):
            theme = "light"
        else:
            continue
        for v in VAR.finditer(m.group(2)):
            at = m.start(2) + v.start(1)
            weight = max(len(re.findall(r"[.\[]|(?<!:):(?!:|not\()", s)) for s in sels)
            yield theme, v.group(1)[2:], v.group(2).strip(), text.count("\n", 0, at) + 1, weight


def resolve(name, theme, depth=0):
    """The color a variable ends in, following var() and bare `H S% L%` triplets; None when unreadable."""
    row = theme.get(name)
    if row is None or depth > 8:
        return None
    value = re.sub(r"\s*!important$", "", row[0])
    ref = re.fullmatch(r"(?:hsl\(\s*)?var\(\s*--([\w-]+)\s*\)\s*\)?", value)
    if ref:
        return resolve(ref.group(1), theme, depth + 1)
    return color("hsl(%s)" % value if BARE.match(value) else NAMED.get(value.lower(), value))


def pairs(theme):
    """(foreground, background, ratio needed) for the names a theme declares; --color-x counts as --x."""
    for name in theme:
        pre = "color-" if name.startswith("color-") else ""
        base = name[len(pre):]
        if base.endswith("-foreground"):
            yield name, name[: -len("-foreground")], 4.5
        if base in ("foreground", "muted-foreground"):
            yield name, pre + "background", 4.5
        elif base in ("ring", "input"):
            yield name, pre + "background", 3.0


def main(files):
    for f in files:
        themes = {}
        for theme, name, value, line, weight in blocks(read(f)):
            rows = themes.setdefault(theme, {})
            if name not in rows or rows[name][3] <= weight:     # the cascade: weight first, then order
                rows[name] = (value, line, theme, weight)
        light = themes.get("light", {})
        for which in sorted(themes, reverse=True):
            theme = dict(light, **themes[which])
            seen = set()
            for fg, bg, need in pairs(theme):
                # a pair the dark theme inherits whole is the light theme's finding
                if bg not in theme or (which != "light" and light and which not in (theme[fg][2], theme[bg][2])):
                    continue
                a, b = resolve(fg, theme), resolve(bg, theme)
                key = (fg.replace("color-", "", 1), bg.replace("color-", "", 1))
                if not a or not b or key in seen:
                    continue
                seen.add(key)
                got = ratio(a, b)
                if got < need:
                    print("%s\t%d\tUI-53\ttoken pair under WCAG contrast\t%s:%s/%s\t--%s on --%s is %.2f:1 in the %s theme, under %g:1"
                          % (f, theme[fg][1], which, fg, bg, fg, bg, got, which, need))


if __name__ == "__main__":
    main(sys.argv[1:])
