# Observation

The browser pass visits screens the extractor already listed. It reads links, buttons and
forms. It does not click, type or submit: a click can delete data.

## Running it

`flowkit screen-map --write --observe <url> [path]`

The URL is `http` or `https`. Playwright is loaded from that repo (`playwright` or
`@playwright/test`). It is not downloaded. Node has to be on `PATH`.

Dynamic routes (`[id]`, `[...slug]`) are not visited: there is no id to put in the URL.
The note says how many were skipped.

Cap: 40 routes, 8 seconds each. A route that times out is `status: 0` and a note, not a 404.
A static screen past the cap, or missing from an `--observed` file, is listed as not visited,
and with no findings the verdict stays `incomplete`, never `clean`.

## What a visit records

For each route: HTTP status, final path, title, first `h1`, every `a[href]` (href and
label), every button that is not inside a link (label and type), every form action.

| Result | Finding |
|---|---|
| status 404 or more, below 500, or an `h1` that is only "Not found" / "404" | `SM-404`, broken |
| status 500 or more | `SM-ERROR`, broken |
| the browser ended on another path (usually the login) | a note, and the screen counts as not visited; its links are not read. A locale prefix (`/es/x` for `/x`) is the same screen |
| a link the code also has, same source, target and label | provenance `both` |
| a link only the browser showed | provenance `observed`. If no route owns the target, `SM-BROKEN` |
| a link only the code has, on a route that was visited | a note, `extracted but not seen`. Not a defect by itself: it may be behind state |
| a button labeled Open, View, Go, See (or the Spanish ver / abrir), not a submit, and no link with that label | `SM-BUTTON`, friction. Continue is left out: inside a wizard step it advances by state, which humanize's microcopy register calls right |

## When there is no browser

`observation: not run` and `verdict: incomplete`. Name the reason (no URL, Playwright is
not installed, the pass timed out). Do not install a browser and do not start the server
to flip that line.

## An observed file

`--observed <file.json>` merges a file you already have. Same shape the command would
write: `{ "ran": true, "routes": [ { "path", "status", "h1", "links": [{ "href", "label" }], "buttons": [{ "label", "type" }], "forms": [] } ] }`.

`ran: false` is treated as not run. Do not hand-write this file to make a verdict clean.
