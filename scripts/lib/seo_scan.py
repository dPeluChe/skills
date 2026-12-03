"""seo-scan: search and AI-search hygiene of a built static site, offline, stdlib only.

Run by scripts/lib/seo-scan.sh as `python3 -I seo_scan.py <repo-or-build-dir>`.
Reads built HTML (dist/, out/, build/...), never source templates. Exit 0 clean, 1 findings, 2 not run.
"""
import hashlib
import json
import os
import re
import sys
import xml.etree.ElementTree as ET
from html.parser import HTMLParser
from urllib.parse import urlsplit

BUILD_DIRS = ["dist", "out", "build", "_site", ".vercel/output/static", "public"]
ERROR_PAGES = re.compile(r"(^|/)(404|500)(\.html|/index\.html)$")
SEARCH_BOTS = ["Googlebot", "Bingbot", "OAI-SearchBot", "Claude-SearchBot", "PerplexityBot", "Applebot"]
TRAINING_BOTS = ["GPTBot", "ClaudeBot", "Google-Extended", "Applebot-Extended", "CCBot"]
LANG = re.compile(r"^[a-z]{2,3}(-[A-Za-z]{2}|-[A-Za-z]{4}(-[A-Za-z]{2})?)?$")
NO_RICH = {"FAQPage", "HowTo"}
NEEDS_RATING = {"Product", "SoftwareApplication"}
SKIP_TEXT = {"script", "style", "template", "noscript", "svg"}
EMPTY_ROOT = re.compile(r'<div[^>]*\bid=["\'](root|__next|app|svelte)["\'][^>]*>\s*</div>', re.I)


class Page(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.lang = None
        self.titles, self.h1, self.canon, self.alts, self.ld, self.img_no_alt = [], 0, [], [], [], []
        self.meta, self.refresh, self.words, self.empty_root = {}, False, 0, False
        self._skip, self._in_title, self._ld, self._buf = 0, False, False, []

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
            self.words += len(re.findall(r"\w+", data))


def walk(base):
    for d, dirs, fs in os.walk(base):
        dirs[:] = [x for x in dirs if x not in ("node_modules", ".git")]
        yield d, fs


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
    def __init__(self, base):
        self.base, self.pages, self.found, self.notes, self.gaps = base, {}, [], [], []

    def x(self, rule, where, text, basis=None):
        h = hashlib.sha1(("%s|%s" % (where, basis or text)).encode()).hexdigest()[:6]
        self.found.append(("%s-%s" % (rule, h), where, text))

    def load(self):
        for d, fs in walk(self.base):
            for f in sorted(fs):
                if f.endswith(".html"):
                    p = os.path.join(d, f)
                    rel = os.path.relpath(p, self.base)
                    pg = Page()
                    with open(p, encoding="utf-8", errors="replace") as fh:
                        html = fh.read()
                    pg.feed(html)
                    pg.empty_root = bool(EMPTY_ROOT.search(html))
                    self.pages[rel] = pg

    def indexable(self, rel, pg):
        return not pg.refresh and not ERROR_PAGES.search("/" + rel) and "noindex" not in pg.meta.get("robots", "").lower()

    def per_page(self):
        titles, descs = {}, {}
        routes = {route(r) for r in self.pages}
        hosts = [urlsplit(c).netloc for p in self.pages.values() for c in p.canon[:1] if urlsplit(c).netloc]
        site = max(set(hosts), key=hosts.count) if hosts else ""
        for rel, pg in sorted(self.pages.items()):
            if pg.refresh or ERROR_PAGES.search("/" + rel):
                continue
            robots = pg.meta.get("robots", "").lower()
            if not pg.lang:
                self.x("SEO-05", rel, "<html> has no lang")
            elif not LANG.match(pg.lang):
                self.x("SEO-05", rel, "lang '%s' is not a BCP 47 code" % pg.lang)
            if not self.indexable(rel, pg):
                continue
            if re.search(r"nosnippet|max-snippet:\s*0\b", robots):
                self.x("SEO-01", rel, "robots '%s' removes the snippet and the AI Overviews input" % robots)
            t = pg.titles[0] if pg.titles else ""
            if not t:
                self.x("SEO-02", rel, "no <title>")
            else:
                titles.setdefault(t, []).append(rel)
            d = pg.meta.get("description", "").strip()
            if not d:
                self.x("SEO-03", rel, "no meta description")
            else:
                descs.setdefault(d, []).append(rel)
            if pg.h1 != 1:
                self.x("SEO-04", rel, "%d <h1> (one per page, saying what the page is about)" % pg.h1)
            if len(pg.canon) > 1:
                self.x("SEO-06", rel, "%d canonical links; one only" % len(pg.canon))
            elif not pg.canon:
                self.notes.append("SEO-06 %s: no canonical link" % rel)
            else:
                c = pg.canon[0]
                if not urlsplit(c).scheme:
                    self.x("SEO-06", rel, "canonical '%s' is relative; use the absolute https URL" % c)
                elif site and urlsplit(c).netloc != site:
                    self.notes.append("SEO-06 %s: canonical to another site (%s); the page leaves this site's results on purpose?"
                                      % (rel, urlsplit(c).netloc))
                elif url_route(c) not in routes:
                    self.x("SEO-06", rel, "canonical points to %s, which is not a page in the build" % url_route(c), url_route(c))
            self.hreflang(rel, pg, site)
            self.social(rel, pg)
            self.jsonld(rel, pg)
            if pg.img_no_alt:
                self.x("SEO-11", rel, "%d <img> without alt (alt=\"\" is fine for decoration): %s"
                       % (len(pg.img_no_alt), ", ".join(pg.img_no_alt[:3])), "img-alt")
            if pg.empty_root and pg.words < 50:
                self.x("SEO-13", rel, "%d words in the HTML and an empty app root: crawlers that do not run JS see nothing" % pg.words, "csr")
        for kind, seen, rule in (("title", titles, "SEO-02"), ("description", descs, "SEO-03")):
            for val, rels in seen.items():
                if len(rels) > 1:
                    self.x(rule, rels[0], "same %s on %d pages (%s): '%s'" % (kind, len(rels), ", ".join(rels[1:4]), val[:60]), "dup")

    def hreflang(self, rel, pg, site):
        if not pg.alts:
            return
        own = route(rel)
        for code, href in pg.alts:
            if code != "x-default" and not LANG.match(code):
                self.x("SEO-07", rel, "hreflang '%s' is not a language(-region) code" % code, code)
        local = {code: url_route(h) for code, h in pg.alts}
        if own not in local.values():
            self.x("SEO-07", rel, "hreflang set does not list this page itself", "self")
        hosts = {code: urlsplit(h).netloc for code, h in pg.alts}
        for code, r in local.items():
            target = None if site and hosts[code] not in ("", site) else next(
                (p for k, p in self.pages.items() if route(k) == r), None)
            if target is None:
                self.gaps.append("SEO-07 reciprocity for %s -> %s (not in this build)" % (rel, r))
            elif own not in {url_route(h) for _, h in target.alts}:
                self.x("SEO-07", rel, "%s (%s) does not link back with hreflang" % (r, code), r)

    def social(self, rel, pg):
        for k in ("og:title", "og:image"):
            if not pg.meta.get(k):
                self.x("SEO-10", rel, "no %s: links shared in chats and social show no card" % k, k)
        img = pg.meta.get("og:image", "")
        if img and not urlsplit(img).scheme:
            self.x("SEO-10", rel, "og:image '%s' is relative; scrapers need the absolute https URL" % img, "rel")
        elif img and "/api/" not in img and "?" not in img and urlsplit(img).path:
            f = os.path.join(self.base, urlsplit(img).path.lstrip("/"))
            if urlsplit(img).path.endswith((".png", ".jpg", ".jpeg", ".webp")) and not os.path.exists(f):
                self.gaps.append("SEO-10 og:image %s is not in the build (served elsewhere?)" % urlsplit(img).path)
        if img and not pg.meta.get("og:image:alt"):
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

    def robots_sitemap(self):
        rt = os.path.join(self.base, "robots.txt")
        sm_urls = []
        if not os.path.exists(rt):
            self.notes.append("SEO-09 no robots.txt (everything is crawlable; add one with a Sitemap: line)")
            text = ""
        else:
            text = open(rt, encoding="utf-8", errors="replace").read()
            groups, agents, rules = [], [], False
            for line in text.splitlines():
                line = line.split("#", 1)[0].strip()
                k, _, v = line.partition(":")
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
            for agents, blocked in groups:
                if blocked:
                    for a in agents:
                        if a == "*":
                            self.x("SEO-09", "robots.txt", "Disallow: / for every crawler (fine on staging only)", "all")
                        elif a.lower() in {b.lower() for b in SEARCH_BOTS}:
                            self.x("SEO-09", "robots.txt", "%s is blocked: the site cannot appear in its answers" % a, a)
                        elif a.lower() in {b.lower() for b in TRAINING_BOTS}:
                            self.notes.append("SEO-09 robots.txt blocks %s (training only; search visibility unaffected)" % a)
            sm_urls = re.findall(r"(?im)^sitemap:\s*(\S+)", text)
            if not sm_urls:
                self.notes.append("SEO-09 robots.txt has no Sitemap: line")
        files = [f for f in ("sitemap-index.xml", "sitemap.xml") if os.path.exists(os.path.join(self.base, f))]
        files += [urlsplit(u).path.lstrip("/") for u in sm_urls]
        locs, seen = [], set()
        while files:
            f = files.pop()
            if f in seen:
                continue
            seen.add(f)
            p = os.path.join(self.base, f)
            if not os.path.exists(p):
                continue
            try:
                tree = ET.parse(p).getroot()
            except ET.ParseError as e:
                self.x("SEO-09", f, "sitemap does not parse: %s" % e, "parse")
                continue
            for loc in tree.iter():
                if loc.tag.endswith("loc") and loc.text:
                    u = loc.text.strip()
                    (files if tree.tag.endswith("sitemapindex") else locs).append(
                        urlsplit(u).path.lstrip("/") if tree.tag.endswith("sitemapindex") else u)
        if not seen or not any(os.path.exists(os.path.join(self.base, f)) for f in seen):
            self.x("SEO-09", "sitemap", "no sitemap in the build", "missing")
            return
        by_route = {route(k): (k, v) for k, v in self.pages.items()}
        for u in locs:
            r = url_route(u)
            if r not in by_route:
                self.x("SEO-09", "sitemap", "lists %s, which is not a page in the build" % r, r)
            elif "noindex" in by_route[r][1].meta.get("robots", "").lower():
                self.x("SEO-01", by_route[r][0], "noindex page listed in the sitemap", "sitemap")
        listed = {url_route(u) for u in locs}
        for r, (k, pg) in sorted(by_route.items()):
            moved = pg.canon and url_route(pg.canon[0]) != r
            if self.indexable(k, pg) and r not in listed and not moved:
                self.notes.append("SEO-09 %s is indexable but not in the sitemap" % r)

    def llms(self):
        p = os.path.join(self.base, "llms.txt")
        if not os.path.exists(p):
            self.notes.append("SEO-12 no /llms.txt (optional: no search engine ranks with it; costs minutes on a landing)")
            return
        t = open(p, encoding="utf-8", errors="replace").read()
        if not re.match(r"﻿?\s*# \S", t):
            self.x("SEO-12", "llms.txt", "does not start with an H1 (the only required part of the format)", "h1")
        routes = {route(k) for k in self.pages}
        for u in re.findall(r"\]\(([^)\s]+)\)", t):
            path = urlsplit(u).path
            if not path or urlsplit(u).scheme:
                continue
            if url_route(path) not in routes and not os.path.exists(os.path.join(self.base, path.lstrip("/"))):
                self.x("SEO-12", "llms.txt", "links to %s, which is not in the build" % u, u)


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
    s = Scan(base)
    s.load()
    s.per_page()
    s.robots_sitemap()
    s.llms()
    errs = [r for r in s.pages if ERROR_PAGES.search("/" + r)]
    print("-- seo-scan (%s, %d page(s), %d redirect stub(s) and %d error page(s) skipped)"
          % (base, len(s.pages), sum(p.refresh for p in s.pages.values()), len(errs)))
    for fid, where, text in sorted(s.found, key=lambda f: (f[0][:6], f[1])):
        print("  x %-14s %s: %s" % (fid, where, text))
    for n in dict.fromkeys(s.notes):
        print("   note: %s" % n)
    for g in dict.fromkeys(s.gaps + ["HTTP status, redirects and X-Robots-Tag headers (need the live site)",
                                      "Core Web Vitals and Lighthouse (ui-review surfaces.md runs them)",
                                      "indexing and AI citations (Search Console, Bing Webmaster Tools)"]):
        print("   -- not assessed: %s" % g)
    if s.found:
        print("x seo-scan: %d finding(s)" % len(s.found))
        return 1
    print("ok seo-scan: no findings among what was assessed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
