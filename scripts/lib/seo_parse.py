"""seo_parse: the parsing seo-scan and seo-live share: pages, robots.txt (RFC 9309), JSON-LD (stdlib only)."""
import json
import re
from collections import Counter
from html.parser import HTMLParser
from urllib.parse import urlsplit

SKIP_TEXT = {"script", "style", "template", "noscript", "svg"}
# the crawler table in skills/seo-review/references/aeo.md
SEARCH_BOTS = ("Googlebot", "Bingbot", "OAI-SearchBot", "Claude-SearchBot", "PerplexityBot", "Applebot")
TRAINING_BOTS = ("GPTBot", "ClaudeBot", "Google-Extended", "Applebot-Extended", "CCBot")
SITEMAP_LINE = re.compile(r"(?im)^sitemap:\s*(\S+)")
WORD = re.compile(r"\w+")
# RFC 5646 langtag syntax (grandfathered irregular tags aside), case-insensitive
BCP47 = re.compile(r"^(?:x(?:-[a-z0-9]{1,8})+|(?:[a-z]{2,3}(?:-[a-z]{3}){0,3}|[a-z]{4,8})(?:-[a-z]{4})?(?:-(?:[a-z]{2}|\d{3}))?"
                   r"(?:-(?:[a-z0-9]{5,8}|\d[a-z0-9]{3}))*(?:-[0-9a-wyz](?:-[a-z0-9]{2,8})+)*(?:-x(?:-[a-z0-9]{1,8})+)?)$", re.I)
GOOGLE_HREFLANG = re.compile(r"^[a-z]{2,3}(-[a-z]{4})?(-[a-z]{2})?$", re.I)
# skills/seo-review/references/aeo.md § Bing
BING_AI = (("ai-training:disallow", "no training on the page (the owner's choice; regular Bing results unchanged)"),
           ("ai-grounding:disallow", "the page does not inform Bing and Copilot generated answers (the Bing analog of nosnippet for AI;"
            " regular Bing results unchanged)"),
           ("ai-grounding:disallowextended", "grounding only in Microsoft's own AI experiences, not third-party grounding services"))


class Page(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.lang = None
        self.h1_text, self._in_h1 = "", False
        self.titles, self.h1, self.canon, self.alts, self.ld, self.img_no_alt, self.links = [], 0, [], [], [], [], []
        self.meta, self.refresh, self.words, self.shell = {}, False, 0, False
        self.meta_n = Counter()  # tags per name: meta keeps the first (robots metas are joined), as crawlers read them
        self._skip, self._in_title, self._ld, self._buf = 0, False, False, []
        self.route, self.kind, self.alt_routes, self.robots = "/", "page", set(), ""
        self.icons = []  # (kind, href): kind is icon, apple-touch-icon or manifest
        self.headings, self.img_no_size, self.subres = [], [], []  # h1-h6 levels in order, <img> src, (tag, url) loaded by the page

    def handle_starttag(self, tag, attrs):
        a = {k.lower(): (v or "") for k, v in attrs}
        if tag == "html":
            self.lang = a.get("lang")
        elif tag == "title" and not self._skip:
            self._in_title, self._buf = True, []
        elif tag == "meta":
            key = (a.get("name") or a.get("property") or "").lower()
            if key:
                self.meta_n[key] += 1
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
            kind = ("apple-touch-icon" if {"apple-touch-icon", "apple-touch-icon-precomposed"} & set(rel)
                    else "icon" if "icon" in rel else "manifest" if "manifest" in rel else "")
            if kind and a.get("href"):
                self.icons.append((kind, a["href"]))
        elif tag == "h1" and not self._skip:
            self.h1 += 1
            self._in_h1 = self.h1 == 1
        elif tag == "a" and a.get("href"):
            self.links.append(a["href"])
        elif tag == "img" and not self._skip:
            if "alt" not in a:
                self.img_no_alt.append(a.get("src", "")[:60])
            if not (a.get("width") and a.get("height")) and "aspect-ratio" not in a.get("style", ""):
                self.img_no_size.append(a.get("src", "")[:60])
        elif tag == "script" and a.get("type", "").lower() == "application/ld+json":
            self._ld, self._buf = True, []
        if re.fullmatch(r"h[1-6]", tag) and not self._skip:
            self.headings.append(int(tag[1]))
        url = a.get("href") if tag == "link" and {"stylesheet", "icon", "preload", "modulepreload"} & set(a.get("rel", "").lower().split()) \
            else a.get("src") if tag in ("img", "script", "iframe", "source", "video", "audio", "embed") else None
        if url:
            self.subres.append((tag, url))
        if tag in SKIP_TEXT:
            self._skip += 1

    def handle_endtag(self, tag):
        if tag == "h1":
            self._in_h1 = False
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
            if self._in_h1:
                self.h1_text = " ".join((self.h1_text + " " + data).split())


def url_path(u):
    return urlsplit(u).path or "/"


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


def image_urls(v):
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
