"""Checks a seo-scan/seo-live --json document against references/json.md; --text rebuilds the x lines."""
import json
import re
import sys

if sys.argv[1] == "--text":
    for f in json.load(open(sys.argv[2]))["findings"]:
        print("  x %-14s [%s] %s: %s" % (f["id"], f["severity_text"], f["url"], f["message"]))
    sys.exit(0)
path, tool, status = sys.argv[1:4]
d = json.load(open(path))
top = {"schema_version": int, "tool": str, "version": str, "generated_at": str, "exit_code": int, "status": str,
       "findings": list, "notes": list, "not_assessed": list, "ignored": list}
bad = [k for k, t in top.items() if not isinstance(d.get(k), t)]
bad += [k for k in ("target", "not_run_reason", "ignore_file") if k not in d]
if (d.get("schema_version"), d.get("tool"), d.get("status")) != (1, tool, status):
    bad.append("header %s/%s/%s" % (d.get("schema_version"), d.get("tool"), d.get("status")))
if d.get("exit_code") != {"clean": 0, "findings": 1}.get(status, 2):
    bad.append("exit_code %s" % d.get("exit_code"))
if not re.match(r"\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d[+-]\d\d:\d\d$", d.get("generated_at", "")):
    bad.append("generated_at %s" % d.get("generated_at"))
keys = {"id", "rule_id", "severity", "severity_text", "url", "message", "evidence", "fingerprint"}
RULE = re.compile(r"^(SEO|L)-\d\d$")
for f in d["findings"]:
    if set(f) - {"page_url"} != keys or not isinstance(f.get("page_url"), (str, type(None))) or f["severity"] not in ("blocks", "weakens", "polish") \
       or not re.match(r"^[0-9a-f]{16}$", f["fingerprint"]) or not f["id"].startswith(f["rule_id"] + "-"):
        bad.append("finding " + json.dumps(f)[:120])
bad += ["ignored " + json.dumps(i) for i in d["ignored"] if set(i) - {"page_url"} != {"id", "rule_id", "url", "fingerprint"}
        or not isinstance(i.get("page_url"), (str, type(None)))]
cov = d.get("coverage")
if not isinstance(cov, dict) or set(cov) != {"assessed", "not_assessed"}:
    bad.append("coverage %s" % json.dumps(cov)[:80])
else:
    seen = set()
    for r in cov["assessed"]:
        if set(r) - {"page_url"} != {"rule_id", "url"} or not RULE.match(r["rule_id"]) \
           or not isinstance(r.get("page_url"), (str, type(None))):
            bad.append("assessed " + json.dumps(r))
        seen.add((r.get("rule_id"), r.get("url")))
    bad += ["not_assessed " + json.dumps(r) for r in cov["not_assessed"]
            if set(r) != {"rule_id", "reason"} or not (r["rule_id"] is None or RULE.match(r["rule_id"]))]
    # a finding means its check ran there: consumers resolve a finding only where coverage says so
    bad += ["finding outside coverage %s %s" % (f["rule_id"], f["url"]) for f in d["findings"] + d["ignored"]
            if (f["rule_id"], f["url"]) not in seen]
print("schema:", ", ".join(bad) or "ok")
sys.exit(1 if bad else 0)
