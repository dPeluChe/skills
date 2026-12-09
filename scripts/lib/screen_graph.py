"""Graph checks over a map whose edges already say where they came from.

Orphans, dead ends and closed cycles are properties of that graph. A dynamic
edge is not an exit and not an incoming link: it was not resolved.
"""
import os
import re

ASSET = (".png", ".jpg", ".jpeg", ".gif", ".svg", ".webp", ".ico", ".css", ".js", ".mjs", ".map",
         ".pdf", ".txt", ".xml", ".json", ".woff", ".woff2", ".ttf", ".webmanifest", ".mp4", ".mp3", ".avif")
NOT_FOUND = re.compile(r"^(404|not found|page not found|no encontrado|pagina no encontrada|página no encontrada)$", re.I)
SEVERITY = {"SM-BROKEN": "broken", "SM-404": "broken", "SM-ERROR": "broken", "SM-DESTRUCTIVE": "broken",
            "SM-COLLISION": "broken", "SM-FLOW": "broken", "SM-ORPHAN": "friction", "SM-DEADEND": "friction",
            "SM-CYCLE": "friction", "SM-DUP": "friction", "SM-BUTTON": "friction"}
RANK = {"broken": 0, "friction": 1, "polish": 2}


def _segs(path):
    return [] if path == "/" else [p for p in path.split("/") if p]


def route_match(pattern, target):
    ps, ts = _segs(pattern), _segs(target)
    i = j = 0
    while i < len(ps) and j < len(ts):
        p = ps[i]
        if p.startswith("[[...") and p.endswith("]]"):
            return True
        if p.startswith("[...") and p.endswith("]"):
            return True
        if (p.startswith("[") and p.endswith("]")) or p == ts[j]:
            i += 1
            j += 1
            continue
        return False
    if i < len(ps) and all(p.startswith("[[...") and p.endswith("]]") for p in ps[i:]):
        return True
    return i == len(ps) and j == len(ts)


def _best(routes, target):
    hits = [r for r in routes if route_match(r["path"], target)]
    if not hits:
        return None

    def score(r):
        segs = _segs(r["path"])
        return (sum(1 for s in segs if not s.startswith("[")), -sum(1 for s in segs if s.startswith("[")))

    return max(hits, key=score)


def _join(base, href):
    if href.startswith("/"):
        parts = [p for p in href.split("/") if p and p != "."]
        # absolute: ".." still applies, rarely
        out = []
        for seg in parts:
            if seg == "..":
                if out:
                    out.pop()
            else:
                out.append(seg)
        path = "/" + "/".join(out) if out else "/"
    else:
        out = [p for p in base.rstrip("/").split("/") if p]
        for seg in href.split("/"):
            if seg in ("", "."):
                continue
            if seg == "..":
                if out:
                    out.pop()
            else:
                out.append(seg)
        path = "/" + "/".join(out) if out else "/"
    path = path.split("#", 1)[0].split("?", 1)[0]
    if len(path) > 1 and path.endswith("/"):
        path = path[:-1]
    return path or "/"


def _kind_of(raw, dynamic):
    if dynamic:
        return "dynamic"
    s = (raw or "").strip()
    if not s or s.startswith("#") or s.startswith("javascript:"):
        return "hash" if s.startswith("#") else "noop"
    if s.startswith(("mailto:", "tel:", "sms:", "//", "http://", "https://")):
        return "external"
    return "path"


def _asset(path, public):
    return path in public or path.lower().endswith(ASSET)


def classify(edge, routes, public, base):
    if edge.get("button_only"):
        edge["target_kind"] = "noop"
        edge["target"] = ""
        edge["target_expr"] = None
        edge["hit"] = None
        return
    kind = _kind_of(edge.get("raw"), edge.get("dynamic"))
    if kind != "path":
        edge["target_kind"] = kind
        edge["target"] = "dynamic" if kind == "dynamic" else (edge.get("raw") or "")
        edge["target_expr"] = edge.get("raw") if kind == "dynamic" else None
        edge["hit"] = None
        return
    path = _join(base or "/", edge["raw"].strip())
    if _asset(path, public):
        edge.update(target_kind="asset", target=path, target_expr=None, hit=None)
        return
    hit = _best(routes, path)
    if hit:
        edge.update(target_kind=hit["kind"], target=path, target_expr=None, hit=hit["path"])
    else:
        edge.update(target_kind="broken", target=path, target_expr=None, hit=None)


def _covers(layout, screen_abs):
    rel = os.path.relpath(os.path.dirname(screen_abs), layout["dir"])
    if layout.get("stem") and layout.get("framework") == "remix":
        return os.path.basename(screen_abs).startswith(layout["stem"] + ".")
    return rel == "." or not rel.startswith("..")


def _closure(start, imports):
    seen, stack = set(), list(start)
    while stack:
        cur = stack.pop()
        if cur in seen:
            continue
        seen.add(cur)
        stack.extend(imports.get(cur, ()))
    return seen


def bind(edges, routes, layouts):
    screens = [r for r in routes if r["kind"] == "screen"]
    counts, by_file = {}, {}
    for r in screens:
        counts[r["file"]] = counts.get(r["file"], 0) + 1
        by_file.setdefault(r["file"], r["path"])
    lay = {l["file"] for l in layouts}
    for e in edges:
        if e.get("config"):
            continue
        # one file that declares several routes has no single source screen
        if counts.get(e["file"], 0) > 1:
            e["source"] = "routes:" + e["file"]
        elif e["file"] in by_file:
            e["source"] = by_file[e["file"]]
        elif e["file"] in lay:
            e["source"] = "layout:" + e["file"]
        else:
            e["source"] = "component:" + e["file"]
    return screens


def applies(edges, screens, layouts, imports, root):
    file_screens = {}
    for s in screens:
        abs_file = os.path.join(root, s["file"])
        start = [s["file"]] + [l["file"] for l in layouts if _covers(l, abs_file)]
        for f in _closure(start, imports):
            file_screens.setdefault(f, set()).add(s["path"])
    for e in edges:
        if e.get("config"):
            e["applies_to"] = []
        else:
            e["applies_to"] = sorted(file_screens.get(e["file"], ()))


def classify_all(edges, routes, public):
    for e in edges:
        base = "/"
        if e.get("applies_to"):
            base = e["applies_to"][0]
        elif str(e.get("source", "")).startswith("/"):
            base = e["source"]
        classify(e, routes, public, base)


def _incoming(path, edges):
    if path == "/":
        return True
    for e in edges:
        if e.get("hit") != path:
            continue
        if e.get("config"):
            return True
        if any(src != path for src in e.get("applies_to") or ()):
            return True
    return False


def _exit(path, edges):
    """'out', 'dynamic' or '' ."""
    dynamic = False
    for e in edges:
        if path not in (e.get("applies_to") or ()):
            continue
        kind = e.get("target_kind")
        if kind == "dynamic":
            dynamic = True
            continue
        if kind in ("external", "handler"):
            return "out"
        if kind == "screen" and e.get("hit") and e["hit"] != path:
            return "out"
    return "dynamic" if dynamic else ""


def _sccs(graph):
    nodes = list(graph)
    seen, order = set(), []

    def walk(n):
        seen.add(n)
        for m in graph.get(n, ()):
            if m in graph and m not in seen:
                walk(m)
        order.append(n)

    for n in nodes:
        if n not in seen:
            walk(n)
    rev = {n: set() for n in nodes}
    for n, ms in graph.items():
        for m in ms:
            if m in rev:
                rev[m].add(n)
    seen, comps = set(), []

    def walk2(n, acc):
        seen.add(n)
        acc.append(n)
        for m in rev.get(n, ()):
            if m not in seen:
                walk2(m, acc)

    for n in reversed(order):
        if n not in seen:
            acc = []
            walk2(n, acc)
            comps.append(acc)
    return comps


def _flows(root, routes):
    out = []
    base = os.path.join(root, "docs", "ux", "screen-map", "flows")
    if not os.path.isdir(base):
        return out
    for name in sorted(os.listdir(base)):
        if not name.endswith((".yaml", ".yml")):
            continue
        text = open(os.path.join(base, name), encoding="utf-8", errors="replace").read()
        title, cur, steps = name, None, []
        for line in text.splitlines():
            if re.match(r"^name:\s*\S", line):
                title = line.split(":", 1)[1].strip().strip("'\"")
            elif re.match(r"^\s*-\s+at:\s*", line) or re.match(r"^\s+at:\s*", line):
                if cur:
                    steps.append(cur)
                cur = {"at": line.split(":", 1)[1].strip().strip("'\"")}
            elif cur is not None and re.match(r"^\s+(label|to|do):\s*", line):
                k, v = line.strip().split(":", 1)
                cur[k] = v.strip().strip("'\"")
        if cur:
            steps.append(cur)
        for step in steps:
            for key in ("at", "to"):
                val = step.get(key) or ""
                if val.startswith("/") and "[" not in val and not _best(routes, val.split("?")[0]):
                    out.append((title, key, val.split("?")[0], name))
    return out


def analyze(routes, edges, observed, flags, root):
    findings, notes = [], []
    by = {}
    for s in [r for r in routes if r["kind"] == "screen"]:
        by.setdefault(s["path"], []).append(s["file"])
    for path, files in sorted(by.items()):
        if len(set(files)) > 1:
            findings.append(("SM-COLLISION", path, "two files own this route: %s" % ", ".join(sorted(set(files)))))
    # one path, one node: a pages+app collision is a finding, not two dead ends
    screens, seen = [], set()
    for s in [r for r in routes if r["kind"] == "screen"]:
        if s["path"] in seen:
            continue
        seen.add(s["path"])
        screens.append(s)
    paths = [s["path"] for s in screens]
    for path in paths:
        if _incoming(path, edges):
            continue
        if "[" in path:
            notes.append("dynamic route %s has no static incoming link" % path)
        else:
            findings.append(("SM-ORPHAN", path, "no incoming link"))
    dyn_exit = set()
    for s in screens:
        state = _exit(s["path"], edges)
        if state == "dynamic":
            dyn_exit.add(s["path"])
            notes.append("%s may be a dead end: its only way out is dynamic" % s["path"])
        elif state == "":
            findings.append(("SM-DEADEND", s["path"], "no outgoing link"))
    graph = {p: set() for p in paths}
    for e in edges:
        if e.get("target_kind") != "screen" or not e.get("hit"):
            continue
        for src in e.get("applies_to") or ():
            if src in graph and e["hit"] in graph and e["hit"] != src:
                graph[src].add(e["hit"])
    def leaves_app(path):
        for e in edges:
            if path not in (e.get("applies_to") or ()):
                continue
            if e.get("target_kind") in ("external", "handler"):
                return True
        return False

    for comp in _sccs(graph):
        if len(comp) < 2 or len(comp) == len(graph):
            continue
        inside = set(comp)
        if any(m not in inside for n in comp for m in graph[n]) or any(leaves_app(n) for n in comp):
            continue
        members = ", ".join(sorted(comp))
        if any(n in dyn_exit for n in comp):
            notes.append("cycle %s may have a dynamic exit" % members)
        else:
            findings.append(("SM-CYCLE", members, "cycle with no exit: %s" % members))
    for e in edges:
        if e.get("target_kind") != "broken":
            continue
        where = "%s -> %s" % (e.get("source") or e["file"], e["target"])
        label = e.get("label") or e["type"]
        findings.append(("SM-BROKEN", where + "|" + label, "link \"%s\" has no route" % label, where))
    for s in screens:
        groups = {}
        for e in edges:
            if s["path"] not in (e.get("applies_to") or ()):
                continue
            if not e.get("label") or e.get("target_kind") not in ("screen", "broken", "handler", "external"):
                continue
            slot = groups.setdefault(e["label"].strip().casefold(), {"label": e["label"].strip(), "targets": set()})
            slot["targets"].add(e["target"])
        for slot in groups.values():
            if len(slot["targets"]) > 1:
                shown = " and ".join(sorted(slot["targets"]))
                findings.append(("SM-DUP", s["path"] + "|" + slot["label"].casefold(),
                                 "label \"%s\" opens %s" % (slot["label"], shown), s["path"]))
        here = [e for e in edges if s["path"] in (e.get("applies_to") or ())]
        bad = [e for e in here if re.search(r"\b(delete|remove|destroy|eliminar|borrar)\b", e.get("label") or "", re.I)]
        if bad and not any(e.get("type") == "cancel" for e in here):
            for e in bad:
                findings.append(("SM-DESTRUCTIVE", s["path"] + "|" + e["label"],
                                 "destructive \"%s\" with no cancel on this screen" % e["label"], s["path"]))
    if not flags.get("error"):
        notes.append("no error or not-found view in the router")
    if flags.get("middleware"):
        notes.append("middleware was not read; redirects there are missing from the map")
    n_dyn = sum(1 for e in edges if e.get("target_kind") == "dynamic")
    if n_dyn:
        notes.append("%d dynamic edge(s) left unresolved" % n_dyn)
    n_hash = sum(1 for e in edges if e.get("target_kind") == "hash")
    if n_hash:
        notes.append("%d hash-only href(s), not edges between screens" % n_hash)
    if flags.get("relative"):
        notes.append("%d relative Route path(s) not joined" % flags["relative"])
    for title, key, val, name in _flows(root, routes):
        findings.append(("SM-FLOW", name + "|" + key + "|" + val,
                         "flow \"%s\" %s %s has no route" % (title, key, val), name))
    if observed and observed.get("ran"):
        _merge(edges, observed, routes, findings, notes)
    return findings, notes


def _merge(edges, observed, routes, findings, notes):
    index = {}
    for e in edges:
        if e.get("target_kind") in ("hash", "noop", "dynamic"):
            continue
        label = (e.get("label") or "").strip().casefold()
        for src in e.get("applies_to") or ():
            index.setdefault((src, e.get("target"), label), e)
    seen_keys = set()
    for route in observed.get("routes") or []:
        src = route.get("path") or ""
        status = route.get("status") or 0
        h1 = (route.get("h1") or "").strip()
        if status >= 500:
            findings.append(("SM-ERROR", src, "HTTP %s" % status, src))
        elif status >= 400 or NOT_FOUND.match(h1):
            findings.append(("SM-404", src, "HTTP %s" % status if status >= 400 else "renders a not-found page", src))
        elif status == 0 and route.get("error"):
            notes.append("%s was not observed: %s" % (src, route["error"][:120]))
        for link in route.get("links") or []:
            href = (link.get("href") or "").strip()
            if not href or href.startswith("#"):
                continue
            kind = _kind_of(href, "${" in href)
            target = href
            if kind == "path":
                target = _join(src or "/", href)
            label = (link.get("label") or "").strip().casefold()
            key = (src, target, label)
            seen_keys.add((src, target, label))
            hit = index.get(key)
            if hit:
                hit["provenance"] = "both"
            else:
                edges.append({"file": "", "line": 0, "raw": href, "dynamic": kind == "dynamic",
                              "label": link.get("label") or "", "type": "link", "condition": None,
                              "config": False, "button_only": False, "source": src, "applies_to": [src],
                              "target_kind": "observed", "target": target, "target_expr": href if kind == "dynamic" else None,
                              "hit": None, "provenance": "observed"})
        for e in list(edges):
            if e.get("provenance") != "extracted" or src not in (e.get("applies_to") or ()):
                continue
            if e.get("target_kind") in ("hash", "noop", "dynamic", "asset"):
                continue
            key = (src, e.get("target"), (e.get("label") or "").strip().casefold())
            if key not in seen_keys:
                notes.append("extracted but not seen: %s -> %s \"%s\"" % (src, e.get("target"), e.get("label") or ""))
        for btn in route.get("buttons") or []:
            label = (btn.get("label") or "").strip()
            if btn.get("type") == "submit" or not label:
                continue
            if not re.match(r"^(open|view|go|see|ver|abrir|continue|continuar)$", label, re.I):
                continue
            if any((l.get("label") or "").strip().casefold() == label.casefold() for l in route.get("links") or []):
                continue
            findings.append(("SM-BUTTON", src + "|" + label, "button \"%s\" has no destination" % label, src))
    # an observed link to a path no route owns is still a broken route
    for e in edges:
        if e.get("provenance") == "observed" and e.get("target_kind") == "observed":
            target = e.get("target") or ""
            if target.startswith("/") and not _asset(target, set()) and not _best(routes, target):
                e["target_kind"] = "broken"
                where = "%s -> %s" % (e.get("source"), target)
                findings.append(("SM-BROKEN", where + "|" + (e.get("label") or ""),
                                 "seen link \"%s\" has no route" % (e.get("label") or target), where))
