"""Where the screens are: file routers and absolute Route paths.

A folder becomes a router only when its files or its package say so. A path that
is not written down is not added here to make the map look finished.
"""
import os
import re

from fsutil import read, walk

PAGE_EXT = (".tsx", ".ts", ".jsx", ".js", ".mdx")
SKIP = {"node_modules", ".git", "dist", "build", "out", ".next", "coverage", ".turbo",
        "storybook-static", "docs", "public", "vendor", ".venv", "venv", "__pycache__"}


def _skip(name):
    return name in SKIP or name.startswith(".")


def _has(text, name):
    return bool(re.search(r'"%s"\s*:' % re.escape(name), text or ""))


def _rel(root, path):
    return os.path.relpath(path, root).replace(os.sep, "/")


def _files(base):
    if not os.path.isdir(base):
        return
    for d, fs in walk(base, _skip):
        for f in sorted(fs):
            yield os.path.join(d, f)


def _named(name, stem, exts):
    return any(name == stem + e for e in exts)


def _url(parts):
    segs = []
    for part in parts:
        if part.startswith("(") and part.endswith(")") and not part.startswith("(."):
            continue
        if part.startswith("@") or part.startswith("(."):
            return None
        segs.append(part)
    return "/" + "/".join(segs) if segs else "/"


def _item(root, file, path, kind, framework):
    return {"path": path or "/", "file": _rel(root, file), "kind": kind,
            "dynamic": "[" in (path or ""), "framework": framework}


def _parts(base, file):
    rel = os.path.relpath(os.path.dirname(file), base)
    return [] if rel == "." else rel.split(os.sep)


def _add(routes, seen, item):
    key = (item["path"], item["kind"], item["file"])
    if key not in seen:
        seen.add(key)
        routes.append(item)


def next_app(root):
    routes, layouts, error, seen = [], [], False, set()
    for rel_base in ("app", "src/app"):
        base = os.path.join(root, rel_base)
        for file in _files(base) or ():
            name = os.path.basename(file)
            parts = _parts(base, file)
            path = _url(parts)
            if _named(name, "page", PAGE_EXT) and path is not None:
                _add(routes, seen, _item(root, file, path, "screen", "next-app"))
            elif _named(name, "route", PAGE_EXT) and path is not None:
                _add(routes, seen, _item(root, file, path, "handler", "next-app"))
            elif _named(name, "layout", PAGE_EXT):
                layouts.append({"path": path or "/", "file": _rel(root, file),
                                "dir": os.path.dirname(file), "framework": "next-app"})
            elif name.split(".")[0] in ("not-found", "error", "global-error"):
                error = True
    return routes, layouts, error


def next_pages(root):
    routes, layouts, error, seen = [], [], False, set()
    for rel_base in ("pages", "src/pages"):
        base = os.path.join(root, rel_base)
        if not os.path.isdir(base) or any(n.endswith(".astro") for n in os.listdir(base)):
            continue
        for file in _files(base) or ():
            name = os.path.basename(file)
            if not any(name.endswith(e) for e in PAGE_EXT):
                continue
            parts = _parts(base, file)
            stem = name.rsplit(".", 1)[0]
            if stem in ("_app",):
                layouts.append({"path": "/", "file": _rel(root, file), "dir": base, "framework": "next-pages"})
                continue
            if stem in ("_document",):
                continue
            if stem in ("_error", "404", "500"):
                error = True
                if stem == "404":
                    _add(routes, seen, _item(root, file, "/404", "error", "next-pages"))
                continue
            kind = "handler" if parts and parts[0] == "api" else "screen"
            segs = parts if stem == "index" else parts + [stem]
            path = _url(segs)
            if path is None:
                continue
            norm = re.sub(r"\[\.\.\.([^\]]+)\]", r"[...\1]", path)
            _add(routes, seen, _item(root, file, norm, kind, "next-pages"))
    return routes, layouts, error


def astro_routes(root):
    routes, error, seen = [], False, set()
    base = os.path.join(root, "src", "pages")
    for file in _files(base) or ():
        name = os.path.basename(file)
        if not name.endswith((".astro", ".md", ".mdx", ".html")):
            continue
        parts = _parts(base, file)
        stem = name.rsplit(".", 1)[0]
        if stem == "404":
            error = True
            _add(routes, seen, _item(root, file, "/404", "error", "astro"))
            continue
        segs = parts if stem == "index" else parts + [stem]
        _add(routes, seen, _item(root, file, _url(segs), "screen", "astro"))
    return routes, error


def svelte_routes(root):
    routes, layouts, error, seen = [], [], False, set()
    base = os.path.join(root, "src", "routes")
    pages = {}
    for file in _files(base) or ():
        name = os.path.basename(file)
        parts = _parts(base, file)
        path = _url(parts)
        if name in ("+page.svelte", "+page.js", "+page.ts", "+page.server.js", "+page.server.ts") and path is not None:
            pages.setdefault(path, file)
        elif name in ("+server.js", "+server.ts") and path is not None:
            _add(routes, seen, _item(root, file, path, "handler", "sveltekit"))
        elif name in ("+layout.svelte", "+layout.js", "+layout.ts", "+layout.server.js", "+layout.server.ts"):
            layouts.append({"path": path or "/", "file": _rel(root, file), "dir": os.path.dirname(file),
                            "framework": "sveltekit"})
        elif name == "+error.svelte":
            error = True
    for path, file in sorted(pages.items()):
        _add(routes, seen, _item(root, file, path, "screen", "sveltekit"))
    return routes, layouts, error


def _remix_path(stem):
    segs, url = stem.split("."), False
    out = []
    for part in segs:
        if part in ("_index", "index"):
            url = True
            continue
        if part.startswith("_"):
            continue
        url = True
        if part.startswith("$"):
            out.append("[" + (part[1:] or "...slug") + "]")
        else:
            out.append(part)
    if not url:
        return None
    return "/" + "/".join(out) if out else "/"


def remix_routes(root):
    routes, layouts, seen = [], [], set()
    for rel_base in ("app/routes", "src/routes"):
        base = os.path.join(root, rel_base)
        if not os.path.isdir(base) or any(n.startswith("+page.") for n in os.listdir(base)):
            continue
        for file in _files(base) or ():
            name = os.path.basename(file)
            if not any(name.endswith(e) for e in PAGE_EXT) or os.path.dirname(file) != base:
                continue
            stem = name.rsplit(".", 1)[0]
            path = _remix_path(stem)
            if path is None:
                layouts.append({"path": "/", "file": _rel(root, file), "dir": base, "stem": stem,
                                "framework": "remix"})
            else:
                _add(routes, seen, _item(root, file, path, "screen", "remix"))
    return routes, layouts


def jsx_routes(root):
    """Absolute paths only. A nested path="settings" is counted, not joined."""
    routes, relative, seen = [], 0, set()
    pat = re.compile(r"""<(?:Route)\b[^>]*?\bpath\s*=\s*(?:\{\s*)?(['"`])(/[^'"`]*)\1""")
    obj = re.compile(r"""\bpath\s*:\s*(['"`])(/[^'"`]*)\1""")
    rel_pat = re.compile(r"""<(?:Route)\b[^>]*?\bpath\s*=\s*(?:\{\s*)?(['"`])([^/'"`][^'"`]*)\1""")
    for file in _files(root) or ():
        name = os.path.basename(file)
        if not name.endswith((".tsx", ".jsx", ".js", ".ts")) or name.endswith(".d.ts"):
            continue
        rel = _rel(root, file)
        if any(p in rel.split("/") for p in ("node_modules", "__tests__", "e2e")):
            continue
        text = read(file)
        if not text or not re.search(r"""from\s+['"](?:react-router(?:-dom)?|@remix-run/react)['"]""", text):
            continue
        for rx in (pat, obj):
            for m in rx.finditer(text):
                _add(routes, seen, _item(root, file, m.group(2).rstrip("/") or "/", "screen", "react-router"))
        relative += len(rel_pat.findall(text))
    return routes, relative


def public_paths(root):
    out = set()
    base = os.path.join(root, "public")
    for file in _files(base) or ():
        out.add("/" + os.path.relpath(file, base).replace(os.sep, "/"))
    return out


def discover(root):
    pkg = read(os.path.join(root, "package.json"))
    routes, layouts, names = [], [], []
    error = False
    nextish = _has(pkg, "next") or any(os.path.exists(os.path.join(root, n))
                                       for n in ("next.config.js", "next.config.mjs", "next.config.ts"))
    if nextish or any(os.path.isdir(os.path.join(root, b)) for b in ("app", "src/app")):
        r, lays, err = next_app(root)
        if r or lays:
            routes += r
            layouts += lays
            error = error or err
            if any(x["framework"] == "next-app" and x["kind"] == "screen" for x in r) or lays:
                names.append("next-app")
    if nextish:
        r, lays, err = next_pages(root)
        if r or lays:
            routes += r
            layouts += lays
            error = error or err
            names.append("next-pages")
    astroish = _has(pkg, "astro") or any(os.path.exists(os.path.join(root, n))
                                         for n in ("astro.config.mjs", "astro.config.js", "astro.config.ts"))
    if astroish:
        r, err = astro_routes(root)
        if r:
            routes += r
            error = error or err
            names.append("astro")
    svelteish = _has(pkg, "@sveltejs/kit") or os.path.exists(os.path.join(root, "svelte.config.js")) \
        or os.path.exists(os.path.join(root, "svelte.config.ts"))
    if svelteish:
        r, lays, err = svelte_routes(root)
        if r or lays:
            routes += r
            layouts += lays
            error = error or err
            names.append("sveltekit")
    remixish = _has(pkg, "@remix-run/react") or _has(pkg, "react-router") or _has(pkg, "react-router-dom")
    if remixish:
        r, lays = remix_routes(root)
        if r or lays:
            routes += r
            layouts += lays
            names.append("remix")
        r, relative = jsx_routes(root)
        if r:
            routes += r
            names.append("react-router")
        elif relative:
            names.append("react-router")
    else:
        relative = 0
    mw = any(os.path.exists(os.path.join(root, p)) for p in (
        "middleware.ts", "middleware.js", "src/middleware.ts", "src/middleware.js",
        "src/hooks.server.ts", "src/hooks.server.js"))
    return routes, layouts, names, {"error": error, "middleware": mw, "relative": relative if remixish else 0}
