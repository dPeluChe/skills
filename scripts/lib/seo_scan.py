"""seo-scan: search and AI-search hygiene of a built static site, offline, stdlib only.

Run by scripts/lib/seo-scan.sh as `python3 -I seo_scan.py <repo-or-build-dir>`.
Reads built HTML (dist/, out/, build/...), never source templates. Exit 0 clean, 1 findings, 2 not run.
"""
import zlib
import json
import os
import re
import sys
import xml.etree.ElementTree as ET
from collections import Counter
from html.parser import HTMLParser
from urllib.parse import urlsplit

BUILD_DIRS = ["dist", "out", "build", "_site", ".vercel/output/static", "public"]
ERROR_PAGES = re.compile(r"(^|/)(404|500)(\.html|/index\.html)$")
# the crawler table in skills/seo-review/references/aeo.md
SEARCH_BOTS = {b.lower() for b in ("Googlebot", "Bingbot", "OAI-SearchBot", "Claude-SearchBot", "PerplexityBot", "Applebot")}
TRAINING_BOTS = {b.lower() for b in ("GPTBot", "ClaudeBot", "Google-Extended", "Applebot-Extended", "CCBot")}
LANG = re.compile(r"^[a-z]{2,3}(-[A-Za-z]{2}|-[A-Za-z]{4}(-[A-Za-z]{2})?)?$")
NO_RICH = {"FAQPage", "HowTo"}
NEEDS_RATING = {"Product", "SoftwareApplication"}
SKIP_TEXT = {"script", "style", "template", "noscript", "svg"}
WORD = re.compile(r"\w+")
EMPTY_ROOT = re.compile(r'<div[^>]*\bid=["\'](root|__next|app|svelte)["\'][^>]*>\s*</div>', re.I)


class Page(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.lang = None
        self.titles, self.h1, self.canon, self.alts, self.ld, self.img_no_alt = [], 0, [], [], [], []
        self.meta, self.refresh, self.words, self.empty_root = {}, False, 0, False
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
                if key in ("robots", "googlebot") and key in self.meta:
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


def walk(base):
    for d, dirs, fs in os.walk(base):
        dirs[:] = [x for x in dirs if x not in ("node_modules", ".git")]
        yield d, fs


def read(p, limit=2_000_000):
    try:
        if os.path.getsize(p) > limit:
            return ""
        with open(p, encoding="utf-8", errors="replace") as fh:
            return fh.read()
    except OSError:
        return ""


def build_dir(root):
    for d in BUILD_DIRS:
        p = os.path.join(root, d)
        if os.path.isdir(p) and any(f.endswith(".html") for _, fs in walk(p) for f in fs):
            return p
    # a root index.html next to package.json is a Vite source template, not a build
    if not os.path.exists(os.path.join(root, "package.json")) and any(f.endswith(".html") for f in os.listdir(root)):
        return root
    return None


def route(rel):
    r = "/" + rel.replace(os.sep, "/")
    r = re.sub(r"(^|/)index\.html$", r"\1", r)
    r = re.sub(r"\.html$", "", r)
    return r.rstrip("/") or "/"


def url_route(u):
    return (urlsplit(u).path.rstrip("/") or "/") if u else ""


def ld_nodes(raw):
    data = json.loads(raw)
    stack = data if isinstance(data, list) else [data]
    out = []
    while stack:
        n = stack.pop()
        if isinstance(n, dict):
            out.append(n)
            stack.extend(n.get("@graph", []))
    return out


def types(node):
    t = node.get("@type", [])
    return set(t if isinstance(t, list) else [t])


class Scan:
    def __init__(self, base, ignore=""):
        self.base, self.pages, self.by_route = base, {}, {}
        self.found, self.notes, self.gaps, self.keys, self.ignore, self.ignored = [], [], [], Counter(), ignore, 0

    def x(self, rule, where, text, basis):
        # same contract as ui-scan: hash of place + whitespace-free basis, ordinal for repeats
        key = "%s|%s" % (where, re.sub(r"\s+", "", basis))
        self.keys[(rule, key)] += 1
        n = self.keys[(rule, key)]
        fid = "%s-%06x" % (rule, zlib.crc32((key if n == 1 else "%s|%d" % (key, n)).encode()) % 16777216)
        if fid in self.ignore:
            self.ignored += 1
        else:
            self.found.append((fid, where, text))

    def load(self):
        for d, fs in walk(self.base):
            for f in sorted(fs):
                if not f.endswith(".html"):
                    continue
                rel = os.path.relpath(os.path.join(d, f), self.base)
                html = read(os.path.join(d, f))
                pg = Page()
                pg.feed(html)
                pg.empty_root = bool(EMPTY_ROOT.search(html))
                pg.route = route(rel)
                pg.alt_routes = {url_route(h) for _, h in pg.alts}
                pg.robots = ", ".join(v for v in (pg.meta.get("robots"), pg.meta.get("googlebot")) if v).lower()
                pg.kind = ("stub" if pg.refresh else "error" if ERROR_PAGES.search("/" + rel)
                           else "noindex" if "noindex" in pg.robots else "page")
                self.pages[rel] = pg
                self.by_route[pg.route] = rel

    def per_page(self):
        titles, descs = {}, {}
        hosts = Counter(urlsplit(p.canon[0]).netloc for p in self.pages.values() if p.canon)
        hosts.pop("", None)
        site = hosts.most_common(1)[0][0] if hosts else ""
        for rel, pg in sorted(self.pages.items()):
            if pg.kind in ("stub", "error"):
                continue
            if not pg.lang:
                self.x("SEO-05", rel, "<html> has no lang", "nolang")
            elif not LANG.match(pg.lang):
                self.x("SEO-05", rel, "lang '%s' is not a BCP 47 code" % pg.lang, pg.lang)
            if pg.kind != "page":
                continue
            if re.search(r"nosnippet|max-snippet:\s*0\b", pg.robots):
                self.x("SEO-01", rel, "robots '%s' removes the snippet and the AI Overviews input" % pg.robots, "snippet")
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
            shell = pg.empty_root and pg.words < 50
            if shell:
                self.x("SEO-13", rel, "%d words in the HTML and an empty app root: crawlers that do not run JS see nothing" % pg.words, "csr")
                if pg.h1 != 1:
                    self.notes.append("SEO-04 %s: %d <h1>, a consequence of SEO-13 (the JS shell renders it)" % (rel, pg.h1))
            elif pg.h1 != 1:
                self.x("SEO-04", rel, "%d <h1> (one per page, saying what the page is about)" % pg.h1,
                       "none" if pg.h1 == 0 else "many")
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
            self.x("SEO-06", rel, "canonical points to %s, which is not a page in the build" % cr, cr)

    def hreflang(self, rel, pg, site):
        if not pg.alts:
            return
        if pg.route not in pg.alt_routes:
            self.x("SEO-07", rel, "hreflang set does not list this page itself", "self")
        for code, href in pg.alts:
            if code != "x-default" and not LANG.match(code):
                self.x("SEO-07", rel, "hreflang '%s' is not a language(-region) code" % code, code)
            r, host = url_route(href), urlsplit(href).netloc
            target = None if site and host not in ("", site) else self.pages.get(self.by_route.get(r))
            if target is None:
                self.gaps.append("SEO-07 reciprocity for %s -> %s (not in this build)" % (rel, r))
            elif pg.route not in target.alt_routes:
                self.x("SEO-07", rel, "%s (%s) does not link back with hreflang" % (r, code), r)

    def social(self, rel, pg):
        for k in ("og:title", "og:image"):
            if not pg.meta.get(k):
                self.x("SEO-10", rel, "no %s: links shared in chats and social show no card" % k, k)
        img = pg.meta.get("og:image", "")
        if not img:
            return
        iu = urlsplit(img)
        if not iu.scheme:
            self.x("SEO-10", rel, "og:image '%s' is relative; scrapers need the absolute https URL" % img, "rel")
        elif "/api/" not in img and not iu.query and iu.path.endswith((".png", ".jpg", ".jpeg", ".webp")) \
                and not os.path.exists(os.path.join(self.base, iu.path.lstrip("/"))):
            self.gaps.append("SEO-10 og:image %s is not in the build (served elsewhere?)" % iu.path)
        if not pg.meta.get("og:image:alt"):
            self.notes.append("SEO-10 %s: og:image has no og:image:alt" % rel)

    def jsonld(self, rel, pg):
        for raw in pg.ld:
            try:
                nodes = ld_nodes(raw)
            except ValueError as e:
                self.x("SEO-08", rel, "JSON-LD does not parse: %s" % e, "parse")
                continue
            for n in nodes:
                ts = types(n)
                if "@context" in n and "schema.org" not in str(n["@context"]):
                    self.x("SEO-08", rel, "JSON-LD @context is not schema.org", "ctx")
                if ts & NO_RICH:
                    self.notes.append("SEO-08 %s: %s markup has no Search benefit since 2023/2026 (harmless)" % (rel, "/".join(ts & NO_RICH)))
                if ts & NEEDS_RATING and not (n.get("aggregateRating") or n.get("review")):
                    self.notes.append("SEO-08 %s: %s without a real rating or review is not rich-result eligible; never invent one"
                                      % (rel, "/".join(ts & NEEDS_RATING)))
                if "BreadcrumbList" in ts and len(n.get("itemListElement", [])) < 2:
                    self.x("SEO-08", rel, "BreadcrumbList needs at least 2 items", "crumbs")
                if "WebSite" in ts and not (n.get("name") and n.get("url")):
                    self.x("SEO-08", rel, "WebSite needs name and url (it sets the site name in results)", "website")

    def robots(self):
        """Blocked groups per RFC 9309; returns the Sitemap: URLs."""
        p = os.path.join(self.base, "robots.txt")
        if not os.path.exists(p):
            self.notes.append("SEO-09 no robots.txt (everything is crawlable; add one with a Sitemap: line)")
            return []
        text = read(p)
        groups, agents, rules = [], [], False
        for line in text.splitlines():
            k, _, v = line.split("#", 1)[0].strip().partition(":")
            k, v = k.strip().lower(), v.strip()
            if k == "user-agent":
                if rules:
                    agents, rules = [], False
                if not agents:
                    groups.append([agents, False])
                agents.append(v)
            elif k in ("allow", "disallow") and agents:
                rules = True
                if k == "disallow" and v == "/":
                    groups[-1][1] = True
        for a in (a for agents, blocked in groups if blocked for a in agents):
            if a == "*":
                self.x("SEO-09", "robots.txt", "Disallow: / for every crawler (fine on staging only)", "all")
            elif a.lower() in SEARCH_BOTS:
                self.x("SEO-09", "robots.txt", "%s is blocked: the site cannot appear in its answers" % a, a)
            elif a.lower() in TRAINING_BOTS:
                self.notes.append("SEO-09 robots.txt blocks %s (training only; search visibility unaffected)" % a)
        sm = re.findall(r"(?im)^sitemap:\s*(\S+)", text)
        if not sm:
            self.notes.append("SEO-09 robots.txt has no Sitemap: line")
        return sm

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
                self.x("SEO-09", f, "sitemap does not parse: %s" % e, "parse")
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
        sm = self.robots()
        files = [f for f in ("sitemap-index.xml", "sitemap.xml") if os.path.exists(os.path.join(self.base, f))]
        locs = self.sitemap_locs(files + [urlsplit(u).path.lstrip("/") for u in sm])
        if locs is None:
            self.x("SEO-09", "sitemap", "no sitemap in the build", "missing")
            return
        listed = set()
        for u in locs:
            r = url_route(u)
            listed.add(r)
            rel = self.by_route.get(r)
            if rel is None:
                self.x("SEO-09", "sitemap", "lists %s, which is not a page in the build" % r, r)
            elif self.pages[rel].kind == "noindex":
                self.x("SEO-01", rel, "noindex page listed in the sitemap", "sitemap")
        for r, rel in sorted(self.by_route.items()):
            pg = self.pages[rel]
            moved = pg.canon and url_route(pg.canon[0]) != r
            if pg.kind == "page" and r not in listed and not moved:
                self.notes.append("SEO-09 %s is indexable but not in the sitemap" % r)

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


NOT_ASSESSED = ["HTTP status, redirects and X-Robots-Tag headers (need the live site)",
                "Core Web Vitals and Lighthouse (ui-review surfaces.md runs them)",
                "indexing and AI citations (Search Console, Bing Webmaster Tools)"]


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    if not os.path.isdir(root):
        print("x seo-scan: no such directory: %s" % root)
        return 2
    base = build_dir(root)
    if not base:
        print("-- seo-scan: not run: no built HTML in %s (%s); build the site first, the scan never reads templates"
              % (root, ", ".join(BUILD_DIRS)))
        return 2
    ignore_path = os.path.join(root, ".seo-review", "ignore.md")
    s = Scan(base, read(ignore_path) if os.path.exists(ignore_path) else "")
    s.load()
    s.per_page()
    s.robots_sitemap()
    s.llms()
    kinds = Counter(p.kind for p in s.pages.values())
    if kinds["page"] == 1 and any(p.empty_root for p in s.pages.values()):
        s.gaps.append("SEO-13 routes of this single-page app: one HTML answers every path; list the router's"
                      " routes and check each one live (SKILL.md Step 2)")
    print("-- seo-scan (%s, %d page(s), %d redirect stub(s) and %d error page(s) skipped)"
          % (base, len(s.pages), kinds["stub"], kinds["error"]))
    for fid, where, text in sorted(s.found, key=lambda f: (f[0][:6], f[1])):
        print("  x %-14s %s: %s" % (fid, where, text))
    for n in dict.fromkeys(s.notes):
        print("   note: %s" % n)
    for g in dict.fromkeys(s.gaps + NOT_ASSESSED):
        print("   -- not assessed: %s" % g)
    if s.ignored:
        print("   ignored: %d finding(s) listed in %s" % (s.ignored, ignore_path))
    if s.found:
        print("x seo-scan: %d finding(s)" % len(s.found))
        return 1
    print("ok seo-scan: no findings among what was assessed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
