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
# the 148 color names of CSS Color 4
NAMED = {n: "#" + h for n, h in (pair.split(":") for pair in """
aliceblue:f0f8ff antiquewhite:faebd7 aqua:00ffff aquamarine:7fffd4 azure:f0ffff beige:f5f5dc bisque:ffe4c4 black:000000
blanchedalmond:ffebcd blue:0000ff blueviolet:8a2be2 brown:a52a2a burlywood:deb887 cadetblue:5f9ea0 chartreuse:7fff00
chocolate:d2691e coral:ff7f50 cornflowerblue:6495ed cornsilk:fff8dc crimson:dc143c cyan:00ffff darkblue:00008b darkcyan:008b8b
darkgoldenrod:b8860b darkgray:a9a9a9 darkgreen:006400 darkgrey:a9a9a9 darkkhaki:bdb76b darkmagenta:8b008b darkolivegreen:556b2f
darkorange:ff8c00 darkorchid:9932cc darkred:8b0000 darksalmon:e9967a darkseagreen:8fbc8f darkslateblue:483d8b
darkslategray:2f4f4f darkslategrey:2f4f4f darkturquoise:00ced1 darkviolet:9400d3 deeppink:ff1493 deepskyblue:00bfff
dimgray:696969 dimgrey:696969 dodgerblue:1e90ff firebrick:b22222 floralwhite:fffaf0 forestgreen:228b22 fuchsia:ff00ff
gainsboro:dcdcdc ghostwhite:f8f8ff gold:ffd700 goldenrod:daa520 gray:808080 green:008000 greenyellow:adff2f grey:808080
honeydew:f0fff0 hotpink:ff69b4 indianred:cd5c5c indigo:4b0082 ivory:fffff0 khaki:f0e68c lavender:e6e6fa lavenderblush:fff0f5
lawngreen:7cfc00 lemonchiffon:fffacd lightblue:add8e6 lightcoral:f08080 lightcyan:e0ffff lightgoldenrodyellow:fafad2
lightgray:d3d3d3 lightgreen:90ee90 lightgrey:d3d3d3 lightpink:ffb6c1 lightsalmon:ffa07a lightseagreen:20b2aa lightskyblue:87cefa
lightslategray:778899 lightslategrey:778899 lightsteelblue:b0c4de lightyellow:ffffe0 lime:00ff00 limegreen:32cd32 linen:faf0e6
magenta:ff00ff maroon:800000 mediumaquamarine:66cdaa mediumblue:0000cd mediumorchid:ba55d3 mediumpurple:9370db
mediumseagreen:3cb371 mediumslateblue:7b68ee mediumspringgreen:00fa9a mediumturquoise:48d1cc mediumvioletred:c71585
midnightblue:191970 mintcream:f5fffa mistyrose:ffe4e1 moccasin:ffe4b5 navajowhite:ffdead navy:000080 oldlace:fdf5e6 olive:808000
olivedrab:6b8e23 orange:ffa500 orangered:ff4500 orchid:da70d6 palegoldenrod:eee8aa palegreen:98fb98 paleturquoise:afeeee
palevioletred:db7093 papayawhip:ffefd5 peachpuff:ffdab9 peru:cd853f pink:ffc0cb plum:dda0dd powderblue:b0e0e6 purple:800080
rebeccapurple:663399 red:ff0000 rosybrown:bc8f8f royalblue:4169e1 saddlebrown:8b4513 salmon:fa8072 sandybrown:f4a460
seagreen:2e8b57 seashell:fff5ee sienna:a0522d silver:c0c0c0 skyblue:87ceeb slateblue:6a5acd slategray:708090 slategrey:708090
snow:fffafa springgreen:00ff7f steelblue:4682b4 tan:d2b48c teal:008080 thistle:d8bfd8 tomato:ff6347 turquoise:40e0d0
violet:ee82ee wheat:f5deb3 white:ffffff whitesmoke:f5f5f5 yellow:ffff00 yellowgreen:9acd32
""".split())}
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
