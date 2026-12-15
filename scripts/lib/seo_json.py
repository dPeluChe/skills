"""seo_json: the --json document of seo-scan and seo-live (schema in skills/seo-review/references/json.md)."""
import datetime
import hashlib
import json
import os
import re
import sys
from urllib.parse import parse_qsl, urlencode, urlsplit

SCHEMA_VERSION = 1
JSON = False
TRACKING = re.compile(r"^(utm_\w+|gclid|fbclid|msclkid|mc_cid|mc_eid)$", re.I)
RULES = re.compile(r"^(?:SEO|L)-\d\d(?:\s+and\s+(?:SEO|L)-\d\d)*\b")


def say(msg):
    """A text line: stdout normally, stderr under --json so stdout stays one JSON document."""
    print(msg, file=sys.stderr if JSON else sys.stdout)


def norm_url(where):
    """Lowercase host, no www., no trailing slash, no tracking params, no fragment; anything else only loses the slash."""
    u = urlsplit(where)
    if u.scheme.lower() not in ("http", "https") or not u.netloc:
        return where.rstrip("/") if where not in ("", "/") else where
    path = u.path.rstrip("/") if u.path not in ("", "/") else u.path
    host = u.netloc.lower()
    host = host[4:] if host.startswith("www.") else host
    query = urlencode([(k, v) for k, v in parse_qsl(u.query, keep_blank_values=True) if not TRACKING.match(k)])
    return "%s://%s%s%s" % (u.scheme.lower(), host, path if path != "/" else "", "?" + query if query else "")


def digest(key, n=1):
    """key = (rule, normalized url, whitespace-free evidence); n = repeat ordinal after normalization."""
    return hashlib.sha256("|".join(("v1",) + key + ((str(n),) if n > 1 else ())).encode()).hexdigest()[:16]


def fingerprint(rule, where, basis, n=1):
    return digest((rule, norm_url(where), re.sub(r"\s+", "", basis)), n)


def page_url(base, where):
    """Public URL of a build path (about/index.html -> base/about/), a route or a file; None for a place like 'sitemap'."""
    if where.startswith("/"):
        return base + where
    stem = re.sub(r"(?i)\.html?$", "", where)
    if stem != where:
        return base + "/" + re.sub(r"(?i)(^|/)index$", r"\1", stem)
    return base + "/" + where if "." in where else None


def coverage(cov, gaps, base=None):
    """assessed: every (rule, place) a check ran on; not_assessed: each gap, with its leading rule ids when it names any."""
    rows = [dict({"rule_id": r, "url": w}, **({"page_url": page_url(base, w)} if base else {})) for r, w in sorted(cov)]
    skipped = []
    for g in gaps:
        m = RULES.match(g)
        skipped += [{"rule_id": r, "reason": g} for r in (re.findall(r"(?:SEO|L)-\d\d", m.group(0)) if m else [None])]
    return {"assessed": rows, "not_assessed": skipped}


def version():
    p = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "VERSION")
    try:
        with open(p, encoding="utf-8") as fh:
            return fh.read().strip() or "unknown"
    except OSError:
        return "unknown"


def finding(fid, sev, where, text, rule, basis, fp):
    return {"id": fid, "rule_id": rule, "severity": sev.split()[0].rstrip(":"), "severity_text": sev,
            "url": where, "message": text, "evidence": basis, "fingerprint": fp}


def dump(tool, target, code, found=(), notes=(), gaps=(), ignored=(), ignore_path=None, reason=None, cov=(), base=None):
    doc = {"schema_version": SCHEMA_VERSION, "tool": tool, "version": version(),
           "generated_at": datetime.datetime.now().astimezone().isoformat(timespec="seconds"),
           "target": target, "exit_code": code,
           "status": {0: "clean", 1: "findings"}.get(code, "not_run"), "not_run_reason": reason,
           "findings": [finding(*f) for f in found], "notes": list(notes), "not_assessed": list(gaps),
           "ignored": [{"id": i, "rule_id": r, "url": w, "fingerprint": fp} for i, r, w, fp in ignored],
           "ignore_file": ignore_path, "coverage": coverage(cov, gaps, base)}
    if base:
        for f in doc["findings"] + doc["ignored"]:
            f["page_url"] = page_url(base, f["url"])
    json.dump(doc, sys.stdout, indent=2, ensure_ascii=False)
    sys.stdout.write("\n")
    return code


def not_run(tool, target, msg):
    """Exit 2 with its reason: the text line, plus a not_run document under --json."""
    say(msg)
    return dump(tool, target, 2, reason=msg) if JSON else 2


def run(main, tool):
    try:
        return main()
    except Exception as e:  # exit 1 means findings; a crash is a not-run, a document under --json
        return not_run(tool, None, "-- %s: not run: %s: %s" % (tool, type(e).__name__, e))
