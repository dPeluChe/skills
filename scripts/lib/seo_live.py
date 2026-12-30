"""seo-live: the bounded live checks of skills/seo-review/references/live.md (L-01..L-10), stdlib + curl.

Run by scripts/lib/seo-scan.sh as `python3 -I seo_live.py <url> [options] [--json]`. GET only, each request
capped in time and size, redirects followed by hand up to a hop cap. Exit 0 clean, 1 findings, 2 not run.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys
import time
from urllib.parse import urljoin, urlsplit

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seo_json  # noqa: E402
from seo_checks import CARD_MAX, Report, card_weight, ignore_file  # noqa: E402
from seo_parse import SEARCH_BOTS, SITEMAP_LINE, Page, as_list, image_urls, ld_nodes, noindex  # noqa: E402

TIMEOUT, MAX_HOPS, BUDGET, BODY_MAX = 10, 5, 180, CARD_MAX
TOO_BIG = "larger than the %d MB download cap" % (BODY_MAX // 2**20)
BROWSER = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
MISSING_PATH = "/seo-live-missing-page-check"
CHALLENGE = re.compile(r"cf-chl|challenge-platform|Just a moment\.\.\.|captcha-delivery|Attention Required", re.I)
WAF_CAVEAT = ("L-10 a WAF can refuse a spoofed user-agent from this machine while the real bot, verified by IP, passes:"
              " a refusal here is 'refused to this user-agent'; the zone's bot rules and logs confirm it (owner task)")



class NotRun(Exception):
    pass


def page(body):
    pg = Page()
    pg.feed(body)
    return pg


def indexable(headers, body):
    """(no noindex in X-Robots-Tag or meta robots, the parsed page)."""
    pg = page(body)
    return not (noindex(headers.get("x-robots-tag", "")) or noindex(pg.meta.get("robots", ""))), pg


def ld_hosts(raw):
    """(key, url) for url, @id, sameAs and logo in the entities of a JSON-LD block."""
    out = []
    for n in ld_nodes(raw):
        out += [("JSON-LD " + k, v) for k in ("url", "@id", "sameAs") for v in as_list(n.get(k, [])) if isinstance(v, str)]
        out += [("JSON-LD logo", v) for v in image_urls(n.get("logo"))]
    return out

class Live(Report):
    def __init__(self, url, opts, ignore):
        super().__init__(ignore)
        self.opts, self.deadline = opts, time.monotonic() + BUDGET
        self.base = url.rstrip("/")

    def get(self, url, ua=BROWSER):
        """One GET without following redirects: (status, {header: value}, body, error)."""
        u = urlsplit(url)
        if u.scheme not in ("http", "https") or not u.netloc:
            return None, {}, "", "refused: %s is not an http(s) URL" % url[:80]
        if time.monotonic() > self.deadline:
            return None, {}, "", "skipped, the %d s budget ran out" % BUDGET
        try:
            p = subprocess.run(["curl", "-sS", "--max-time", str(TIMEOUT), "--max-filesize", str(BODY_MAX), "--proto", "=http,https",
                                "--proto-redir", "=http,https", "-A", ua, "-D", "-", "-o", "-", "-w", "\n%{http_code}", "--", url],
                               capture_output=True, encoding="utf-8", errors="replace", timeout=TIMEOUT + 5)
        except subprocess.TimeoutExpired:
            return None, {}, "", "timed out"
        if p.returncode == 63:  # curl: --max-filesize exceeded
            return None, {}, "", TOO_BIG
        if p.returncode:
            return None, {}, "", (p.stderr.strip().splitlines() or ["curl exit %d" % p.returncode])[-1]
        out, _, code = p.stdout.rpartition("\n")
        head, _, body = out.replace("\r\n", "\n").partition("\n\n")
        heads = {}
        for line in head.splitlines()[1:]:
            k, _, v = line.partition(":")
            if v:
                heads[k.strip().lower()] = (heads.get(k.strip().lower(), "") + ", " + v.strip()).strip(", ")
        return int(code.strip() or 0), heads, body, None

    def chain(self, url, ua=BROWSER):
        """[(url, status)] following Location by hand, the last entry's headers and body, and an error."""
        hops = []
        while True:
            st, h, b, err = self.get(url, ua)
            hops.append((url, st))
            if err or st not in (301, 302, 303, 307, 308) or not h.get("location") or len(hops) > MAX_HOPS:
                return hops, h, b, err
            url = urljoin(url, h["location"])

    def redirects(self, entry):
        hops, _, _, err = self.chain(entry)
        if err:
            self.notes.append("L-01 %s: no answer (%s)" % (entry, err))
            return
        self.ran(entry, "L-01")
        final, codes = hops[-1][0], [st for _, st in hops[:-1]]
        fu, bu = urlsplit(final), urlsplit(self.base)
        if len(hops) > MAX_HOPS:
            self.x("L-01", entry, "more than %d redirects" % MAX_HOPS, "loop")
        elif not codes and (fu.scheme, fu.netloc) != (bu.scheme, bu.netloc):
            self.x("L-01", entry, "answers %s with no redirect to %s" % (hops[-1][1], self.base), "noredirect")
        elif (fu.scheme, fu.netloc) != (bu.scheme, bu.netloc):
            self.x("L-01", entry, "settles on %s, not on %s" % (final, self.base), "elsewhere")
        else:
            # HSTS asks for http to https on the same host before a change of host: that hop has to stay
            first, second = urlsplit(hops[0][0]), urlsplit(hops[1][0] if codes else final)
            upgrade = (first.scheme, second.scheme) == ("http", "https") \
                and fu.scheme == "https" and first.hostname == second.hostname != fu.hostname
            if len(codes) - upgrade > 1:
                self.x("L-01", entry, "%d hops to %s (%s); %s enough" % (
                    len(codes), final, " -> ".join(map(str, codes)), "two are" if upgrade else "one is"), "hops")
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
        """(headers, page) of the home page; NotRun when it does not answer 200."""
        hops, h, b, err = self.chain(self.base + "/")
        if err or hops[-1][1] != 200:
            raise NotRun("%s/ did not answer 200 (%s)" % (self.base, err or "status %s at %s" % (hops[-1][1], hops[-1][0])))
        if len(hops) > 1:
            fu = urlsplit(hops[-1][0])
            self.notes.append("L-01 %s/ redirects to %s: the checks ran on %s://%s" % (self.base, hops[-1][0], fu.scheme, fu.netloc))
            self.base = "%s://%s" % (fu.scheme, fu.netloc)
        return h, page(b)

    def status(self, pg):
        own = [urlsplit(urljoin(self.base + "/", a)) for a in pg.links]
        own = [x.path for x in own if x.netloc == urlsplit(self.base).netloc and x.path.strip("/")]
        inner = self.opts.page or (own[0] if own else None)
        if inner:
            hops, _, _, err = self.chain(self.base + inner)
            if err or hops[-1][1] != 200:
                self.x("L-02", inner, "inner page answers %s" % (err or hops[-1][1]), "inner")
            else:
                self.ran(inner, "L-02")
            other = inner.rstrip("/") if inner.endswith("/") else inner + "/"
            if hops and hops[0][1] == 200:
                st, _, _, oerr = self.get(self.base + other)
                if oerr:
                    self.gap("L-07 %s and %s (%s)" % (inner, other, oerr), "L-07")
                elif st == 200:
                    self.x("L-07", inner, "%s and %s both answer 200; one should 301/308 to the other" % (inner, other), "both")
                else:
                    self.ran(inner, "L-07")
        else:
            self.gap("L-02 and L-07 an inner page (none linked from the home page; pass --page /path)", "L-02", "L-07")
        st, _, _, err = self.get(self.base + MISSING_PATH)
        if st == 200:
            self.x("L-02", MISSING_PATH, "a path that does not exist answers 200 (soft 404, often the SPA fallback)", "soft404")
        elif err or st not in (404, 410):
            self.notes.append("L-02 %s answers %s (404 or 410 expected)" % (MISSING_PATH, err or st))
        if not err and st != 200:
            self.ran(MISSING_PATH, "L-02")

    def files(self):
        sitemaps = []
        for path, variant in (("/robots.txt", "*"), ("/llms.txt", "llms")):
            st, h, body, err = self.get(self.base + path)
            if st == 200 and "html" in h.get("content-type", ""):
                self.x("L-05", path, "answers 200 with %s, not text/plain (the app's HTML?)" % h["content-type"], path, variant)
            elif st == 200 and path == "/robots.txt":
                sitemaps = SITEMAP_LINE.findall(body)
            elif path == "/robots.txt":
                self.notes.append("L-05 /robots.txt answers %s" % (err or st))
            if not err:
                self.ran(path, "L-05")
        for sm in sitemaps[:3] or [self.base + "/sitemap.xml"]:
            st, h, _, err = self.get(sm)
            ct = h.get("content-type", "")
            if st == 200 and "xml" not in ct:
                self.x("L-05", sm, "sitemap answers 200 with %s, not XML" % (ct or "no content type"), "sitemap" + sm)
            elif st != 200:
                self.notes.append("L-05 sitemap %s answers %s" % (sm, err or st))
            if not err:
                self.ran(sm, "L-05")

    def robots_tags(self, h, pg):
        xr = h.get("x-robots-tag", "")
        if noindex(xr) or noindex(pg.meta.get("robots", "")):
            self.x("L-03", "/", "the production home carries noindex (%s)" % ("X-Robots-Tag: " + xr if xr else "meta robots"), "home", "noindex")
        else:
            self.ran("/", "L-03")
        for path in self.opts.noindex:
            hops, ph, b, err = self.chain(self.base + path)
            if err or hops[-1][1] != 200:
                self.notes.append("L-03 %s answers %s; nothing to index" % (path, err or hops[-1][1]))
            elif indexable(ph, b)[0]:
                self.x("L-03", path, "answers 200 with neither X-Robots-Tag nor meta robots noindex", path)
            if not err:
                self.ran(path, "L-03")
        if not self.opts.noindex:
            self.gap("L-03 a path that should carry noindex (pass --noindex /path)", "L-03")
        if urlsplit(self.base).scheme != "https":
            self.gap("L-06 HSTS (the canonical URL is not https)", "L-06")
        elif not h.get("strict-transport-security"):
            self.x("L-06", "/", "no Strict-Transport-Security header on the canonical https host", "hsts")
        else:
            self.ran("/", "L-06")

    def other_hosts(self):
        for u in self.opts.also:
            st, h, b, err = self.get(u)
            if err:
                self.notes.append("L-04 %s: no answer (%s)" % (u, err))
                continue
            if st == 200 and indexable(h, b)[0]:
                self.x("L-04", u, "serves the site with 200, no noindex and no redirect to %s" % self.base, u)
            else:
                self.ran(u, "L-04")
        if not self.opts.also:
            self.gap("L-04 other hosts (staging, previews, old domains: pass --also <url>)", "L-04")

    def check_image(self, k, u, basis, variant="*", want="image/"):
        """(headers, content type) when u answers 200 with `want` in its type (None: any), else None after a finding."""
        hops, h, _, err = self.chain(urljoin(self.base + "/", u.split(",")[0].strip()))
        ct = h.get("content-type", "")
        if err == TOO_BIG:
            self.x("L-08", k, "%s weighs over 5 MB; X drops cards over 5 MB" % u, k + "weight", variant)
            return None
        if err or hops[-1][1] != 200 or (want and want not in ct):
            self.x("L-08", k, "%s answers %s%s" % (u, err or hops[-1][1], ", " + ct if ct else ""), basis, variant)
            return None
        self.ran(k, "L-08")
        return h, ct

    def images(self, pg):
        imgs = [(k, pg.meta[k]) for k in ("og:image", "twitter:image") if pg.meta.get(k)]
        for k, u in dict(imgs).items():
            got = self.check_image(k, u, k)
            if not got:
                continue
            h, ct = got
            kind, why = card_weight(int(h["content-length"]) if h.get("content-length", "").isdigit() else 0)
            if kind:
                self.notes.append("L-08 %s: %s %s" % (k, u, why))
            if "svg" in ct:
                self.notes.append("L-08 %s: %s is SVG; Facebook, X and LinkedIn do not draw SVG cards" % (k, u))
        if not imgs:
            self.notes.append("L-08 no og:image on the home page (seo-scan SEO-10)")

    def icons(self, pg):
        declared = list(dict.fromkeys(pg.icons))[:6]
        if not any(k == "icon" for k, _ in declared):
            declared.append(("/favicon.ico", "/favicon.ico"))
        for k, h in declared:
            path = urlsplit(h)
            if path.scheme == "data":
                continue
            # .ico gets a status-only check: servers label it with several types. A manifest that is
            # the SPA fallback answers 200 text/html, so it must say json.
            want = "json" if k == "manifest" else None if path.path.lower().endswith(".ico") else "image/"
            self.check_image(k, h, "favicon" if k == h else "favicon" + k + h, "favicon", want)

    def one_host(self, pg):
        bu = urlsplit(self.base)
        bare = bu.netloc.removeprefix("www.")
        found = [("canonical", c) for c in pg.canon] + [("hreflang", href) for _, href in pg.alts]
        for raw in pg.ld:
            try:
                found += ld_hosts(raw)
            except (ValueError, RecursionError):
                self.notes.append("L-09 a JSON-LD block does not parse (seo-scan SEO-08)")
        for k, u in found:
            self.ran(k, "L-09")
            su = urlsplit(urljoin(self.base + "/", u))
            if su.netloc.removeprefix("www.") == bare and (su.netloc, su.scheme) != (bu.netloc, bu.scheme):
                self.x("L-09", k, "%s uses %s://%s; the site settles on %s://%s" % (u, su.scheme, su.netloc, bu.scheme, bu.netloc), k + u)

    def bots(self):
        for bot in SEARCH_BOTS:
            st, _, b, err = self.get(self.base + "/", "Mozilla/5.0 (compatible; %s)" % bot)
            challenge = bool(CHALLENGE.search(b[:20000]))
            if err:
                self.gap("L-10 %s (%s)" % (bot, err), "L-10")
                continue
            if st in (403, 429, 503) or challenge:
                self.x("L-10", bot, "refused to this user-agent (%s%s) where the browser gets 200"
                       % (st, ", challenge page" if challenge else ""), bot)
            else:
                self.ran(bot, "L-10")
        self.notes.append(WAF_CAVEAT)

def main():
    ap = argparse.ArgumentParser(prog="flowkit seo-live", description="live checks L-01..L-10 of seo-review's live.md")
    ap.add_argument("url", help="the canonical URL the site means to use")
    ap.add_argument("--page", help="an inner page path for L-02 and L-07 (default: the first one the home links)")
    ap.add_argument("--noindex", action="append", default=[], help="a path that should carry noindex (L-03)")
    ap.add_argument("--also", action="append", default=[], help="another host serving the build: staging, preview, old domain (L-04)")
    ap.add_argument("--from", dest="redirect_from", action="append", default=[], help="an extra URL that should redirect to the canonical one (L-01)")
    ap.add_argument("--json", action="store_true", help="one JSON document on stdout (references/json.md); text lines go to stderr")
    opts = ap.parse_args()
    seo_json.JSON = opts.json
    opts.page = opts.page and "/" + opts.page.lstrip("/")
    opts.noindex = ["/" + p.lstrip("/") for p in opts.noindex]
    u = urlsplit(opts.url)
    if u.scheme not in ("http", "https") or not u.netloc:
        return seo_json.not_run("seo-live", opts.url, "-- seo-live: not run: '%s' is not an http(s) URL" % opts.url)
    if not shutil.which("curl"):
        return seo_json.not_run("seo-live", opts.url, "-- seo-live: not run: needs curl")
    ignore_path, ignore = ignore_file(".")
    lv = Live("%s://%s" % (u.scheme, u.netloc), opts, ignore)
    try:
        h, pg = lv.home()
    except NotRun as e:
        return seo_json.not_run("seo-live", lv.base, "-- seo-live: not run: %s" % e)
    seo_json.say("-- seo-live (%s, GET only, %d s per request, at most %d redirects, %d s in all)" % (lv.base, TIMEOUT, MAX_HOPS, BUDGET))
    for entry in lv.variants():
        lv.redirects(entry)
    lv.status(pg)
    lv.files()
    lv.robots_tags(h, pg)
    lv.other_hosts()
    lv.images(pg)
    lv.icons(pg)
    lv.one_host(pg)
    lv.bots()
    return lv.emit("seo-live", ignore_path, ["indexing and AI citations (Search Console, Bing Webmaster Tools)"], lv.base)

if __name__ == "__main__":
    sys.exit(seo_json.run(main, "seo-live"))
