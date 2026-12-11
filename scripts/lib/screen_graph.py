"""Graph checks over a map whose edges already say where they came from.

Orphans, dead ends and closed cycles are properties of that graph. A dynamic
edge is not an exit and not an incoming link: it was not resolved.
"""
import os

from screen_common import DESTR

ASSET = (".png", ".jpg", ".jpeg", ".gif", ".svg", ".webp", ".ico", ".css", ".js", ".mjs", ".map",
         ".pdf", ".txt", ".xml", ".json", ".woff", ".woff2", ".ttf", ".webmanifest", ".mp4", ".mp3", ".avif")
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
    out = [] if href.startswith("/") else [p for p in base.rstrip("/").split("/") if p]
    for seg in href.split("/"):
        if seg in ("", "."):
            continue
        if seg == "..":
            if out:
                out.pop()
        else:
            out.append(seg)
    path = ("/" + "/".join(out) if out else "/").split("#", 1)[0].split("?", 1)[0]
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
    memo, file_screens = {}, {}

    def reach(f):
        if f not in memo:
            memo[f] = _closure([f], imports)
        return memo[f]

    for s in screens:
        abs_file = os.path.join(root, s["file"])
        for start in [s["file"]] + [l["file"] for l in layouts if _covers(l, abs_file)]:
            for f in reach(start):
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


def _by_screen(edges):
    out = {}
    for e in edges:
        for src in e.get("applies_to") or ():
            out.setdefault(src, []).append(e)
    return out


def _incoming(edges):
    hits = {"/"}
    for e in edges:
        hit = e.get("hit")
        if hit and (e.get("config") or any(src != hit for src in e.get("applies_to") or ())):
            hits.add(hit)
    return hits


def _exit(path, here):
    """'out', 'dynamic' or '', plus whether the screen leaves the app (external or handler)."""
    state, leaves = "", False
    for e in here:
        kind = e.get("target_kind")
        if kind == "dynamic":
            state = state or "dynamic"
        elif kind in ("external", "handler"):
            state, leaves = "out", True
        elif kind == "screen" and e.get("hit") and e["hit"] != path:
            state = "out"
    return state, leaves


def _sccs(graph):
    """Kosaraju, iterative: a long chain of screens must not hit the recursion limit."""
    seen, order = set(), []
    for root in graph:
        if root in seen:
            continue
        seen.add(root)
        stack = [(root, iter(graph[root]))]
        while stack:
            node, it = stack[-1]
            nxt = next((m for m in it if m in graph and m not in seen), None)
            if nxt is None:
                order.append(node)
                stack.pop()
            else:
                seen.add(nxt)
                stack.append((nxt, iter(graph[nxt])))
    rev = {n: set() for n in graph}
    for n, ms in graph.items():
        for m in ms:
            if m in rev:
                rev[m].add(n)
    seen, comps = set(), []
    for n in reversed(order):
        if n in seen:
            continue
        seen.add(n)
        acc, stack = [], [n]
        while stack:
            cur = stack.pop()
            acc.append(cur)
            for m in rev[cur]:
                if m not in seen:
                    seen.add(m)
                    stack.append(m)
        comps.append(acc)
    return comps


def _unique_screens(routes, findings):
    by = {}
    for s in routes:
        if s["kind"] == "screen":
            by.setdefault(s["path"], []).append(s)
    for path, rows in sorted(by.items()):
        files = sorted({r["file"] for r in rows})
        if len(files) > 1:
            findings.append(("SM-COLLISION", path, "two files own this route: %s" % ", ".join(files)))
    # one path, one node: a pages+app collision is a finding, not two dead ends
    return [rows[0] for rows in by.values()]


def _check_reach(paths, edges, by_screen, findings, notes):
    incoming = _incoming(edges)
    for path in paths:
        if path in incoming:
            continue
        if "[" in path:
            notes.append("dynamic route %s has no static incoming link" % path)
        else:
            findings.append(("SM-ORPHAN", path, "no incoming link"))
    dyn_exit, leaves = set(), set()
    for path in paths:
        state, out = _exit(path, by_screen.get(path, ()))
        if out:
            leaves.add(path)
        if state == "dynamic":
            dyn_exit.add(path)
            notes.append("%s may be a dead end: its only way out is dynamic" % path)
        elif state == "":
            findings.append(("SM-DEADEND", path, "no outgoing link"))
    graph = {p: set() for p in paths}
    for e in edges:
        hit = e.get("hit")
        if e.get("target_kind") != "screen" or hit not in graph:
            continue
        for src in e.get("applies_to") or ():
            if src in graph and hit != src:
                graph[src].add(hit)
    for comp in _sccs(graph):
        if len(comp) < 2 or len(comp) == len(graph):
            continue
        inside = set(comp)
        if any(m not in inside for n in comp for m in graph[n]) or inside & leaves:
            continue
        members = ", ".join(sorted(comp))
        if inside & dyn_exit:
            notes.append("cycle %s may have a dynamic exit" % members)
        else:
            findings.append(("SM-CYCLE", members, "cycle with no exit: %s" % members))


def _check_controls(paths, edges, by_screen, findings):
    for e in edges:
        if e.get("target_kind") != "broken":
            continue
        where = "%s -> %s" % (e.get("source") or e["file"], e["target"])
        label = e.get("label") or e["type"]
        findings.append(("SM-BROKEN", where + "|" + label, "link \"%s\" has no route" % label, where))
    for path in paths:
        here, groups = by_screen.get(path, ()), {}
        for e in here:
            if not e.get("label") or e.get("target_kind") not in ("screen", "broken", "handler", "external"):
                continue
            slot = groups.setdefault(e["label"].strip().casefold(), {"label": e["label"].strip(), "targets": set()})
            slot["targets"].add(e["target"])
        for slot in groups.values():
            if len(slot["targets"]) > 1:
                shown = " and ".join(sorted(slot["targets"]))
                findings.append(("SM-DUP", path + "|" + slot["label"].casefold(),
                                 "label \"%s\" opens %s" % (slot["label"], shown), path))
        # a link only navigates; the confirmation belongs to the screen it opens
        bad = [e for e in here if e.get("type") in ("button", "form") and DESTR.search(e.get("label") or "")]
        if bad and not any(e.get("type") == "cancel" for e in here):
            for e in bad:
                findings.append(("SM-DESTRUCTIVE", path + "|" + e["label"],
                                 "destructive \"%s\" with no cancel on this screen" % e["label"], path))


def _scan_notes(edges, flags, notes):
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


def analyze(routes, edges, flags):
    """Checks on the extracted graph; screen_observed adds flows and the browser pass."""
    findings, notes = [], []
    paths = [s["path"] for s in _unique_screens(routes, findings)]
    by_screen = _by_screen(edges)
    _check_reach(paths, edges, by_screen, findings, notes)
    _check_controls(paths, edges, by_screen, findings)
    _scan_notes(edges, flags, notes)
    return findings, notes

