# JSON output of seo-scan and seo-live

## Contents

- Schema, version 1
- Coverage
- Fingerprint
- Example: seo-scan
- Example: seo-live

`flowkit seo-scan --json [--base-url URL] [path]` and `flowkit seo-live <url> --json` print one JSON document on
stdout and nothing else. The text lines a person reads (the run header, a not-run reason) go to
stderr. Exit codes do not change: 0 clean, 1 findings, 2 not run. Without `--json` the text
output is the same as before, line for line.

This is for tools that store runs and follow a finding across them (new, still there, fixed,
back). The skill itself reads the text output.

## Schema, version 1

A change that breaks a reader (a field renamed, removed or retyped, a fingerprint recipe change)
raises `schema_version`. A new field does not.

| Field | Type | Meaning |
|---|---|---|
| `schema_version` | integer | 1 |
| `tool` | string | `seo-scan` or `seo-live` |
| `version` | string | flowkit's `VERSION` |
| `generated_at` | string | ISO 8601 with the local offset, to the second |
| `target` | string or null | the build directory scanned, or the canonical origin checked; null after a crash |
| `exit_code` | integer | the process exit code |
| `status` | string | `clean`, `findings` or `not_run` |
| `not_run_reason` | string or null | the not-run line when `exit_code` is 2 |
| `findings` | array | worst severity first, the order of the text output |
| `notes` | array of strings | the `note:` lines: worth a look, not defects |
| `not_assessed` | array of strings | the `-- not assessed` lines; a check listed here was not run, so its absence from `findings` does not mean fixed |
| `ignored` | array | findings dropped by `.seo-review/ignore.md`: `id`, `rule_id`, `url`, `fingerprint` |
| `ignore_file` | string or null | the `.seo-review/ignore.md` that was read; null when there is none |
| `coverage` | object | which checks ran where, and which did not (below) |

Each finding:

| Field | Type | Meaning |
|---|---|---|
| `id` | string | the id of the text output (`SEO-05-a1b2c3`), the one `.seo-review/ignore.md` takes |
| `rule_id` | string | `SEO-01`..`SEO-14` or `L-01`..`L-10` (`checks.md`, `live.md`) |
| `severity` | string | `blocks`, `weakens` or `polish` |
| `severity_text` | string | the severity as the tables write it, with its nuance (`blocks for AI search bots, weakens for Google`) |
| `url` | string | the page, file, URL or bot as the scanner reports it |
| `message` | string | the finding's text |
| `evidence` | string | what the finding is keyed on: the observed value (a lang code, a bot, a URL) or the condition (`missing`, `dup`, `csr`) |
| `fingerprint` | string | 16 hex characters, stable across runs |
| `page_url` | string or null | only with `seo-scan --base-url`: the public URL of `url` (below) |

## Coverage

`coverage.assessed` lists one `{rule_id, url}` per check and place that had an answer to judge in
this run, sorted by rule. `url` is spelled as in `findings`, so every finding's `rule_id` and `url` is in it.
Mark a stored finding fixed only when its `rule_id` and `url` are in `assessed` and its fingerprint
is gone; a place missing from `assessed` was not checked this time (a page over the size limit,
a file that was not there, a host that did not answer).

`coverage.not_assessed` is the `not_assessed` lines as `{rule_id, reason}`: `rule_id` is the check
that left the line (a line for two checks gives two entries) or null for one outside any check
(Search Console, a page skipped whole). A page where part of a check could not run (`SEO-07`
reciprocity to a page outside the build, an `SEO-10` og:image served from outside it) is left out of
`assessed` for that rule unless a finding was made there. A rule can still appear in both lists:
`SEO-14` ran on the icons but not on the brand fit. `assessed` decides; `not_assessed` says what
was left. seo-live judges `L-07` only when the inner page answers 200 and is compared with its
trailing-slash twin; when the twin does not answer, a `not_assessed` line says so.

`seo-scan --base-url https://example.com` adds `page_url` to each finding, ignored finding and
`assessed` row: `index.html` and `about/index.html` become `https://example.com/` and
`https://example.com/about/`, `about.html` becomes `https://example.com/about`, a route (`/about`)
or a file (`robots.txt`) is appended to the base, and a place that is no URL (`sitemap`) is null.
`url` and `fingerprint` do not change. A base that is not http(s) is usage, exit 2.

## Fingerprint

`sha256("v1|<rule_id>|<normalized url>|<evidence without whitespace>")`, first 16 hex characters.
When the same rule, normalized place and evidence repeat in one run (`http://www.x/` and
`http://x/` both failing one check), the second and later ones append `|<n>`. The message is not part of it, so rewording a message keeps the fingerprint.
A path carries no host, so key a stored finding by `target` and `fingerprint` together.

URL normalization: lowercase scheme and host, `www.` dropped, no trailing slash (except a bare
`/` path), no fragment, and no tracking parameters (`utm_*`, `gclid`, `fbclid`, `msclkid`,
`mc_cid`, `mc_eid`). Only http(s) URLs are normalized; anything else (a build path such as
`about/index.html`, `og:image`, a bot name) only loses a trailing slash.

## Example: seo-scan

```json
{
  "schema_version": 1,
  "tool": "seo-scan",
  "version": "0.4.2",
  "generated_at": "2026-12-15T10:00:00-06:00",
  "target": "dist",
  "exit_code": 1,
  "status": "findings",
  "not_run_reason": null,
  "findings": [
    {
      "id": "SEO-09-d7281a",
      "rule_id": "SEO-09",
      "severity": "blocks",
      "severity_text": "blocks",
      "url": "robots.txt",
      "message": "OAI-SearchBot is blocked: the site cannot appear in its answers",
      "evidence": "OAI-SearchBot",
      "fingerprint": "7cecc7f81ab894b9"
    }
  ],
  "notes": ["page index.html: title \"Seed orders for small farms | Sprout\" · h1 \"Seed orders for small farms\""],
  "not_assessed": ["HTTP status, redirects and X-Robots-Tag headers (need the live site: flowkit seo-live <url>)"],
  "ignored": [],
  "ignore_file": ".seo-review/ignore.md",
  "coverage": {
    "assessed": [{"rule_id": "SEO-09", "url": "robots.txt"}, {"rule_id": "SEO-09", "url": "sitemap"}],
    "not_assessed": [{"rule_id": null, "reason": "HTTP status, redirects and X-Robots-Tag headers (need the live site: flowkit seo-live <url>)"}]
  }
}
```

## Example: seo-live

```json
{
  "schema_version": 1,
  "tool": "seo-live",
  "version": "0.4.2",
  "generated_at": "2026-12-15T10:00:00-06:00",
  "target": "https://example.com",
  "exit_code": 1,
  "status": "findings",
  "not_run_reason": null,
  "findings": [
    {
      "id": "L-02-8323c9",
      "rule_id": "L-02",
      "severity": "weakens",
      "severity_text": "weakens",
      "url": "/seo-live-missing-page-check",
      "message": "a path that does not exist answers 200 (soft 404, often the SPA fallback)",
      "evidence": "soft404",
      "fingerprint": "736a2d6ec84e6150"
    }
  ],
  "notes": [],
  "not_assessed": ["indexing and AI citations (Search Console, Bing Webmaster Tools)"],
  "ignored": [],
  "ignore_file": null,
  "coverage": {
    "assessed": [{"rule_id": "L-02", "url": "/seo-live-missing-page-check"}, {"rule_id": "L-10", "url": "OAI-SearchBot"}],
    "not_assessed": [{"rule_id": null, "reason": "indexing and AI citations (Search Console, Bing Webmaster Tools)"}]
  }
}
```

A run that did not happen still prints one document, with `status` `not_run`, `exit_code` 2 and
the reason. A wrong option is the exception: it prints usage to stderr, exits 2 and no JSON.
