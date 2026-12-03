"""seo-live: the bounded live checks of skills/seo-review/references/live.md (L-01..L-10), stdlib + curl.

Run by scripts/lib/seo-scan.sh as `python3 -I seo_live.py <url> [options]`. GET only, each request
capped in time and size, redirects followed by hand up to a hop cap. Exit 0 clean, 1 findings, 2 not run.
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from html.parser import HTMLParser
from urllib.parse import urljoin, urlsplit

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fsutil import read, run  # noqa: E402
from seo_checks import Report, ignore_file  # noqa: E402
from seo_scan import SEARCH_BOTS, noindex  # noqa: E402

TIMEOUT, MAX_HOPS, BUDGET, BODY_MAX = 10, 5, 180, 5_000_000
BROWSER = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
MISSING_PATH = "/seo-live-missing-page-check"
CHALLENGE = re.compile(r"cf-chl|challenge-platform|Just a moment\.\.\.|captcha-delivery|Attention Required", re.I)
WAF_CAVEAT = ("L-10 a WAF can refuse a spoofed user-agent from this machine while the real bot, verified by IP, passes:"
              " a refusal here is 'refused to this user-agent'; the zone's bot rules and logs confirm it (owner task)")


class Head(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.meta, self.urls, self.links, self.ld, self._ld, self._buf = {}, [], [], [], False, []

    def handle_starttag(self, tag, attrs):
        a = {k.lower(): (v or "") for k, v in attrs}
        rel = a.get("rel", "").lower().split()
        if tag == "meta":
            key = (a.get("name") or a.get("property") or "").lower()
            if key:
                self.meta[key] = (self.meta.get(key, "") + ", " + a.get("content", "")).strip(", ")
        elif tag == "link" and ("canonical" in rel or ("alternate" in rel and a.get("hreflang"))):
            self.urls.append(("canonical" if "canonical" in rel else "hreflang", a.get("href", "")))
        elif tag == "a" and a.get("href"):
            self.links.append(a["href"])
        elif tag == "script" and a.get("type", "").lower() == "application/ld+json":
            self._ld, self._buf = True, []

    def handle_endtag(self, tag):
        if tag == "script" and self._ld:
            self.ld.append("".join(self._buf))
            self._ld = False

    def handle_data(self, data):
        if self._ld:
            self._buf.append(data)


def ld_urls(raw):
    """(key, url) for url, @id, logo and sameAs anywhere in a JSON-LD block."""
    out, stack = [], [json.loads(raw)]
    while stack:
        n = stack.pop()
        if isinstance(n, list):
            stack.extend(n)
        elif isinstance(n, dict):
            for k, v in n.items():
                if k in ("url", "@id", "logo", "sameAs") and isinstance(v, str):
                    out.append(("JSON-LD " + k, v))
                elif isinstance(v, (dict, list)):
                    stack.append(v)
    return out


class Live(Report):
    def __init__(self, url, opts, ignore):
        super().__init__(ignore)
        self.opts, self.deadline, self.tmp = opts, time.monotonic() + BUDGET, tempfile.mkdtemp(prefix="seo-live.")
        self.base = url.rstrip("/")

    def get(self, url, ua=BROWSER, body=False):
        """One GET without following redirects: (status, {header: value}, body, error)."""
        if time.monotonic() > self.deadline:
            return None, {}, "", "skipped, the %d s budget ran out" % BUDGET
        hf, bf = os.path.join(self.tmp, "h"), os.path.join(self.tmp, "b")
        for f in (hf, bf):
            open(f, "w").close()
        p = subprocess.run(["curl", "-sS", "--max-time", str(TIMEOUT), "--max-filesize", str(BODY_MAX), "-A", ua,
                            "-D", hf, "-o", bf if body else os.devnull, "-w", "%{http_code}", url],
                           capture_output=True, text=True, timeout=TIMEOUT + 5)
        if p.returncode:
            return None, {}, "", (p.stderr.strip().splitlines() or ["curl exit %d" % p.returncode])[-1]
        heads = {}
        for line in read(hf).splitlines()[1:]:
            k, _, v = line.partition(":")
            if v:
                heads[k.strip().lower()] = (heads.get(k.strip().lower(), "") + ", " + v.strip()).strip(", ")
        return int(p.stdout.strip() or 0), heads, read(bf, BODY_MAX, truncate=True) if body else "", None

    def chain(self, url, ua=BROWSER, body=False):
        """[(url, status)] following Location by hand, the last entry's headers and body, and an error."""
        hops = []
        while True:
            st, h, b, err = self.get(url, ua, body)
            hops.append((url, st))
            if err or st not in (301, 302, 303, 307, 308) or not h.get("location") or len(hops) > MAX_HOPS:
                return hops, h, b, err
            url = urljoin(url, h["location"])

    def redirects(self, entry):
        hops, _, _, err = self.chain(entry)
        if err:
            self.notes.append("L-01 %s: no answer (%s)" % (entry, err))
            return
        final, codes = hops[-1][0], [st for _, st in hops[:-1]]
        fu, bu = urlsplit(final), urlsplit(self.base)
        if len(hops) > MAX_HOPS:
            self.x("L-01", entry, "more than %d redirects" % MAX_HOPS, "loop")
        elif not codes and (fu.scheme, fu.netloc) != (bu.scheme, bu.netloc):
            self.x("L-01", entry, "answers %s with no redirect to %s" % (hops[-1][1], self.base), "noredirect")
        elif (fu.scheme, fu.netloc) != (bu.scheme, bu.netloc):
            self.x("L-01", entry, "settles on %s, not on %s" % (final, self.base), "elsewhere")
        else:
            if len(codes) > 1:
                self.x("L-01", entry, "%d hops to %s (%s); one is enough" % (len(codes), final, " -> ".join(map(str, codes))), "hops")
            if set(codes) & {302, 307}:
                self.x("L-01", entry, "temporary redirect (%s) to the canonical host; use 301 or 308"
                       % "/".join(str(c) for c in codes if c in (302, 307)), "temp")

    def variants(self):
        u = urlsplit(self.base)
        host = u.hostname or ""
        alt = [] if re.match(r"^[\d.]+$|^localhost$", host) else [host[4:] if host.startswith("www.") else "www." + host]
        port = ":%d" % u.port if u.port else ""
        out = ["%s://%s%s/" % (s, h, port) for h in [host] + alt for s in ("http", "https")
               if not (s == "https" and u.scheme == "http") and "%s://%s%s" % (s, h, port) != self.base]
        return list(dict.fromkeys(self.opts.redirect_from + out))

    def home(self):
        hops, h, b, err = self.chain(self.base + "/", body=True)
        if err or hops[-1][1] != 200:
            return err or "status %s at %s" % (hops[-1][1], hops[-1][0])
        if len(hops) > 1:
            fu = urlsplit(hops[-1][0])
            self.notes.append("L-01 %s/ redirects to %s: the checks ran on %s://%s" % (self.base, hops[-1][0], fu.scheme, fu.netloc))
            self.base = "%s://%s" % (fu.scheme, fu.netloc)
        pg = Head()
        pg.feed(b)
        return h, pg

    def status(self, pg):
        own = [urlsplit(urljoin(self.base + "/", a)) for a in pg.links]
        own = [x.path for x in own if x.netloc == urlsplit(self.base).netloc and x.path.strip("/")]
        inner = self.opts.page or (own[0] if own else None)
        if inner:
            hops, _, _, err = self.chain(self.base + inner)
            if err or hops[-1][1] != 200:
                self.x("L-02", inner, "inner page answers %s" % (err or hops[-1][1]), "inner")
            other = inner.rstrip("/") if inner.endswith("/") else inner + "/"
            a, b = self.get(self.base + inner)[0], self.get(self.base + other)[0]
            if a == 200 and b == 200:
                self.x("L-07", inner, "%s and %s both answer 200; one should 301/308 to the other" % (inner, other), "both")
        else:
            self.gaps.append("L-02 and L-07 an inner page (none linked from the home page; pass --page /path)")
        st, _, _, err = self.get(self.base + MISSING_PATH)
        if st == 200:
            self.x("L-02", MISSING_PATH, "a path that does not exist answers 200 (soft 404, often the SPA fallback)", "soft404")
        elif err or st not in (404, 410):
            self.notes.append("L-02 %s answers %s (404 or 410 expected)" % (MISSING_PATH, err or st))

    def files(self):
        sitemaps = []
        for path, variant in (("/robots.txt", "*"), ("/llms.txt", "llms")):
            st, h, body, err = self.get(self.base + path, body=True)
            if st == 200 and "html" in h.get("content-type", ""):
                self.x("L-05", path, "answers 200 with %s, not text/plain (the app's HTML?)" % h["content-type"], path, variant)
            elif st == 200 and path == "/robots.txt":
                sitemaps = re.findall(r"(?im)^sitemap:\s*(\S+)", body)
            elif path == "/robots.txt":
                self.notes.append("L-05 /robots.txt answers %s" % (err or st))
        for sm in sitemaps[:3] or [self.base + "/sitemap.xml"]:
            st, h, _, err = self.get(sm)
            ct = h.get("content-type", "")
            if st == 200 and "xml" not in ct:
                self.x("L-05", sm, "sitemap answers 200 with %s, not XML" % (ct or "no content type"), "sitemap" + sm)
            elif st != 200:
                self.notes.append("L-05 sitemap %s answers %s" % (sm, err or st))

    def robots_tags(self, h, pg):
        xr = h.get("x-robots-tag", "")
        if noindex(xr) or noindex(pg.meta.get("robots", "")):
            self.x("L-03", "/", "the production home carries noindex (%s)" % ("X-Robots-Tag: " + xr if xr else "meta robots"), "home", "noindex")
        for path in self.opts.noindex:
            hops, ph, b, err = self.chain(self.base + path, body=True)
            if err or hops[-1][1] != 200:
                self.notes.append("L-03 %s answers %s; nothing to index" % (path, err or hops[-1][1]))
                continue
            p = Head()
            p.feed(b)
            if not (noindex(ph.get("x-robots-tag", "")) or noindex(p.meta.get("robots", ""))):
                self.x("L-03", path, "answers 200 with neither X-Robots-Tag nor meta robots noindex", path)
        if not self.opts.noindex:
            self.gaps.append("L-03 a path that should carry noindex (pass --noindex /path)")
        if urlsplit(self.base).scheme != "https":
            self.gaps.append("L-06 HSTS (the canonical URL is not https)")
        elif not h.get("strict-transport-security"):
            self.x("L-06", "/", "no Strict-Transport-Security header on the canonical https host", "hsts")

    def other_hosts(self):
        for u in self.opts.also:
            st, h, b, err = self.get(u, body=True)
            p = Head()
            p.feed(b)
            if err:
                self.notes.append("L-04 %s: no answer (%s)" % (u, err))
            elif st == 200 and not (noindex(h.get("x-robots-tag", "")) or noindex(p.meta.get("robots", ""))):
                self.x("L-04", u, "serves the site with 200, no noindex and no redirect to %s" % self.base, u)
        if not self.opts.also:
            self.gaps.append("L-04 other hosts (staging, previews, old domains: pass --also <url>)")

    def images(self, pg):
        imgs = [(k, pg.meta[k]) for k in ("og:image", "twitter:image") if pg.meta.get(k)]
        for k, u in dict(imgs).items():
            hops, h, _, err = self.chain(urljoin(self.base + "/", u.split(",")[0].strip()))
            ct = h.get("content-type", "")
            if err or hops[-1][1] != 200 or not ct.startswith("image/"):
                self.x("L-08", k, "%s answers %s%s" % (u, err or hops[-1][1], ", " + ct if ct else ""), k)
        if not imgs:
            self.notes.append("L-08 no og:image on the home page (seo-scan SEO-10)")
        hops, _, _, err = self.chain(self.base + "/favicon.ico")
        if err or hops[-1][1] != 200:
            self.x("L-08", "/favicon.ico", "answers %s" % (err or hops[-1][1]), "favicon", "favicon")

    def one_host(self, pg):
        bu = urlsplit(self.base)
        bare = bu.netloc.removeprefix("www.")
        found = list(pg.urls)
        for raw in pg.ld:
            try:
                found += ld_urls(raw)
            except ValueError:
                self.notes.append("L-09 a JSON-LD block does not parse (seo-scan SEO-08)")
        for k, u in found:
            su = urlsplit(urljoin(self.base + "/", u))
            if su.netloc.removeprefix("www.") == bare and (su.netloc, su.scheme) != (bu.netloc, bu.scheme):
                self.x("L-09", k, "%s uses %s://%s; the site settles on %s://%s" % (u, su.scheme, su.netloc, bu.scheme, bu.netloc), k + u)

    def bots(self, base_status):
        for bot in SEARCH_BOTS:
            st, _, b, err = self.get(self.base + "/", "Mozilla/5.0 (compatible; %s)" % bot, body=True)
            if err:
                self.gaps.append("L-10 %s (%s)" % (bot, err))
            elif base_status == 200 and (st in (403, 429, 503) or CHALLENGE.search(b[:20000])):
                self.x("L-10", bot, "refused to this user-agent (%s%s) where the browser gets 200"
                       % (st, ", challenge page" if CHALLENGE.search(b[:20000]) else ""), bot)
        self.notes.append(WAF_CAVEAT)


def main():
    ap = argparse.ArgumentParser(prog="flowkit seo-live", description="live checks L-01..L-10 of seo-review's live.md")
    ap.add_argument("url", help="the canonical URL the site means to use")
    ap.add_argument("--page", help="an inner page path for L-02 and L-07 (default: the first one the home links)")
    ap.add_argument("--noindex", action="append", default=[], help="a path that should carry noindex (L-03)")
    ap.add_argument("--also", action="append", default=[], help="another host serving the build: staging, preview, old domain (L-04)")
    ap.add_argument("--from", dest="redirect_from", action="append", default=[], help="an extra URL that should redirect to the canonical one (L-01)")
    opts = ap.parse_args()
    u = urlsplit(opts.url)
    if u.scheme not in ("http", "https") or not u.netloc:
        print("-- seo-live: not run: '%s' is not an http(s) URL" % opts.url)
        return 2
    if not shutil.which("curl"):
        print("-- seo-live: not run: needs curl")
        return 2
    ignore_path, ignore = ignore_file(".")
    lv = Live("%s://%s" % (u.scheme, u.netloc), opts, ignore)
    try:
        got = lv.home()
        if isinstance(got, str):
            print("-- seo-live: not run: %s/ did not answer 200 (%s)" % (lv.base, got))
            return 2
        h, pg = got
        print("-- seo-live (%s, GET only, %d s per request, at most %d redirects, %d s in all)" % (lv.base, TIMEOUT, MAX_HOPS, BUDGET))
        for entry in lv.variants():
            lv.redirects(entry)
        lv.status(pg)
        lv.files()
        lv.robots_tags(h, pg)
        lv.other_hosts()
        lv.images(pg)
        lv.one_host(pg)
        lv.bots(200)
        return lv.emit("seo-live", ignore_path, ["indexing and AI citations (Search Console, Bing Webmaster Tools)"])
    finally:
        shutil.rmtree(lv.tmp, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(run(main, "seo-live"))
