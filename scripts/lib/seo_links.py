"""seo_links: SEO-15 internal links, SEO-16 mixed content, SEO-17 viewport, SEO-18 image size, and the SEO-04 heading note."""
import os
from urllib.parse import urljoin, urlsplit

SKIP_SCHEMES = ("mailto:", "tel:", "javascript:", "data:", "sms:", "#")
# host rewrites a static build cannot see: a link that looks broken may be served by one of these
REWRITE_FILES = ("_redirects", "vercel.json", "netlify.toml", "_routes.json", "static.json")


def page_checks(scan, rel, pg, https):
    scan.ran(rel, "SEO-17", "SEO-18")
    if https:
        scan.ran(rel, "SEO-16")
        mixed = sorted({u for _, u in pg.subres if u.lower().startswith("http://")})
        if mixed:
            scan.x("SEO-16", rel, "%d resource(s) over http:// on an https page (browsers block or warn): %s"
                   % (len(mixed), ", ".join(m[:60] for m in mixed[:3])), "mixed")
    if not pg.meta.get("viewport"):
        scan.x("SEO-17", rel, "no <meta name=\"viewport\">: phones render the desktop layout, and Google indexes the mobile one", "viewport")
    if pg.img_no_size:
        scan.x("SEO-18", rel, "%d <img> without width and height (the layout jumps as they load): %s"
               % (len(pg.img_no_size), ", ".join(pg.img_no_size[:3])), "img-size")
    jump = next(((a, b) for a, b in zip(pg.headings, pg.headings[1:]) if b > a + 1), None)
    if jump:
        scan.notes.append("SEO-04 %s: <h%d> followed by <h%d>; a skipped level is structure for screen readers, not ranking" % (rel, jump[0], jump[1]))


def target(rel, href, host):
    """The build path an internal link points to, or None for another host, an anchor or a scheme to skip."""
    if not href or href.lower().startswith(SKIP_SCHEMES):
        return None
    u = urlsplit(urljoin("https://_build_/" + rel.replace(os.sep, "/"), href))
    if u.netloc not in ("_build_", host) or u.scheme not in ("http", "https"):
        return None
    return u.path or "/"


def site_links(scan, route, host):
    """SEO-15: links to a path the build does not have; pages nothing links to are notes (the sitemap may carry them)."""
    shells = any(pg.shell for pg in scan.pages.values())
    rewrites = [f for f in REWRITE_FILES if os.path.exists(os.path.join(scan.base, f))]
    inbound, broken = {}, {}
    for rel, pg in sorted(scan.pages.items()):
        if pg.kind in ("skipped", "error", "stub"):
            continue
        for href in pg.links:
            path = target(rel, href, host)
            if path is None:
                continue
            r = route(path.lstrip("/"))
            if r in scan.by_route or os.path.exists(os.path.join(scan.base, path.lstrip("/"))):
                if scan.by_route.get(r) != rel:
                    inbound.setdefault(r, set()).add(rel)
            else:
                broken.setdefault(rel, set()).add(path)
    for rel, paths in broken.items():
        scan.ran(rel, "SEO-15")
        if shells or rewrites:
            scan.notes.append("SEO-15 %s: links to %s, not in the build (served by %s?)"
                              % (rel, ", ".join(sorted(paths)[:3]), "the app's router" if shells else ", ".join(rewrites)))
        else:
            scan.x("SEO-15", rel, "%d link(s) to pages not in the build: %s" % (len(paths), ", ".join(sorted(paths)[:3])), "broken")
    orphans = sorted(rel for rel, pg in scan.pages.items() if pg.kind == "page" and pg.route != "/" and pg.route not in inbound)
    for rel, pg in scan.pages.items():
        if pg.kind == "page":
            scan.ran(rel, "SEO-15")
    if orphans and len(scan.pages) > 1:
        scan.notes.append("SEO-15 %d page(s) no other page links to (%s): crawlers reach them only through the sitemap"
                          % (len(orphans), ", ".join(orphans[:3])))
