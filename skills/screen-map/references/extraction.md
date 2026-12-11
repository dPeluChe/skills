# Extraction

## Contents

- Command
- Edge fields
- Routers
- What is not guessed

## Command

`flowkit screen-map [--write] [--observe <url>] [--observed <file.json>] [--since <baseline.json>] [path]`

| Exit | Meaning |
|---|---|
| 0 | The graph has no open findings. Read the verdict line before calling it clean |
| 1 | At least one open finding |
| 2 | Not run: no supported router, bad flag, missing file, or no python3 |

`--write` refreshes `docs/ux/screen-map/`. It does not touch `ignore.md` or `flows/`.
An id in `ignore.md` (`- SM-ORPHAN-ab12cd reason`) is dropped and counted.

Stdout rows are `x <id> <severity> <where> <what>`, `note:`, or the three header lines
(`-- screen-map:`, `observation:`, `verdict:`). Copy them. Do not recompute ids.

## Edge fields

Each edge in `edges.json` has `source`, `target`, `target_expr`, `label`, `type`,
`condition`, `provenance`, `file`, `line`, `applies_to`.

| type | When |
|---|---|
| link | an anchor or `Link` / `NavLink` |
| button | `router.push`, `router.replace`, `navigate`, or a button |
| form | a form `action` |
| redirect | `redirect()`, `permanentRedirect()`, or a config redirect |
| back, cancel, retry | the label is that control (`Back`, `Cancel`, `Retry`, and the Spanish equivalents) |

`condition` is a name the code puts in front of the control (`isAdmin &&`, `isAdmin ?`).
It is null when that shape is not there. Do not invent a role.

`applies_to` lists the screens a layout or a shared component actually reaches. An edge
from a file nothing imports does not clear an orphan.

## Routers

| Router | Where the screens come from |
|---|---|
| Next App Router | `app/**/page.*`, `src/app/**/page.*`. `route.*` is a handler, not a screen. Route groups `(name)` are not part of the URL. `layout.*` covers its directory |
| Next Pages | `pages/**` or `src/pages/**` when `next` is a dependency. `api/` is a handler. `_app` is the root layout |
| Astro | `src/pages/**` when `astro` is a dependency. `.astro`, `.md`, `.mdx` |
| SvelteKit | `src/routes/**/+page.*` when `@sveltejs/kit` is a dependency. `+server` is a handler. `+layout` covers its directory |
| Remix | flat files in `app/routes` or `src/routes`. `$param` becomes `[param]`. A leading `_` segment is not part of the URL |
| React Router | absolute `path` values in a file that imports `react-router`, `react-router-dom` or `@remix-run/react` |

A relative `path="settings"` is counted in a note and not joined onto a parent. Joining it
would be a guess.

`middleware.ts` and SvelteKit `hooks.server` are not read. The note says so.

## What is not guessed

- `` href={order.href} `` and `` href={`/orders/${id}`} `` stay `target: "dynamic"` with the
  expression in `target_expr`. They are not incoming links and not exits.
- A static `/invoices/42` matches a route `/invoices/[id]`. That match is the pattern, not a
  filled-in id.
- `mailto:`, `tel:`, `http(s):` and `//` are external. `#hash` is not an edge between screens.
- A file under `public/`, or a path with an asset extension, is not a broken route.
- Two files that own the same path are `SM-COLLISION`, one finding, not two orphans.
