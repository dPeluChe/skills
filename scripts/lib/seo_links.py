"""seo_links: SEO-15 internal links, SEO-16 mixed content, SEO-17 viewport, SEO-18 image size, and the SEO-04 heading note."""
import os
import re
from urllib.parse import unquote, urljoin, urlsplit

SKIP_SCHEMES = ("mailto:", "tel:", "javascript:", "data:", "sms:", "#")
# host rewrites a static build cannot see: a link that looks broken may be served by one of these
REWRITE_FILES = ("_redirects", "vercel.json", "netlify.toml", "_routes.json", "static.json")
LOCAL = re.compile(r"http://(?:localhost|127\.0\.0\.1)(?::\d+)?(?:[/?#]|$)", re.I)


def page_checks(scan, rel, pg, https):
    scan.ran(rel, "SEO-17", "SEO-18")
    if https:
        scan.ran(rel, "SEO-16")
        mixed = sorted({u for _, u in pg.subres if u.lower().startswith("http://") and not LOCAL.match(u)})
        if mixed:
            scan.x("SEO-16", rel, "%d resource(s) over http:// on an https page (browsers block or warn): %s"
                   % (len(mixed), ", ".join(m[:60] for m in mixed[:3])), " ".join(mixed))
    if not pg.meta.get("viewport"):
        scan.x("SEO-17", rel, "no <meta name=\"viewport\">: phones render the desktop layout, and Google indexes the mobile one", "viewport")
    if pg.img_no_size:
        scan.x("SEO-18", rel, "%d <img> without width and height (the layout jumps as they load): %s"
               % (len(pg.img_no_size), ", ".join(pg.img_no_size[:3])), "img-size")
    return next(((a, b) for a, b in zip(pg.headings, pg.headings[1:]) if b > a + 1), None)


def heading_note(scan, jumps):
    if jumps:
        scan.notes.append("SEO-04 %d page(s) skip a heading level (%s): structure for screen readers, not ranking"
                          % (len(jumps), ", ".join("%s h%d to h%d" % (r, a, b) for r, (a, b) in jumps[:3])))


def targets(rel, pg, href, host, prefix):
    """Build paths an internal link may point to (a flat x.html page is served as /x or /x.html), or [] to skip it.
    A root-absolute link on a project site must stay under the base path; outside it, the path comes back as "!path"."""
    if not href or href.lower().startswith(SKIP_SCHEMES):
        return []
    page = "/" + rel.replace(os.sep, "/")
    bases = [page] if os.path.basename(page).startswith("index.") else [page, page.rsplit(".", 1)[0] + "/"]
    out = []
    for b in bases:
        u = urlsplit(urljoin(urljoin("https://_build_" + b, pg.base_href), href))
        if u.netloc not in ("_build_", host) or u.scheme not in ("http", "https"):
            return []
        p = unquote(u.path) or "/"
        rooted = href.startswith("/") and not href.startswith("//") or bool(urlsplit(href).netloc)
        if prefix != "/" and rooted:
            p = p[len(prefix) - 1:] if p.startswith(prefix) or p + "/" == prefix else "!" + p
        out.append(p)
    return out


def site_links(scan, route, origin, root):
    """SEO-15: links to a path the build does not have; pages nothing links to are notes."""
    host = origin[1] if origin else ""
    home = scan.pages.get(scan.by_route.get("/", ""))
    # a project site (GitHub Pages, Astro base) serves the build under a path its home canonical names
    prefix = (urlsplit(home.canon[0]).path.rstrip("/") + "/") if home and home.canon else "/"
    files = {"/" + os.path.relpath(os.path.join(d, f), scan.base).replace(os.sep, "/")
             for d, _, fs in os.walk(scan.base) for f in fs}
    local = [f for f in REWRITE_FILES if "/" + f in files or os.path.exists(os.path.join(root, f))]
    shells = any(pg.shell for pg in scan.pages.values())
    inbound, broken = {}, {}
    for rel, pg in sorted(scan.pages.items()):
        if pg.kind in ("skipped", "error"):
            continue
        hrefs = [pg.refresh_to] if pg.kind == "stub" else pg.links
        for href in hrefs:
            paths = targets(rel, pg, href, host, prefix)
            found = [route(p.lstrip("/")) for p in paths if route(p.lstrip("/")) in scan.by_route or p in files]
            if found:
                if scan.by_route.get(found[0]) != rel:
                    inbound.setdefault(found[0], set()).add(rel)
            elif paths:
                p = paths[0]
                broken.setdefault(rel, set()).add(p[1:] + " (outside %s)" % prefix if p.startswith("!") else p)
    for rel, pg in scan.pages.items():
        if pg.kind in ("page", "noindex", "stub") and rel not in broken:
            scan.ran(rel, "SEO-15")
    for rel, paths in sorted(broken.items()):
        shown = ", ".join(sorted(paths)[:3])
        if shells or local:
            scan.gap("SEO-15 %s: links to %s, not in the build (served by %s?)"
                     % (rel, shown, "the app's router" if shells else ", ".join(local)), "SEO-15", where=rel)
        else:
            scan.x("SEO-15", rel, "%d link(s) to pages not in the build: %s" % (len(paths), shown), " ".join(sorted(paths)))
    orphans = sorted(rel for rel, pg in scan.pages.items() if pg.kind == "page" and pg.route != "/" and pg.route not in inbound)
    if orphans and len(scan.pages) > 1:
        scan.notes.append("SEO-15 %d page(s) no internal link points to (%s): crawlers find them only through the sitemap, if listed"
                          % (len(orphans), ", ".join(orphans[:3])))
    if not origin and any(pg.kind in ("page", "noindex") for pg in scan.pages.values()):
        scan.gap("SEO-16 mixed content: whether the site is https (no page names its origin in a canonical URL)", "SEO-16")
