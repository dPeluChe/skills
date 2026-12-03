"""seo-scan: search and AI-search hygiene of a built static site, offline, stdlib only.

Run by scripts/lib/seo-scan.sh as `python3 -I seo_scan.py <repo-or-build-dir>`.
Reads built HTML (dist/, out/, build/...), never source templates. Exit 0 clean, 1 findings, 2 not run.
"""
import json
import os
import re
import sys
import time
import xml.etree.ElementTree as ET
from collections import Counter
from html.parser import HTMLParser
from urllib.parse import urlsplit

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fsutil import read, run, walk as walk_dirs  # noqa: E402
from seo_checks import Report, ignore_file, vitals  # noqa: E402

BUILD_DIRS = ["dist", "out", "build", "_site", ".output/public", ".vercel/output/static", "public"]
# public/ is static assets in Vite, Next and CRA; only these generators build into it
PUBLIC_GENERATORS = ("hugo.toml", "hugo.yaml", "hugo.json", "gatsby-config.js", "gatsby-config.ts", "gatsby-config.mjs")
MAX_HTML = 20_000_000
ROBOTS_MAX = 500 * 1024  # RFC 9309: crawlers parse at least 500 KiB; past it the head is what they read
ERROR_PAGES = re.compile(r"(^|/)(404|500)(\.html|/index\.html)$")
# the crawler table in skills/seo-review/references/aeo.md
SEARCH_BOTS = ("Googlebot", "Bingbot", "OAI-SearchBot", "Claude-SearchBot", "PerplexityBot", "Applebot")
TRAINING_BOTS = ("GPTBot", "ClaudeBot", "Google-Extended", "Applebot-Extended", "CCBot")
# RFC 5646 langtag syntax (grandfathered irregular tags aside), case-insensitive
BCP47 = re.compile(r"^(?:x(?:-[a-z0-9]{1,8})+|(?:[a-z]{2,3}(?:-[a-z]{3}){0,3}|[a-z]{4,8})(?:-[a-z]{4})?(?:-(?:[a-z]{2}|\d{3}))?"
                   r"(?:-(?:[a-z0-9]{5,8}|\d[a-z0-9]{3}))*(?:-[0-9a-wyz](?:-[a-z0-9]{2,8})+)*(?:-x(?:-[a-z0-9]{1,8})+)?)$", re.I)
GOOGLE_HREFLANG = re.compile(r"^[a-z]{2,3}(-[a-z]{4})?(-[a-z]{2})?$", re.I)
NO_RICH = {"FAQPage", "HowTo"}
NEEDS_RATING = {"Product", "SoftwareApplication"}
SKIP_TEXT = {"script", "style", "template", "noscript", "svg"}
WORD = re.compile(r"\w+")
EMPTY_ROOT = re.compile(r'<div[^>]*\bid=["\'](root|__next|app|svelte)["\'][^>]*>\s*</div>', re.I)
# a content hash in the name or a framework build folder: the URL changes when the file does
HASHED = re.compile(r"/_astro/|/_next/static/|/static/media/|\.[0-9a-f]{8,}\.\w+$|-(?=[\w-]{0,7}[A-Z])(?=[\w-]{0,7}\d)[\w-]{8}\.\w+$")
NOT_LANG_HOST = re.compile(r"(^|\.)(github\.com|gitlab\.com|bitbucket\.org|localhost|127\.0\.0\.1|example\.(com|org|net)|vercel\.app|netlify\.app|pages\.dev)(:\d+)?$")
# skills/seo-review/references/aeo.md § Bing
BING_AI = (("ai-training:disallow", "no training on the page (the owner's choice; regular Bing results unchanged)"),
           ("ai-grounding:disallow", "the page does not inform Bing and Copilot generated answers (the Bing analog of nosnippet for AI;"
            " regular Bing results unchanged)"),
           ("ai-grounding:disallowextended", "grounding only in Microsoft's own AI experiences, not third-party grounding services"))


class Page(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.lang = None
        self.titles, self.h1, self.canon, self.alts, self.ld, self.img_no_alt = [], 0, [], [], [], []
        self.meta, self.refresh, self.words, self.shell = {}, False, 0, False
        self._skip, self._in_title, self._ld, self._buf = 0, False, False, []
        self.route, self.kind, self.alt_routes, self.robots = "/", "page", set(), ""

    def handle_starttag(self, tag, attrs):
        a = {k.lower(): (v or "") for k, v in attrs}
        if tag == "html":
            self.lang = a.get("lang")
        elif tag == "title" and not self._skip:
            self._in_title, self._buf = True, []
        elif tag == "meta":
            key = (a.get("name") or a.get("property") or "").lower()
            if key:
                if key in ("robots", "googlebot", "bingbot") and key in self.meta:
                    self.meta[key] += ", " + a.get("content", "")
                else:
                    self.meta.setdefault(key, a.get("content", ""))
            if a.get("http-equiv", "").lower() == "refresh":
                self.refresh = True
        elif tag == "link":
            rel = a.get("rel", "").lower().split()
            if "canonical" in rel:
                self.canon.append(a.get("href", ""))
            if "alternate" in rel and a.get("hreflang"):
                self.alts.append((a["hreflang"], a.get("href", "")))
        elif tag == "h1" and not self._skip:
            self.h1 += 1
        elif tag == "img" and "alt" not in a and not self._skip:
            self.img_no_alt.append(a.get("src", "")[:60])
        elif tag == "script" and a.get("type", "").lower() == "application/ld+json":
            self._ld, self._buf = True, []
        if tag in SKIP_TEXT:
            self._skip += 1

    def handle_endtag(self, tag):
        if tag == "title" and self._in_title:
            self.titles.append(" ".join("".join(self._buf).split()))
            self._in_title = False
        if tag == "script" and self._ld:
            self.ld.append("".join(self._buf))
            self._ld = False
        if tag in SKIP_TEXT and self._skip:
            self._skip -= 1

    def handle_data(self, data):
        if self._in_title or self._ld:
            self._buf.append(data)
        elif not self._skip:
            self.words += len(WORD.findall(data))


def html_files(p):
    if not os.path.isdir(p):
        return []
    files = (os.path.join(d, f) for d, fs in walk_dirs(p, lambda x: x in ("node_modules", ".git")) for f in sorted(fs))
    return [f for f in files if f.endswith(".html") and os.path.isfile(f)]


def public_is_build(root):
    if any(os.path.exists(os.path.join(root, f)) for f in PUBLIC_GENERATORS):
        return True
    return not os.path.exists(os.path.join(root, "package.json")) and os.path.exists(os.path.join(root, "public", "index.html"))


def build_dirs(root):
    """Build dirs with HTML, newest first, as (newest HTML mtime, path, HTML files)."""
    found = []
    for d in BUILD_DIRS:
        files = html_files(os.path.join(root, d)) if d != "public" or public_is_build(root) else []
        if files:
            found.append((max(os.path.getmtime(f) for f in files), os.path.join(root, d), files))
    # a root index.html next to package.json is a Vite source template, not a build
    if not found and not os.path.exists(os.path.join(root, "package.json")) and any(f.endswith(".html") for f in os.listdir(root)):
        found.append((0, root, html_files(root)))
    return sorted(found, key=lambda t: t[:2], reverse=True)


def noindex(robots):
    return bool({t.strip() for t in robots.lower().split(",")} & {"noindex", "none"})


def robots_groups(text):
    """RFC 9309 groups as ([agents], [(allow, pattern length, regex)]); stacked user-agent lines share one group."""
    groups, rules = [], False
    for line in text.splitlines():
        k, _, v = line.split("#", 1)[0].strip().partition(":")
        k, v = k.strip().lower(), v.strip()
        if k == "user-agent":
            if rules or not groups:
                groups.append(([], []))
                rules = False
            groups[-1][0].append(v.lower())
        elif k in ("allow", "disallow") and groups:
            rules = True
            if v:
                rx = re.escape(v).replace(r"\*", ".*")
                groups[-1][1].append((k == "allow", len(v), re.compile(rx[:-2] + "$" if rx.endswith(r"\$") else rx)))
    return groups


def has_group(groups, agent):
    return any(agent.lower() in agents for agents, _ in groups)


def can_fetch(groups, agent, path):
    """RFC 9309: every group naming the agent, else every `*` group; longest match wins, a tie goes to allow."""
    a = agent.lower() if has_group(groups, agent) else "*"
    best = (-1, True)
    for allow, n, rx in (r for agents, rs in groups if a in agents for r in rs):
        if rx.match(path):
            best = max(best, (n, allow))
    return best[1]


def route(rel):
    r = "/" + rel.replace(os.sep, "/")
    r = re.sub(r"(^|/)index\.html$", r"\1", r)
    r = re.sub(r"\.html$", "", r)
    return r.rstrip("/") or "/"


def url_route(u):
    return (urlsplit(u).path.rstrip("/") or "/") if u else ""


def as_list(v):
    return v if isinstance(v, list) else [v]


def ld_nodes(raw):
    data = json.loads(raw)
    stack, out = as_list(data), []
    while stack:
        n = stack.pop()
        if isinstance(n, dict):
            out.append(n)
            stack.extend(as_list(n.get("@graph", [])))
    return out


def ld_urls(v):
    """URLs of a JSON-LD image or logo: a string, an ImageObject or a list of them."""
    out = []
    for x in as_list(v) if v else []:
        u = x.get("url") or x.get("contentUrl") if isinstance(x, dict) else x
        if isinstance(u, str):
            out.append(u)
    return out


def types(node):
    """(@type names, True when some @type entry is not a string)."""
    t = as_list(node.get("@type", []))
    return {x for x in t if isinstance(x, str)}, any(not isinstance(x, str) for x in t)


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
                self.gaps.append("%s (%.1f MB, over the %.1f MB read limit; every page check skipped)"
                                 % (rel, size / 1e6, MAX_HTML / 1e6))
            self.pages[rel] = pg
            self.by_route[pg.route] = rel

    def origin(self):
        """(scheme, host) most canonicals use, or None."""
        o = Counter((urlsplit(p.canon[0]).scheme, urlsplit(p.canon[0]).netloc) for p in self.pages.values() if p.canon)
        o = [k for k, _ in o.most_common() if k[1]]
        return o[0] if o else None

    def per_page(self):
        titles, descs, bing = {}, {}, {}
        site = (self.origin() or ("", ""))[1]
        shells = [rel for rel, pg in sorted(self.pages.items()) if pg.kind == "noindex" and pg.shell]
        if shells:
            self.notes.append("SEO-01 %d noindex SPA shell(s) (%s): kept out of the duplicate checks; right when those routes"
                              " are not meant to be indexed" % (len(shells), ", ".join(shells[:3])))
        for rel, pg in sorted(self.pages.items()):
            if pg.kind in ("stub", "error", "skipped"):
                continue
            if not pg.lang:
                self.x("SEO-05", rel, "<html> has no lang", "nolang")
            elif not BCP47.match(pg.lang):
                self.x("SEO-05", rel, "lang '%s' is not a BCP 47 code" % pg.lang, pg.lang)
            if pg.kind != "page":
                continue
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
            self.canonical(rel, pg, site)
            self.hreflang(rel, pg, site)
            self.social(rel, pg)
            self.jsonld(rel, pg)
            if pg.img_no_alt:
                self.x("SEO-11", rel, "%d <img> without alt (alt=\"\" is fine for decoration): %s"
                       % (len(pg.img_no_alt), ", ".join(pg.img_no_alt[:3])), "img-alt")
        for kind, seen, rule in (("title", titles, "SEO-02"), ("description", descs, "SEO-03")):
            for val, rels in seen.items():
                if len(rels) > 1:
                    self.x(rule, rels[0], "same %s on %d pages (%s): '%s'" % (kind, len(rels), ", ".join(rels[1:4]), val[:60]), "dup")
        for tok, what in BING_AI:
            if tok in bing:
                self.notes.append("SEO-01 <meta name=\"bingbot\"> %s on %d page(s) (%s): %s"
                                  % (tok, len(bing[tok]), ", ".join(bing[tok][:3]), what))

    def canonical(self, rel, pg, site):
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
            self.x("SEO-06", rel, "canonical points to %s, which is not a page in the build" % cr, cr, "missing")

    def hreflang(self, rel, pg, site):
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
                self.gaps.append("SEO-07 hreflang '%s' is valid BCP 47 but outside the ISO 639-1 / ISO 3166-1 alpha-2"
                                 " form Google documents; whether Google uses it" % code)
            r, host = url_route(href), urlsplit(href).netloc
            if site and host and host != site and self.foreign(rel, code, host, site):
                continue
            target = None if site and host not in ("", site) else self.pages.get(self.by_route.get(r))
            if target is None or target.kind == "skipped":
                self.gaps.append("SEO-07 reciprocity for %s -> %s (not in this build)" % (rel, r))
            elif pg.route not in target.alt_routes:
                self.x("SEO-07", rel, "%s (%s) does not link back with hreflang" % (r, code), r)

    def foreign(self, rel, code, host, site):
        """True when the target is a finding; another host that may be a real language version is a note."""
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
        elif "/api/" not in img and not iu.query and iu.path.endswith((".png", ".jpg", ".jpeg", ".webp")) \
                and not os.path.exists(os.path.join(self.base, iu.path.lstrip("/"))):
            self.gaps.append("SEO-10 og:image %s is not in the build (served elsewhere?)" % iu.path)
        if not pg.meta.get("og:image:alt"):
            self.notes.append("SEO-10 %s: og:image has no og:image:alt" % rel)

    def jsonld(self, rel, pg):
        for i, raw in enumerate(pg.ld, 1):
            try:
                self.ld_block(rel, raw)
            except Exception as e:  # one odd block must not cost the scan of every other page
                self.gaps.append("SEO-08 JSON-LD block %d of %s (%s: %s)" % (i, rel, type(e).__name__, e))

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
                for u in ld_urls(n.get(key)):
                    if HASHED.search(urlsplit(u).path):
                        self.x("SEO-08", rel, "JSON-LD %s %s is a hashed build asset: the next build that touches it"
                               " breaks it; use a stable path such as /logo.png" % (key, u), key + u)

    def robots(self):
        """Each bot of the aeo.md table resolved per RFC 9309; returns (Sitemap: URLs, groups)."""
        p = os.path.join(self.base, "robots.txt")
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
        sm = re.findall(r"(?im)^sitemap:\s*(\S+)", text)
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
                        files.append(urlsplit(u).path.lstrip("/"))
                    else:
                        locs.append(u)
        return locs if parsed else None

    def robots_sitemap(self):
        sm, g = self.robots()
        files = [f for f in ("sitemap-index.xml", "sitemap.xml") if os.path.exists(os.path.join(self.base, f))]
        locs = self.sitemap_locs(files + [urlsplit(u).path.lstrip("/") for u in sm])
        if locs is None:
            self.x("SEO-09", "sitemap", "no sitemap in the build", "missing", "sitemap")
            return
        listed = self.sitemap_vs_pages(locs, self.origin(), g)
        for r, rel in sorted(self.by_route.items()):
            pg = self.pages[rel]
            moved = pg.canon and url_route(pg.canon[0]) != r
            if pg.kind == "page" and r not in listed and not moved:
                self.notes.append("SEO-09 %s is indexable but not in the sitemap" % r)

    def sitemap_vs_pages(self, locs, origin, g):
        """Each sitemap URL against robots.txt, the canonical origin and its page; returns the routes listed."""
        listed = set()
        if not origin:
            self.gaps.append("SEO-09 sitemap scheme and host (no absolute canonical to compare them with)")
        # bots without a group of their own follow `*`, which speaks for them; closed at / is reported by robots()
        agents = [a for a in SEARCH_BOTS if has_group(g, a)] + ["*"]
        for u in locs:
            lu, r = urlsplit(u), url_route(u)
            listed.add(r)
            pg = self.pages.get(self.by_route.get(r))
            other = origin and (lu.scheme, lu.netloc) != origin
            if other:
                self.x("SEO-09", "sitemap", "lists %s, but the canonical URLs are on %s://%s" % (u, origin[0], origin[1]), "origin" + u)
            path = (lu.path or "/") + ("?" + lu.query if lu.query else "")
            stops = [a for a in agents if a not in self.closed and not can_fetch(g, a, path)]
            if stops:
                self.x("SEO-09", "sitemap", "lists %s, which robots.txt blocks for %s" % (r, ", ".join(stops)), "blocked" + r)
            if pg is None:
                self.x("SEO-09", "sitemap", "lists %s, which is not a page in the build" % r, r)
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
            if url_route(lu.path) not in self.by_route and not os.path.exists(os.path.join(self.base, lu.path.lstrip("/"))):
                self.x("SEO-12", "llms.txt", "links to %s, which is not in the build" % u, u)


NOT_ASSESSED = ["HTTP status, redirects and X-Robots-Tag headers (need the live site: flowkit seo-live <url>)",
                "indexing and AI citations (Search Console, Bing Webmaster Tools)"]


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    if not os.path.isdir(root):
        print("x seo-scan: no such directory: %s" % root)
        return 2
    dirs = build_dirs(root)
    if not dirs:
        why = (" (public/ holds static assets here: package.json and no Hugo or Gatsby config)"
               if os.path.isdir(os.path.join(root, "public")) else "")
        print("-- seo-scan: not run: no built HTML in %s (%s)%s; build the site first, the scan never reads templates"
              % (root, ", ".join(BUILD_DIRS), why))
        return 2
    base = dirs[0][1]
    ignore_path, ignore = ignore_file(root)
    s = Scan(base, dirs[0][2], ignore)
    stamp = lambda t: time.strftime("%Y-%m-%d %H:%M", time.localtime(t))
    if len(dirs) > 1:
        s.notes.append("%d build dirs: scanned %s (newest HTML %s), ignored %s" % (len(dirs), base, stamp(dirs[0][0]),
                       ", ".join("%s (%s)" % (p, stamp(t)) for t, p, _ in dirs[1:])))
    s.load()
    s.per_page()
    s.robots_sitemap()
    s.llms()
    vitals(root, s)
    kinds = Counter(p.kind for p in s.pages.values())
    if kinds["page"] == 1 and any(p.kind == "page" and p.shell for p in s.pages.values()):
        s.gaps.append("SEO-13 routes of this single-page app: one HTML answers every path; list the router's"
                      " routes and check each one live (SKILL.md Step 2)")
    print("-- seo-scan (%s, %d page(s), %d redirect stub(s) and %d error page(s) skipped)"
          % (base, len(s.pages), kinds["stub"], kinds["error"]))
    return s.emit("seo-scan", ignore_path, NOT_ASSESSED)

if __name__ == "__main__":
    sys.exit(run(main, "seo-scan"))
