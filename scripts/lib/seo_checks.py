"""seo_checks: severity per id, finding ids and the report shared by seo-scan and seo-live (stdlib only)."""
import json
import os
import re
import struct
import time
import zlib
from collections import Counter

import seo_json
from fsutil import read

# One table for both commands. It mirrors skills/seo-review/references/checks.md § Severity by
# id and the L- table in live.md; scripts/tests/91-seo-live.sh fails when they disagree.
# A dict picks by the variant a check passes; "*" is every other variant.
SEVERITY = {
    "SEO-01": "blocks",
    "SEO-02": "weakens",
    "SEO-03": "weakens",
    "SEO-04": "polish: structure",
    "SEO-05": "polish",
    "SEO-06": {"missing": "blocks", "*": "weakens"},
    "SEO-07": "weakens",
    "SEO-08": "weakens",
    "SEO-09": {"blocked": "blocks", "sitemap": "blocks", "*": "weakens"},
    "SEO-10": "polish: sharing",
    "SEO-11": "polish: accessibility",
    "SEO-12": "polish",
    "SEO-13": "blocks for AI search bots, weakens for Google",
    "SEO-14": "polish: brand",
    "SEO-15": "weakens",
    "SEO-16": "weakens",
    "SEO-17": "weakens",
    "SEO-18": "polish: performance",
    "L-01": "weakens",
    "L-02": "weakens",
    "L-03": {"noindex": "blocks", "*": "weakens"},
    "L-04": "weakens",
    "L-05": {"llms": "polish", "*": "blocks"},
    "L-06": "polish",
    "L-07": "weakens",
    "L-08": {"favicon": "polish", "*": "weakens"},
    "L-09": "weakens",
    "L-10": "blocks for that engine",
}
RANK = {"blocks": 0, "weakens": 1, "polish": 2}
# a content hash in the name or a framework build folder: the URL changes when the file does
HASHED = re.compile(r"/_astro/|/_next/static/|/static/media/|\.[0-9a-f]{8,}\.\w+$|-(?=[\w-]{0,7}[A-Z])(?=[\w-]{0,7}\d)[\w-]{8}\.\w+$")


def severity(rule, variant="*"):
    s = SEVERITY[rule]
    return s.get(variant, s["*"]) if isinstance(s, dict) else s


class Report:
    def __init__(self, ignore=""):
        self.found, self.notes, self.gaps, self.keys, self.ignore, self.ignored = [], [], [], Counter(), ignore, []
        self.fp_keys = Counter()  # repeats after URL normalization, so www and bare host never share a fingerprint
        self.cov, self.partial, self.base_url = set(), set(), None

    def ran(self, where, *rules):
        """Coverage: these checks had an answer to judge here, so a missing finding there means fixed, not unchecked."""
        self.cov.update((r, where) for r in rules)

    def gap(self, text, *rules, where=None):
        """A `-- not assessed` line; with `where`, those rules stay out of coverage for that place."""
        self.gaps.append((rules, text))
        self.partial.update((r, where) for r in rules if where is not None)

    def x(self, rule, where, text, basis, variant="*"):
        # same contract as ui-scan: hash of place + whitespace-free basis, ordinal for repeats
        self.ran(where, rule)
        clean = re.sub(r"\s+", "", basis)
        key = "%s|%s" % (where, clean)
        self.keys[(rule, key)] += 1
        n = self.keys[(rule, key)]
        fid = "%s-%06x" % (rule, zlib.crc32((key if n == 1 else "%s|%d" % (key, n)).encode()) % 16777216)
        fkey = (rule, seo_json.norm_url(where), clean)
        self.fp_keys[fkey] += 1
        fp = seo_json.digest(fkey, self.fp_keys[fkey])
        if fid in self.ignore:
            self.ignored.append((fid, rule, where, fp))
        else:
            self.found.append((fid, severity(rule, variant), where, text, rule, basis, fp))

    def emit(self, name, ignore_path, not_assessed=(), target=None):
        """Prints findings (worst first), notes and gaps, or the --json document; returns the exit code."""
        found = sorted(self.found, key=lambda f: (RANK[f[1].split()[0].rstrip(":")], f[0].split("-")[:2], f[2]))
        notes, gaps = list(dict.fromkeys(self.notes)), list(dict.fromkeys(self.gaps + [((), g) for g in not_assessed]))
        judged = {(f[4], f[2]) for f in self.found} | {(r, w) for _, r, w, _ in self.ignored}
        if seo_json.JSON:
            return seo_json.dump(name, target, 1 if found else 0, found, notes, gaps, self.ignored, ignore_path,
                                 cov=self.cov - (self.partial - judged), base=self.base_url)
        for fid, sev, where, text in (f[:4] for f in found):
            print("  x %-14s [%s] %s: %s" % (fid, sev, where, text))
        for n in notes:
            print("   note: %s" % n)
        for _, g in gaps:
            print("   -- not assessed: %s" % g)
        if self.ignored:
            print("   ignored: %d finding(s) listed in %s" % (len(self.ignored), ignore_path))
        if self.found:
            print("x %s: %d finding(s)" % (name, len(self.found)))
            return 1
        print("ok %s: no findings among what was assessed" % name)
        return 0


def ignore_file(root):
    p = os.path.join(root, ".seo-review", "ignore.md")
    return (p, read(p)) if os.path.exists(p) else (None, "")


# Lab Core Web Vitals from a Lighthouse JSON the repo already has (live.md § Owner-only data)
LH_DIRS = ("", ".lighthouseci", ".seo-review", ".ui-review")
LH_NAME = re.compile(r"(lighthouse.*|lhr-.*|.*\.report)\.json$", re.I)
CWV = (("largest-contentful-paint", "LCP", 2500, lambda v: "%.1f s" % (v / 1000), "2.5 s"),
       ("cumulative-layout-shift", "CLS", 0.1, lambda v: "%.2f" % v, "0.1"))


def lighthouse(root):
    """(relative path, report) of the newest Lighthouse JSON, or None."""
    found = []
    for d in LH_DIRS:
        p = os.path.join(root, d)
        if os.path.isdir(p):
            found += [os.path.join(p, f) for f in os.listdir(p) if LH_NAME.match(f) and os.path.isfile(os.path.join(p, f))]
    for f in sorted(found, key=os.path.getmtime, reverse=True):
        try:
            r = json.loads(read(f, 20_000_000))
        except ValueError:
            continue
        if isinstance(r, dict) and r.get("lighthouseVersion") and isinstance(r.get("audits"), dict):
            return os.path.relpath(f, root), r
    return None


def vitals(root, rep):
    """Lab LCP/CLS against the good thresholds and TBT as the INP proxy, as notes; else a gap."""
    lh = lighthouse(root)
    field = "INP and field Core Web Vitals (owner-only: references/live.md § Owner-only data)"
    if not lh:
        rep.gap("Core Web Vitals (no Lighthouse JSON in the repo; thresholds and sources in references/live.md"
                " § Owner-only data)")
        return
    rel, r = lh
    a, parts = r["audits"], []
    for aid, label, good, fmt, shown in CWV:
        v = (a.get(aid) or {}).get("numericValue")
        if not isinstance(v, (int, float)):
            parts.append("%s not in the report" % label)
        else:
            parts.append("%s %s (%s)" % (label, fmt(v), "good, at or under %s" % shown if v <= good else "over the %s good threshold" % shown))
    tbt = (a.get("total-blocking-time") or {}).get("numericValue")
    if isinstance(tbt, (int, float)):
        parts.append("TBT %d ms (lab proxy for INP)" % tbt)
    when = r.get("fetchTime") or time.strftime("%Y-%m-%d", time.localtime(os.path.getmtime(os.path.join(root, rel))))
    rep.notes.append("Core Web Vitals, lab numbers from %s (Lighthouse %s, %s, %s): %s"
                     % (rel, r["lighthouseVersion"], r.get("finalDisplayedUrl") or r.get("finalUrl") or "url unknown", when, ", ".join(parts)))
    rep.gap(field)


# Share card weight: X drops cards over 5 MB; chats give up on slow images well before that.
CARD_MAX, CARD_WARN = 5 * 2**20, 2**20


def card_weight(size):
    """("finding" | "note" | None, text) for an og:image of this many bytes."""
    if size > CARD_MAX:
        return "finding", "weighs %.1f MB; X drops cards over 5 MB" % (size / 2**20)
    if size > CARD_WARN:
        return "note", "weighs %.1f MB; under 1 MB loads before the chat gives up" % (size / 2**20)
    return None, ""


def image_size(path):
    """(width, height) of a PNG or JPEG from its header, or None; no imaging library needed."""
    try:
        return _image_size(path)
    except (OSError, struct.error):
        return None


def _image_size(path):
    with open(path, "rb") as f:
        head = f.read(26)
        if head[:8] == b"\x89PNG\r\n\x1a\n":
            return struct.unpack(">II", head[16:24])
        if head[:2] != b"\xff\xd8":
            return None
        f.seek(2)
        while True:
            b = f.read(4)
            if len(b) < 4 or b[0] != 0xFF:
                return None
            if b[1] == 0xFF:  # fill byte before a marker
                f.seek(-3, 1)
                continue
            marker, seg = b[1], struct.unpack(">H", b[2:4])[0]
            if seg < 2:
                return None
            if 0xC0 <= marker <= 0xCF and marker not in (0xC4, 0xC8, 0xCC):
                h, w = struct.unpack(">HH", f.read(5)[1:5])
                return w, h
            f.seek(seg - 2, 1)
