"""seo_icons: SEO-14, the brand icons of the home page in the build (favicon, apple-touch-icon, web manifest)."""
import json
import os
import posixpath
import re
from urllib.parse import urljoin, urlsplit

from fsutil import read

BRAND_GUIDES = ("DESIGN.md", "docs/BRAND.md", "BRAND.md", "docs/DESIGN.md")
SIZE = re.compile(r"(\d+)x(\d+)")


def in_build(base, page_rel, href, host=""):
    """Build path of a same-site href (relative, or absolute on host), None for another host or a data: URL."""
    u = urlsplit(href)
    if u.scheme == "data" or (u.netloc and u.netloc != host):
        return None
    path = posixpath.normpath(urljoin("/" + page_rel.replace(os.sep, "/"), u.path)).lstrip("/")
    return os.path.join(base, path)


def brand_guide(root):
    return next((g for g in BRAND_GUIDES if os.path.isfile(os.path.join(root, g))), None)


def icons(scan, root):
    rel = scan.by_route.get("/")
    if not rel or scan.pages[rel].kind != "page":
        scan.gap("SEO-14 icons: no indexable home page in the build", "SEO-14")
        return
    scan.ran(rel, "SEO-14")
    pg, base = scan.pages[rel], scan.base
    host = (scan.origin() or ("", ""))[1]
    have = lambda name: os.path.isfile(in_build(base, rel, "/" + name))
    declared = {k: [h for kk, h in pg.icons if kk == k] for k in ("icon", "apple-touch-icon", "manifest")}
    if not declared["icon"] and not (have("favicon.ico") or have("favicon.svg")):
        scan.x("SEO-14", rel, "no favicon (no <link rel=\"icon\"> and no /favicon.ico): tabs, bookmarks and Google's"
               " result list show a blank or generic icon", "favicon")
    for kind in ("icon", "apple-touch-icon"):
        for href in declared[kind]:
            p = in_build(base, rel, href, host)
            if p and not os.path.isfile(p):
                scan.x("SEO-14", rel, "%s %s is not in the build" % (kind, href), kind + href)
    if not declared["apple-touch-icon"] and not have("apple-touch-icon.png"):
        scan.notes.append("SEO-14 %s: no apple-touch-icon; iOS draws a screenshot when the page is added to the home screen"
                          " (180x180 PNG)" % rel)
    for href in declared["manifest"][:1]:
        manifest(scan, rel, href, host)
    guide = brand_guide(root)
    if guide:
        scan.notes.append("SEO-14 brand guide %s: judge icons and card against it (judgment.md § Brand)" % guide)
    else:
        scan.gap("SEO-14 brand fit of icons and card (no brand guide; judgment.md § Brand)", "SEO-14")


def manifest(scan, rel, href, host):
    p = in_build(scan.base, rel, href, host)
    if p is None:
        scan.gap("SEO-14 web manifest %s is on another host" % href, "SEO-14", where=rel)
        return
    if not os.path.isfile(p):
        scan.x("SEO-14", rel, "web manifest %s is not in the build" % href, "manifest" + href)
        return
    try:
        m = json.loads(read(p, 1_000_000))
    except ValueError:
        scan.x("SEO-14", rel, "web manifest %s does not parse" % href, "manifest-json")
        return
    listed = m.get("icons") if isinstance(m, dict) else None
    if not isinstance(listed, list) or not listed:
        scan.x("SEO-14", rel, "web manifest %s has no icons: an installed app shows a generic one" % href, "manifest-icons")
        return
    mrel = os.path.relpath(p, scan.base)
    sizes = set()
    for i in listed:
        if not isinstance(i, dict) or not isinstance(i.get("src"), str):
            continue
        sizes |= {int(w) for w, h in SIZE.findall(str(i.get("sizes", ""))) if w == h}
        ip = in_build(scan.base, mrel, i["src"], host)
        if ip and not os.path.isfile(ip):
            scan.x("SEO-14", rel, "web manifest icon %s is not in the build" % i["src"], "manifest-icon" + i["src"])
    missing = [str(s) for s in (192, 512) if s not in sizes]
    if missing:
        scan.notes.append("SEO-14 %s: web manifest has no %s icon (Android needs 192x192 and 512x512)"
                          % (href, " or ".join("%sx%s" % (s, s) for s in missing)))
