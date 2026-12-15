"""Controls that leave a screen: links, buttons, forms, redirects.

A value that is not a literal string stays dynamic, expression and all. Filling
in an id to make it match a route would be a guess, and a guess reads as a fact.
"""
import os
from collections import namedtuple
import re

from fsutil import read, walk
from screen_common import DESTR, NAV, rel as _rel, skip_dir as _skip

SRC = (".tsx", ".ts", ".jsx", ".js", ".mjs", ".cjs", ".astro", ".svelte", ".vue", ".mdx")
SKIP_PARTS = {"__tests__", "e2e", "cypress", "__mocks__"}
BACK = {"back", "atras", "atrás", "volver", "regresar"}
CANCEL = {"cancel", "cancelar"}
RETRY = {"retry", "reintentar"}
CALL = re.compile(r"\b(router\s*\.\s*(?:push|replace)|permanentRedirect|navigate|redirect)\s*\(")
ATTR = re.compile(r"\b(href|to|action)\s*=\s*")
BUTTON = re.compile(r"<button\b", re.I)
BUTTON_END = re.compile(r"</button\s*>", re.I)
HANDLER = re.compile(r"""\bon[A-Z]\w*\s*=|\btype\s*=\s*['"{]*submit""")
TAGNAME = re.compile(r"<([A-Za-z][\w.]*)")
TAG = re.compile(r"</?(?:([A-Za-z][\w.]*)|(?=>))")
LOCATION = re.compile(r"\blocation\s*\.\s*$")
# an open tag can run long (Tailwind classes, many props) before its href=
TAG_REACH = 2000
Button = namedtuple("Button", "start open_tag body end")
FROM = re.compile(r"""(?:import|export)\s+(?:type\s+)?(?:[^'"\n;]*?\sfrom\s+)?['"]([^'"]+)['"]""")


def _source(text, i):
    if text[i] in "'\"":
        q, j = text[i], i + 1
        while j < len(text):
            if text[j] == "\\":
                j += 2
                continue
            if text[j] == q:
                return text[i + 1:j], j + 1, False
            j += 1
        return text[i + 1:], len(text), False
    if text[i] == "`":
        j = i + 1
        while j < len(text):
            if text[j] == "\\":
                j += 2
                continue
            if text[j] == "`":
                body = text[i + 1:j]
                return body, j + 1, "${" in body
            j += 1
        body = text[i + 1:]
        return body, len(text), "${" in body
    return None, i, False


def _comment_end(text, j):
    if text.startswith("/*", j):
        end = text.find("*/", j + 2)
        return len(text) if end < 0 else end + 2
    if text.startswith("//", j):
        end = text.find("\n", j)
        return len(text) if end < 0 else end + 1
    return None


def _brace(text, i):
    if i >= len(text) or text[i] != "{":
        return "", i
    depth, j = 0, i
    while j < len(text):
        if text[j] in "'\"`":
            _, j, _ = _source(text, j)
            continue
        end = _comment_end(text, j) if text[j] == "/" else None
        if end is not None:
            j = end
            continue
        if text[j] == "{":
            depth += 1
        elif text[j] == "}":
            depth -= 1
            if depth == 0:
                return text[i:j + 1], j + 1
        j += 1
    return text[i:], len(text)


def _values(text, i):
    while i < len(text) and text[i] in " \t\n":
        i += 1
    if i >= len(text):
        return [], i
    if text[i] in "'\"`":
        val, j, dyn = _source(text, i)
        return [(val, dyn)], j
    if text[i] == "{":
        expr, j = _brace(text, i)
        found, k = [], 0
        while k < len(expr):
            if expr[k] in "'\"`":
                val, k, dyn = _source(expr, k)
                if val is not None:
                    found.append((val, dyn))
                continue
            end = _comment_end(expr, k) if expr[k] == "/" else None
            if end is not None:
                k = end
                continue
            k += 1
        if found:
            return found, j
        ident = expr.strip()
        if ident.startswith("{") and ident.endswith("}"):
            ident = ident[1:-1].strip()
        return [(ident, True)], j
    m = re.match(r"[A-Za-z_][\w.]*", text[i:])
    if m:
        return [(m.group(0), True)], i + len(m.group(0))
    return [], i + 1


def _tag_end(text, lt):
    # skip {...}, quotes and comments; count <...> of generic type args, where a bare => can sit
    name = TAGNAME.match(text, lt)
    j, depth = (name.end() if name else lt + 1), 0
    while j < len(text):
        end = _comment_end(text, j) if text[j] == "/" else None
        if end is not None:
            j = end
        elif text[j] == "{":
            j = _brace(text, j)[1]
        elif text[j] in "'\"`":
            j = _source(text, j)[1]
        elif text[j] == "<":
            depth, j = depth + 1, j + 1
        elif text[j] == ">" and not (depth and text[j - 1] == "="):
            if not depth:
                return j
            depth, j = depth - 1, j + 1
        else:
            j += 1
    return -1


def _buttons(text, start=0, end=None):
    for m in BUTTON.finditer(text, start, len(text) if end is None else end):
        gt = _tag_end(text, m.start())
        # a self-closing <button /> must not pair with a later button's </button>
        close = BUTTON_END.search(text, gt + 1) if gt >= 0 and text[gt - 1] != "/" else None
        if close:
            yield Button(m.start(), text[m.start():gt + 1], text[gt + 1:close.start()], close.end())


def _strip_tags(body):
    out, i = [], 0
    for lt in (m.start() for m in re.finditer("<", body)):
        gt = _tag_end(body, lt) if lt >= i and _tag_at(body, lt, in_text=True) else -1
        if gt >= 0:
            out.append(body[i:lt])
            i = gt + 1
    out.append(body[i:])
    return " ".join(out)


def _label(open_tag, body):
    aria = re.search(r"""aria-label\s*=\s*(?:"([^"]*)"|'([^']*)')""", open_tag or "")
    text = _strip_tags(body or "")
    text = re.sub(r"\{[^}]*\}", " ", text)
    text = re.sub(r"\s+", " ", text).strip()
    if text:
        return text[:80]
    if aria:
        return (aria.group(1) or aria.group(2) or "")[:80]
    return ""


def _tag_at(text, lt, in_text=False):
    # `x < 3`, `x <y;` and, in code, `a<b` are comparisons; text has `Hola<br/>`, `Ver</b>`
    m = TAG.match(text, lt)
    if not m or not m.group(1):
        return m
    prev = text[lt - 1] if lt else " "
    if not in_text and text[lt + 1] != "/" and (prev.isalnum() or prev in "_)]"):
        return None
    nxt = text[m.end():m.end() + 1]
    return None if nxt and nxt not in " \t\r\n/<>" else m


def _around(text, pos):
    """(name, open tag, body, (tag start, closing tag start) or None) of the element around pos."""
    # walk back past tags that closed before pos: `<Icon />; const to = ...`, or
    # `<Link icon={<Icon />} href=...>` where the nearest `<` is a nested tag
    floor, lt = max(0, pos - TAG_REACH), pos
    while (lt := text.rfind("<", floor, lt)) >= 0:
        m = _tag_at(text, lt)
        if not m or not m.group(1) or text[lt + 1] == "/":
            continue
        gt = _tag_end(text, lt)
        if gt < 0:
            return m.group(1), text[lt:pos], "", None
        if gt >= pos:
            break
    if lt < 0:
        return "", "", "", None
    name = m.group(1)
    close = re.compile(r"</%s\s*>" % re.escape(name)).search(text, gt + 1, gt + 500)
    if not close:
        return name, text[lt:gt + 1], "", None
    return name, text[lt:gt + 1], text[gt + 1:close.start()], (lt, close.start())


def _button_label(text, pos):
    hit = None
    for b in _buttons(text, max(0, pos - 500), pos):
        hit = b
    if not hit or hit.end <= pos or hit.end > pos + 400 + len("</button>"):
        return ""
    return _label(hit.open_tag, hit.body)


def _condition(text, pos):
    window = text[max(0, pos - 220):pos]
    m = None
    for m in re.finditer(r"(?:\{|\bif\s*\()\s*([A-Za-z_][\w.]*)\s*(?:&&|\?)", window):
        pass
    if not m:
        return None
    name = m.group(1)
    if name in ("true", "false", "null", "undefined", "this"):
        return None
    return name


def _typed(kind, label):
    if kind in ("form", "redirect"):
        return kind
    words = re.findall(r"[A-Za-zÀ-ÿ]+", (label or "").lower())
    if not words or len(words) > 4:
        return kind
    phrase = " ".join(words)
    if phrase == "go back" or words[0] in BACK:
        return "back"
    if words[0] in CANCEL:
        return "cancel"
    if words[0] in RETRY or phrase == "try again":
        return "retry"
    return kind


def _line(text, pos):
    return text.count("\n", 0, pos) + 1


def _commented(text, pos):
    start = text.rfind("\n", 0, pos) + 1
    return "//" in text[start:pos]


def _edge(rel, line, raw, dynamic, label, kind, condition):
    return {"file": rel, "line": line, "raw": raw if raw is not None else "", "dynamic": dynamic,
            "label": label or "", "type": _typed(kind, label), "condition": condition,
            "config": False, "button_only": False}


def extract(text, rel):
    edges, seen, link_spans = [], set(), []

    def push(pos, raw, dynamic, label, kind, condition):
        if not raw:
            return
        item = _edge(rel, _line(text, pos), raw, dynamic, label, kind, condition)
        key = (item["line"], item["raw"], item["dynamic"], item["label"], item["type"])
        if key not in seen:
            seen.add(key)
            edges.append(item)

    for m in ATTR.finditer(text):
        if _commented(text, m.start()):
            continue
        name, open_tag, body, span = _around(text, m.start())
        # outside a tag only `location.href = ...` navigates; `const to`, `cfg.href` do not
        if not name and not (m.group(1) == "href"
                             and LOCATION.search(text, max(0, m.start() - 40), m.start())):
            continue
        values, _end = _values(text, m.end())
        attr = m.group(1)
        if attr == "action" or name.lower() == "form":
            kind = "form"
            sm = next(_buttons(body), None)
            label = _label("", sm.body if sm else "") or _label(open_tag, "")
        else:
            kind = "button" if name.lower() == "button" else "link"
            label = _label(open_tag, body)
            if kind == "link" and span:
                link_spans.append(span)
        cond = _condition(text, m.start())
        for raw, dynamic in values:
            push(m.start(), raw, dynamic, label, kind, cond)
    for m in CALL.finditer(text):
        if _commented(text, m.start()):
            continue
        values, _end = _values(text, m.end())
        verb = re.sub(r"\s+", "", m.group(1))
        kind = "redirect" if "edirect" in verb else "button"
        label = _button_label(text, m.start()) or _label(*_around(text, m.start())[1:3])
        cond = _condition(text, m.start())
        for raw, dynamic in values:
            push(m.start(), raw, dynamic, label, kind, cond)
    for b in _buttons(text):
        if ATTR.search(text, b.start, b.end) or CALL.search(text, b.start, b.end):
            continue
        # a bare button inside a link only navigates; the link edge already covers it
        if not HANDLER.search(b.open_tag) and any(s < b.start and b.end <= e for s, e in link_spans):
            continue
        label = _label(b.open_tag, b.body)
        if not label or not (DESTR.search(label) or NAV.match(label.strip())
                             or _typed("button", label) == "cancel"):
            continue
        item = _edge(rel, _line(text, b.start), "", False, label, "button", _condition(text, b.start))
        item["button_only"] = True
        key = (item["line"], "", False, item["label"], item["type"])
        if key not in seen:
            seen.add(key)
            edges.append(item)
    return edges


def _aliases(root):
    out = []
    for name in ("tsconfig.json", "jsconfig.json"):
        text = read(os.path.join(root, name))
        for m in re.finditer(r'"([^"]*/\*)"\s*:\s*\[\s*"([^"]+)"', text or ""):
            dest = m.group(2).replace("*", "").strip("./")
            out.append((m.group(1).replace("*", ""), dest))
    if not any(p == "@/" for p, _ in out) and os.path.isdir(os.path.join(root, "src")):
        out.append(("@/", "src"))
    return out


def _resolve(root, src_rel, spec, aliases):
    if spec.startswith("."):
        base = os.path.normpath(os.path.join(root, os.path.dirname(src_rel), spec))
    else:
        base = None
        for pref, dest in aliases:
            if spec.startswith(pref):
                base = os.path.normpath(os.path.join(root, dest, spec[len(pref):]))
                break
        if base is None:
            return None
    cands = [base]
    for ext in SRC:
        cands.append(base + ext)
        cands.append(os.path.join(base, "index" + ext))
    for c in cands:
        if os.path.isfile(c):
            return _rel(root, c)
    return None


def _wanted(rel):
    name = os.path.basename(rel)
    if name.endswith(".d.ts") or not name.endswith(SRC):
        return False
    if re.search(r"\.(test|spec|stories)\.", name):
        return False
    return not (set(rel.split("/")) & SKIP_PARTS)


def scan_edges(root):
    aliases = _aliases(root)
    edges, imports = [], {}
    for d, fs in walk(root, _skip):
        for name in sorted(fs):
            rel = _rel(root, os.path.join(d, name))
            if not _wanted(rel):
                continue
            text = read(os.path.join(root, rel))
            if not text:
                continue
            edges.extend(extract(text, rel))
            specs = []
            for spec in FROM.findall(text):
                got = _resolve(root, rel, spec, aliases)
                if got:
                    specs.append(got)
            if specs:
                imports[rel] = specs
    return edges, imports


def config_redirects(root):
    edges = []
    for name in ("next.config.js", "next.config.mjs", "next.config.ts",
                 "astro.config.mjs", "astro.config.js", "astro.config.ts"):
        file = os.path.join(root, name)
        text = read(file)
        if not text:
            continue
        pairs = []
        if name.startswith("next."):
            pairs = re.findall(
                r"""source\s*:\s*['"]([^'"]+)['"][\s\S]{0,240}?destination\s*:\s*['"]([^'"]+)['"]""", text)
        else:
            block = re.search(r"redirects\s*:\s*\{([\s\S]*?)\n\}", text)
            if block:
                pairs = re.findall(r"""['"](/[^'"]+)['"]\s*:\s*['"](/[^'"]+)['"]""", block.group(1))
        for src, dest in pairs:
            dyn = "${" in dest or (":" in dest and not dest.startswith("http"))
            edges.append({"file": name, "line": 1, "raw": dest, "dynamic": dyn, "label": "",
                          "type": "redirect", "condition": None, "config": True, "button_only": False,
                          "source": "config:" + name, "redirect_from": src})
    return edges
