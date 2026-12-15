"""seo_social: SEO-10, the Open Graph tags and the share card a chat or social app draws from the build."""
import os
import re
from urllib.parse import urlsplit

from seo_checks import card_weight, image_size

# a content hash in the name or a framework build folder: the URL changes when the file does
HASHED = re.compile(r"/_astro/|/_next/static/|/static/media/|\.[0-9a-f]{8,}\.\w+$|-(?=[\w-]{0,7}[A-Z])(?=[\w-]{0,7}\d)[\w-]{8}\.\w+$")


def social(scan, rel, pg):
    scan.ran(rel, "SEO-10")
    for k in ("og:title", "og:image"):
        if not pg.meta.get(k):
            scan.x("SEO-10", rel, "no %s: links shared in chats and social show no card" % k, k)
    og_url(scan, rel, pg)
    img = pg.meta.get("og:image", "")
    if not img:
        return
    iu = urlsplit(img)
    if HASHED.search(iu.path):
        scan.x("SEO-10", rel, "og:image %s is a hashed build asset: the next build that touches it breaks the card;"
               " use a stable path such as /og.png" % iu.path, "hashed")
    if not iu.scheme:
        scan.x("SEO-10", rel, "og:image '%s' is relative; scrapers need the absolute https URL" % img, "rel")
    f = None if "/api/" in img or iu.query else os.path.join(scan.base, (iu.path or "/").lstrip("/"))
    if iu.scheme and f and iu.path.endswith((".png", ".jpg", ".jpeg", ".webp")) and not os.path.exists(f):
        scan.gap("SEO-10 og:image %s is not in the build (served elsewhere?)" % iu.path, "SEO-10", where=rel)
    if not pg.meta.get("og:image:alt"):
        scan.notes.append("SEO-10 %s: og:image has no og:image:alt" % rel)
    if not (pg.meta.get("og:image:width") and pg.meta.get("og:image:height")):
        scan.notes.append("SEO-10 %s: no og:image:width and og:image:height; scrapers download the image to size the card" % rel)
    if not pg.meta.get("twitter:card"):
        scan.notes.append("SEO-10 %s: no twitter:card; X shows a small card or none (summary_large_image)" % rel)
    if f:
        card(scan, rel, img, f)


def card(scan, rel, img, f):
    """The card a chat or social app draws: size, shape, format and weight of the image in the build."""
    if f.lower().endswith(".svg"):
        scan.notes.append("SEO-10 %s: og:image %s is SVG; Facebook, X and LinkedIn do not draw SVG cards (use PNG or JPEG)"
                          % (rel, img))
        return
    if not os.path.isfile(f):
        return
    kind, why = card_weight(os.path.getsize(f))
    if kind == "finding":
        scan.x("SEO-10", rel, "og:image %s %s" % (img, why), "weight")
    elif kind:
        scan.notes.append("SEO-10 %s: og:image %s %s" % (rel, img, why))
    wh = image_size(f)
    if not wh:
        return
    w, h = wh
    if min(w, h) < 600 or not 1.6 <= w / float(h) <= 2.1:
        scan.notes.append("SEO-10 %s: og:image is %dx%d; cards are drawn at 1.91:1, 1200x630 is the documented size"
                          % (rel, w, h))


def same_url(a, b):
    """Scheme, host and path compared as crawlers fold them: host case and one trailing slash do not count."""
    ua, ub = urlsplit(a), urlsplit(b)
    return ((ua.scheme, ua.netloc.lower(), ua.path.rstrip("/") or "/", ua.query)
            == (ub.scheme, ub.netloc.lower(), ub.path.rstrip("/") or "/", ub.query))


def og_url(scan, rel, pg):
    u = pg.meta.get("og:url", "").strip()
    c = pg.canon[0].strip() if len(pg.canon) == 1 else ""
    # a relative canonical is already SEO-06; comparing it would report the same defect twice
    if u and urlsplit(u).scheme and urlsplit(c).scheme and not same_url(u, c):
        scan.x("SEO-10", rel, "og:url %s is not the canonical %s: shares and their counts land on another URL" % (u, c), "og-url")
