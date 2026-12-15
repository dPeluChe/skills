"""seo-scan: search and AI-search hygiene of a built static site, offline, stdlib only.

Run by scripts/lib/seo-scan.sh as `python3 -I seo_scan.py [--json] <repo-or-build-dir>`.
Reads built HTML (dist/, out/, build/...), never source templates. Exit 0 clean, 1 findings, 2 not run.
"""
import argparse
import os
import re
import sys
import time
import xml.etree.ElementTree as ET
from collections import Counter
from urllib.parse import urlsplit

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seo_json  # noqa: E402
from fsutil import read, walk as walk_dirs  # noqa: E402
from seo_checks import Report, card_weight, ignore_file, image_size, vitals  # noqa: E402
from seo_icons import icons  # noqa: E402
from seo_parse import (BCP47, BING_AI, GOOGLE_HREFLANG, SEARCH_BOTS, SITEMAP_LINE, TRAINING_BOTS, Page,  # noqa: E402
                       can_fetch, has_group, image_urls, ld_nodes, noindex, robots_groups, types)

BUILD_DIRS = ["dist", "out", "build", "_site", ".output/public", ".vercel/output/static", "public"]
# public/ is static assets in Vite, Next and CRA; only these generators build into it
PUBLIC_GENERATORS = ("hugo.toml", "hugo.yaml", "hugo.json", "gatsby-config.js", "gatsby-config.ts", "gatsby-config.mjs")
MAX_HTML = 20_000_000
PAGE_TEXT = 5  # pages whose title and h1 are printed verbatim, so judgment rows quote, not paraphrase
ROBOTS_MAX = 500 * 1024  # RFC 9309: crawlers parse at least 500 KiB; past it the head is what they read
# older sites migrated as-is still publish .htm pages
PAGE_EXT = (".html", ".htm")
_EXT = "(?i:%s)" % "|".join(re.escape(e) for e in PAGE_EXT)
ERROR_PAGES = re.compile(r"(^|/)(404|500)(%s|/index%s)$" % (_EXT, _EXT))
NO_RICH = {"FAQPage", "HowTo"}
NEEDS_RATING = {"Product", "SoftwareApplication"}
EMPTY_ROOT = re.compile(r'<div[^>]*\bid=["\'](root|__next|app|svelte)["\'][^>]*>\s*</div>', re.I)
# a content hash in the name or a framework build folder: the URL changes when the file does
HASHED = re.compile(r"/_astro/|/_next/static/|/static/media/|\.[0-9a-f]{8,}\.\w+$|-(?=[\w-]{0,7}[A-Z])(?=[\w-]{0,7}\d)[\w-]{8}\.\w+$")
NOT_LANG_HOST = re.compile(r"(^|\.)(github\.com|gitlab\.com|bitbucket\.org|localhost|127\.0\.0\.1|example\.(com|org|net)|vercel\.app|netlify\.app|pages\.dev)(:\d+)?$", re.I)




def is_page(name):
    return name.lower().endswith(PAGE_EXT)


def html_files(p):
    if not os.path.isdir(p):
        return []
    files = (os.path.join(d, f) for d, fs in walk_dirs(p, lambda x: x in ("node_modules", ".git")) for f in sorted(fs))
    return [f for f in files if is_page(f) and os.path.isfile(f)]


def public_is_build(root):
    if any(os.path.exists(os.path.join(root, f)) for f in PUBLIC_GENERATORS):
        return True
    pub = os.path.join(root, "public")
    return not os.path.exists(os.path.join(root, "package.json")) and os.path.isdir(pub) and any(
        is_page(f) and os.path.splitext(f)[0] == "index" for f in os.listdir(pub))


def build_dirs(root):
    """Build dirs with HTML, newest first, as (newest HTML mtime, path, HTML files)."""
    found = []
    for d in BUILD_DIRS:
        files = html_files(os.path.join(root, d)) if d != "public" or public_is_build(root) else []
        if files:
            found.append((max(os.path.getmtime(f) for f in files), os.path.join(root, d), files))
    # a root index.html next to package.json is a Vite source template, not a build
    if not found and not os.path.exists(os.path.join(root, "package.json")) and any(is_page(f) for f in os.listdir(root)):
        found.append((0, root, html_files(root)))
    return sorted(found, key=lambda t: t[:2], reverse=True)


def route(rel):
    r = "/" + rel.replace(os.sep, "/")
    r = re.sub(r"(^|/)index%s$" % _EXT, r"\1", r)
    r = re.sub(_EXT + "$", "", r)
    return r.rstrip("/") or "/"


def url_path(u):
    return urlsplit(u).path or "/"


def url_route(u):
    # /x.html, /x.htm and /x/index.html name the same build file as /x (static hosts publish both)
    return route(url_path(u).lstrip("/")) if u else ""


class Scan(Report):
    def __init__(self, base, files, ignore=""):
        super().__init__(ignore)
        self.base, self.files, self.pages, self.by_route, self.closed, self.xdefault = base, files, {}, {}, set(), set()

    def load(self):
        for p in self.files:
            rel, size = os.path.relpath(p, self.base), os.path.getsize(p)
            html = read(p, MAX_HTML)
            pg = Page()
            pg.feed(html)
            pg.shell = bool(EMPTY_ROOT.search(html)) and pg.words < 50
            pg.route = route(rel)
            pg.alt_routes = {url_route(h) for _, h in pg.alts}
            pg.robots = ", ".join(v for v in (pg.meta.get("robots"), pg.meta.get("googlebot")) if v).lower()
            pg.kind = ("skipped" if size > MAX_HTML else "stub" if pg.refresh else "error" if ERROR_PAGES.search("/" + rel)
                       else "noindex" if noindex(pg.robots) else "page")
            if pg.kind == "skipped":
                self.gap("%s (%.1f MB, over the %.1f MB read limit; every page check skipped)" % (rel, size / 1e6, MAX_HTML / 1e6))
            self.pages[rel] = pg
            self.by_route[pg.route] = rel

    def origin(self):
        """(scheme, host) most canonicals use, or None."""
        o = Counter((urlsplit(p.canon[0]).scheme, urlsplit(p.canon[0]).netloc) for p in self.pages.values() if p.canon)
        o = [k for k, _ in o.most_common() if k[1]]
        return o[0] if o else None

    def per_page(self):
        titles, descs, bing, langs, alts, shown = {}, {}, {}, set(), False, 0
        site = (self.origin() or ("", ""))[1]
        shells = [rel for rel, pg in sorted(self.pages.items()) if pg.kind == "noindex" and pg.shell]
        if shells:
            self.notes.append("SEO-01 %d noindex SPA shell(s) (%s): kept out of the duplicate checks; right when those routes"
                              " are not meant to be indexed" % (len(shells), ", ".join(shells[:3])))
        for rel, pg in sorted(self.pages.items()):
            if pg.kind in ("stub", "error", "skipped"):
                continue
            alts = alts or bool(pg.alts)
            self.ran(rel, "SEO-05")
            if pg.kind == "page" and pg.lang:
                langs.add(pg.lang.split("-")[0].lower())
            if not pg.lang:
                self.x("SEO-05", rel, "<html> has no lang", "nolang")
            elif not BCP47.match(pg.lang):
                self.x("SEO-05", rel, "lang '%s' is not a BCP 47 code" % pg.lang, pg.lang)
            if pg.kind != "page":
                continue
            self.ran(rel, "SEO-01", "SEO-02", "SEO-03", "SEO-04", "SEO-11", "SEO-13")
            if re.search(r"nosnippet|max-snippet:\s*0\b", pg.robots):
                self.x("SEO-01", rel, "robots '%s' removes the snippet and the AI Overviews input" % pg.robots, "snippet")
            if noindex(pg.meta.get("bingbot", "")):
                self.x("SEO-01", rel, "<meta name=\"bingbot\"> noindex: the page leaves Bing's results", "bingbot")
            if "unavailable_after" in pg.robots:
                self.notes.append("SEO-01 %s: robots unavailable_after: Google stops showing the page after that date" % rel)
            t = pg.titles[0] if pg.titles else ""
            if not t:
                self.x("SEO-02", rel, "no <title>", "missing")
            else:
                titles.setdefault(t, []).append(rel)
            d = pg.meta.get("description", "").strip()
            if not d:
                self.x("SEO-03", rel, "no meta description", "missing")
            else:
                descs.setdefault(d, []).append(rel)
            if pg.shell:
                self.x("SEO-13", rel, "%d words in the HTML and an empty app root: crawlers that do not run JS see nothing" % pg.words, "csr")
            if pg.h1 != 1 and pg.shell:
                self.notes.append("SEO-04 %s: %d <h1>, a consequence of SEO-13 (the JS shell renders it)" % (rel, pg.h1))
            elif pg.h1 > 1:
                self.notes.append("SEO-04 %s: %d <h1>; structure, not ranking (Google reads the main visible title)" % (rel, pg.h1))
            elif not pg.h1:
                self.x("SEO-04", rel, "0 <h1> (one per page, saying what the page is about)", "none")
            for tok in {re.sub(r"\s+", "", t) for t in pg.meta.get("bingbot", "").lower().split(",")} & {t for t, _ in BING_AI}:
                bing.setdefault(tok, []).append(rel)
            shown += 1
            if shown <= PAGE_TEXT:
                h1 = '"%s"' % pg.h1_text[:120] if pg.h1_text else "none"
                self.notes.append('page %s: title "%s" · h1 %s' % (rel, t[:120], h1))
            self.canonical(rel, pg, site)
            self.hreflang(rel, pg, site)
            self.social(rel, pg)
            self.jsonld(rel, pg)
            if pg.img_no_alt:
                self.x("SEO-11", rel, "%d <img> without alt (alt=\"\" is fine for decoration): %s"
                       % (len(pg.img_no_alt), ", ".join(pg.img_no_alt[:3])), "img-alt")
        if shown > PAGE_TEXT:
            self.notes.append("page: %d more page(s); read their title and h1 in the HTML" % (shown - PAGE_TEXT))
        for kind, seen, rule in (("title", titles, "SEO-02"), ("description", descs, "SEO-03")):
            for val, rels in seen.items():
                if len(rels) > 1:
                    self.x(rule, rels[0], "same %s on %d pages (%s): '%s'" % (kind, len(rels), ", ".join(rels[1:4]), val[:60]), "dup")
        if len(langs) > 1 and not alts:
            self.notes.append("SEO-07 pages in %s and no hreflang: the language versions are not linked to each other"
                              % ", ".join(sorted(langs)))
        for tok, what in BING_AI:
            if tok in bing:
                self.notes.append("SEO-01 <meta name=\"bingbot\"> %s on %d page(s) (%s): %s"
                                  % (tok, len(bing[tok]), ", ".join(bing[tok][:3]), what))

    def canonical(self, rel, pg, site):
        self.ran(rel, "SEO-06")
        if len(pg.canon) > 1:
            self.x("SEO-06", rel, "%d canonical links; one only" % len(pg.canon), "many")
            return
        if not pg.canon:
            self.notes.append("SEO-06 %s: no canonical link" % rel)
            return
        c = pg.canon[0]
        cu, cr = urlsplit(c), url_route(c)
        if not cu.scheme:
            self.x("SEO-06", rel, "canonical '%s' is relative; use the absolute https URL" % c, "relative")
        elif site and cu.netloc != site:
            self.notes.append("SEO-06 %s: canonical to another site (%s); the page leaves this site's results on purpose?"
                              % (rel, cu.netloc))
        elif cr not in self.by_route:
            self.x("SEO-06", rel, "canonical points to %s, which is not a page in the build" % url_path(c), cr, "missing")

    def hreflang(self, rel, pg, site):
        self.ran(rel, "SEO-07")
        if not pg.alts:
            return
        if pg.route not in pg.alt_routes:
            self.x("SEO-07", rel, "hreflang set does not list this page itself", "self")
        codes = sorted({c.lower() for c, _ in pg.alts})
        if len(codes) > 1 and "x-default" not in codes and tuple(codes) not in self.xdefault:
            self.xdefault.add(tuple(codes))
            self.x("SEO-07", rel, "hreflang set %s has no x-default (the version for every other language)" % "/".join(codes), "x-default")
        for code, href in pg.alts:
            if code.lower() == "x-default":
                pass
            elif not BCP47.match(code):
                self.x("SEO-07", rel, "hreflang '%s' is not a language(-region) code" % code, code)
            elif not GOOGLE_HREFLANG.match(code):
                self.gap("SEO-07 hreflang '%s' is valid BCP 47 but outside the ISO 639-1 / ISO 3166-1 alpha-2"
                         " form Google documents; whether Google uses it" % code, "SEO-07", where=rel)
            r, host = url_route(href), urlsplit(href).netloc
            if site and host and host != site and self.foreign(rel, code, host, site):
                continue
            target = None if site and host not in ("", site) else self.pages.get(self.by_route.get(r))
            if target is None or target.kind == "skipped":
                self.gap("SEO-07 reciprocity for %s -> %s (not in this build)" % (rel, r), "SEO-07", where=rel)
            elif pg.route not in target.alt_routes:
                self.x("SEO-07", rel, "%s (%s) does not link back with hreflang" % (r, code), r)

    def foreign(self, rel, code, host, site):
        """True when the target is a finding; another host that may be a real language version is a note."""
        host, site = host.lower(), site.lower()
        if host.removeprefix("www.") == site.removeprefix("www."):
            why = "the canonical host is %s (one host everywhere)" % site
        elif NOT_LANG_HOST.search(host):
            why = "not a language version of %s (it splits the set)" % site
        else:
            self.notes.append("SEO-07 %s: hreflang '%s' points at %s: right only if it is the official '%s' version"
                              % (rel, code, host, code))
            return False
        self.x("SEO-07", rel, "hreflang '%s' points at %s, %s" % (code, host, why), "host" + host)
        return True

    def social(self, rel, pg):
        self.ran(rel, "SEO-10")
        for k in ("og:title", "og:image"):
            if not pg.meta.get(k):
                self.x("SEO-10", rel, "no %s: links shared in chats and social show no card" % k, k)
        img = pg.meta.get("og:image", "")
        if not img:
            return
        iu = urlsplit(img)
        if HASHED.search(iu.path):
            self.x("SEO-10", rel, "og:image %s is a hashed build asset: the next build that touches it breaks the card;"
                   " use a stable path such as /og.png" % iu.path, "hashed")
        if not iu.scheme:
            self.x("SEO-10", rel, "og:image '%s' is relative; scrapers need the absolute https URL" % img, "rel")
        f = None if "/api/" in img or iu.query else os.path.join(self.base, url_path(img).lstrip("/"))
        if iu.scheme and f and iu.path.endswith((".png", ".jpg", ".jpeg", ".webp")) and not os.path.exists(f):
            self.gap("SEO-10 og:image %s is not in the build (served elsewhere?)" % iu.path, "SEO-10", where=rel)
        if not pg.meta.get("og:image:alt"):
            self.notes.append("SEO-10 %s: og:image has no og:image:alt" % rel)
        if not (pg.meta.get("og:image:width") and pg.meta.get("og:image:height")):
            self.notes.append("SEO-10 %s: no og:image:width and og:image:height; scrapers download the image to size the card" % rel)
        if not pg.meta.get("twitter:card"):
            self.notes.append("SEO-10 %s: no twitter:card; X shows a small card or none (summary_large_image)" % rel)
        if f:
            self.card(rel, img, f)

    def card(self, rel, img, f):
        """The card a chat or social app draws: size, shape, format and weight of the image in the build."""
        if f.lower().endswith(".svg"):
            self.notes.append("SEO-10 %s: og:image %s is SVG; Facebook, X and LinkedIn do not draw SVG cards (use PNG or JPEG)"
                              % (rel, img))
            return
        if not os.path.isfile(f):
            return
        kind, why = card_weight(os.path.getsize(f))
        if kind == "finding":
            self.x("SEO-10", rel, "og:image %s %s" % (img, why), "weight")
        elif kind:
            self.notes.append("SEO-10 %s: og:image %s %s" % (rel, img, why))
        wh = image_size(f)
        if not wh:
            return
        w, h = wh
        if min(w, h) < 600 or not 1.6 <= w / float(h) <= 2.1:
            self.notes.append("SEO-10 %s: og:image is %dx%d; cards are drawn at 1.91:1, 1200x630 is the documented size"
                              % (rel, w, h))

    def jsonld(self, rel, pg):
        self.ran(rel, "SEO-08")
        for i, raw in enumerate(pg.ld, 1):
            try:
                self.ld_block(rel, raw)
            except Exception as e:  # one odd block must not cost the scan of every other page
                self.gap("SEO-08 JSON-LD block %d of %s (%s: %s)" % (i, rel, type(e).__name__, e), "SEO-08", where=rel)

    def ld_block(self, rel, raw):
        try:
            nodes = ld_nodes(raw)
        except (ValueError, RecursionError) as e:
            self.x("SEO-08", rel, "JSON-LD does not parse: %s" % e, "parse")
            return
        for n in nodes:
            ts, odd = types(n)
            if odd:
                self.x("SEO-08", rel, "JSON-LD @type must be a string or a list of strings", "type")
            if "@context" in n and "schema.org" not in str(n["@context"]):
                self.x("SEO-08", rel, "JSON-LD @context is not schema.org", "ctx")
            if ts & NO_RICH:
                self.notes.append("SEO-08 %s: %s markup has no Search benefit since 2023/2026 (harmless)" % (rel, "/".join(ts & NO_RICH)))
            if ts & NEEDS_RATING and not (n.get("aggregateRating") or n.get("review")):
                self.notes.append("SEO-08 %s: %s without a real rating or review is not rich-result eligible; never invent one"
                                  % (rel, "/".join(ts & NEEDS_RATING)))
            items = n.get("itemListElement")
            if "BreadcrumbList" in ts and (len(items) if isinstance(items, list) else 1 if items else 0) < 2:
                self.x("SEO-08", rel, "BreadcrumbList needs at least 2 items", "crumbs")
            if "WebSite" in ts and not (n.get("name") and n.get("url")):
                self.x("SEO-08", rel, "WebSite needs name and url (it sets the site name in results)", "website")
            for key in ("logo", "image"):
                for u in image_urls(n.get(key)):
                    if HASHED.search(urlsplit(u).path):
                        self.x("SEO-08", rel, "JSON-LD %s %s is a hashed build asset: the next build that touches it"
                               " breaks it; use a stable path such as /logo.png" % (key, u), key + u)

    def robots(self):
        """Each bot of the aeo.md table resolved per RFC 9309; returns (Sitemap: URLs, groups)."""
        p = os.path.join(self.base, "robots.txt")
        self.ran("robots.txt", "SEO-09")
        if not os.path.exists(p):
            self.notes.append("SEO-09 no robots.txt (everything is crawlable; add one with a Sitemap: line)")
            return [], []
        text = read(p, ROBOTS_MAX, truncate=True)
        g = robots_groups(text)
        self.closed = {a for a in SEARCH_BOTS + ("*",) if not can_fetch(g, a, "/")}
        blocked = [b for b in SEARCH_BOTS if b in self.closed]
        if "*" in self.closed and len(blocked) == len(SEARCH_BOTS):
            self.x("SEO-09", "robots.txt", "Disallow: / for every crawler (fine on staging only)", "all", "blocked")
            blocked = []
        elif "*" in self.closed:
            self.notes.append("SEO-09 robots.txt closes / to `*`: crawlers without a group of their own stay out")
        for b in blocked:
            self.x("SEO-09", "robots.txt", "%s is blocked: the site cannot appear in its answers" % b, b, "blocked")
        for b in TRAINING_BOTS:
            if has_group(g, b) and not can_fetch(g, b, "/"):
                self.notes.append("SEO-09 robots.txt blocks %s (training only; search visibility unaffected)" % b)
        if has_group(g, "__usage_ai-training"):
            self.notes.append("SEO-09 robots.txt has a __usage_ai-training group (%s): the shared do-not-train preference, the"
                              " owner's choice; not a bot and not a search control"
                              % ("the whole site" if not can_fetch(g, "__usage_ai-training", "/") else "some paths"))
        sm = SITEMAP_LINE.findall(text)
        if not sm:
            self.notes.append("SEO-09 robots.txt has no Sitemap: line")
        return sm, g

    def sitemap_locs(self, files):
        """Page URLs from the sitemaps, following sitemap indexes; None when no sitemap exists."""
        locs, parsed, seen = [], 0, set()
        while files:
            f = files.pop()
            p = os.path.join(self.base, f)
            if f in seen or not os.path.exists(p):
                continue
            seen.add(f)
            parsed += 1
            self.ran(f, "SEO-09")
            try:
                tree = ET.parse(p).getroot()
            except ET.ParseError as e:
                self.x("SEO-09", f, "sitemap does not parse: %s" % e, "parse", "sitemap")
                continue
            is_index = tree.tag.endswith("sitemapindex")
            for loc in tree.iter():
                if loc.tag.endswith("loc") and loc.text:
                    u = loc.text.strip()
                    if is_index:
                        files.append(url_path(u).lstrip("/"))
                    else:
                        locs.append(u)
        return locs if parsed else None

    def robots_sitemap(self):
        sm, g = self.robots()
        self.ran("sitemap", "SEO-09")
        files = [f for f in ("sitemap-index.xml", "sitemap.xml") if os.path.exists(os.path.join(self.base, f))]
        locs = self.sitemap_locs(files + [url_path(u).lstrip("/") for u in sm])
        if locs is None:
            self.x("SEO-09", "sitemap", "no sitemap in the build", "missing", "sitemap")
            return
        listed = self.sitemap_vs_pages(locs, self.origin(), g)
        for r, rel in sorted(self.by_route.items()):
            pg = self.pages[rel]
            moved = pg.canon and url_route(pg.canon[0]) != r
            if pg.kind == "page":
                self.ran(r, "SEO-09")
            if pg.kind == "page" and r not in listed and not moved:
                self.x("SEO-09", r, "indexable page not in the sitemap: crawlers find it later, or not at all", "unlisted")

    def sitemap_vs_pages(self, locs, origin, g):
        """Each sitemap URL against robots.txt, the canonical origin and its page; returns the routes listed."""
        listed = set()
        if not origin:
            self.gap("SEO-09 sitemap scheme and host (no absolute canonical to compare them with)", "SEO-09", where="sitemap")
        # bots without a group of their own follow `*`, which speaks for them; closed at / is reported by robots()
        agents = [a for a in SEARCH_BOTS if has_group(g, a)] + ["*"]
        for u in locs:
            lu, r = urlsplit(u), url_route(u)
            listed.add(r)
            pg = self.pages.get(self.by_route.get(r))
            other = origin and (lu.scheme, lu.netloc) != origin
            if other:
                self.x("SEO-09", "sitemap", "lists %s, but the canonical URLs are on %s://%s" % (u, origin[0], origin[1]), "origin" + u)
            path = url_path(u) + ("?" + lu.query if lu.query else "")
            stops = [a for a in agents if a not in self.closed and not can_fetch(g, a, path)]
            if stops:
                self.x("SEO-09", "sitemap", "lists %s, which robots.txt blocks for %s" % (r, ", ".join(stops)), "blocked" + r)
            if pg is None:
                self.x("SEO-09", "sitemap", "lists %s, which is not a page in the build" % url_path(u), r)
            elif pg.kind == "noindex":
                self.x("SEO-01", self.by_route[r], "noindex page listed in the sitemap", "sitemap")
            elif pg.kind == "page" and pg.canon:
                c = pg.canon[0]
                host = urlsplit(c).netloc
                if url_route(c) != r or (host and not other and host != lu.netloc):
                    self.x("SEO-09", "sitemap", "lists %s, whose canonical is %s (list the canonical URL)" % (u, c), "canon" + r)
        return listed

    def llms(self):
        p = os.path.join(self.base, "llms.txt")
        self.ran("llms.txt", "SEO-12")
        if not os.path.exists(p):
            self.notes.append("SEO-12 no /llms.txt (optional: no search engine ranks with it; costs minutes on a landing)")
            return
        t = read(p)
        if not re.match(r"\ufeff?\s*# \S", t):
            self.x("SEO-12", "llms.txt", "does not start with an H1 (the only required part of the format)", "h1")
        for u in re.findall(r"\]\(([^)\s]+)\)", t):
            lu = urlsplit(u)
            if not lu.path or lu.scheme:
                continue
            if url_route(u) not in self.by_route and not os.path.exists(os.path.join(self.base, url_path(u).lstrip("/"))):
                self.x("SEO-12", "llms.txt", "links to %s, which is not in the build" % u, u)


NOT_ASSESSED = ["HTTP status, redirects and X-Robots-Tag headers (need the live site: flowkit seo-live <url>)",
                "indexing and AI citations (Search Console, Bing Webmaster Tools)"]


def main():
    ap = argparse.ArgumentParser(prog="flowkit seo-scan", description="search and AI-search hygiene of the built site")
    ap.add_argument("path", nargs="?", default=".", help="the repo or its build dir")
    ap.add_argument("--json", action="store_true", help="one JSON document on stdout (references/json.md)")
    ap.add_argument("--base-url", help="the public site URL; --json then adds page_url next to each build path")
    opts = ap.parse_args()
    b = urlsplit(opts.base_url or "")
    if opts.base_url is not None and (b.scheme not in ("http", "https") or not b.netloc or b.query or b.fragment):
        ap.error("--base-url must be an http(s) URL with no query or fragment: %s" % opts.base_url)
    seo_json.JSON, root = opts.json, opts.path
    if not os.path.isdir(root):
        return seo_json.not_run("seo-scan", root, "x seo-scan: no such directory: %s" % root)
    dirs = build_dirs(root)
    if not dirs:
        why = (" (public/ holds static assets here: package.json and no Hugo or Gatsby config)"
               if os.path.isdir(os.path.join(root, "public")) else "")
        return seo_json.not_run("seo-scan", root, "-- seo-scan: not run: no built HTML in %s (%s)%s; build the site first,"
                                " the scan never reads templates" % (root, ", ".join(BUILD_DIRS), why))
    base = dirs[0][1]
    ignore_path, ignore = ignore_file(root)
    s = Scan(base, dirs[0][2], ignore)
    s.base_url = opts.base_url and opts.base_url.rstrip("/")
    stamp = lambda t: time.strftime("%Y-%m-%d %H:%M", time.localtime(t))
    if len(dirs) > 1:
        s.notes.append("%d build dirs: scanned %s (newest HTML %s), ignored %s" % (len(dirs), base, stamp(dirs[0][0]),
                       ", ".join("%s (%s)" % (p, stamp(t)) for t, p, _ in dirs[1:])))
    s.load()
    s.per_page()
    s.robots_sitemap()
    s.llms()
    icons(s, root)
    vitals(root, s)
    kinds = Counter(p.kind for p in s.pages.values())
    if kinds["page"] == 1 and any(p.kind == "page" and p.shell for p in s.pages.values()):
        s.gap("SEO-13 routes of this single-page app: one HTML answers every path; list the router's"
              " routes and check each one live (SKILL.md Step 2)", "SEO-13")
    seo_json.say("-- seo-scan (%s, %d page(s), %d redirect stub(s) and %d error page(s) skipped)"
                 % (base, len(s.pages), kinds["stub"], kinds["error"]))
    return s.emit("seo-scan", ignore_path, NOT_ASSESSED, base)

if __name__ == "__main__":
    sys.exit(seo_json.run(main, "seo-scan"))
