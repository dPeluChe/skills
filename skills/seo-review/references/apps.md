# An app with a few public pages

Most routes sit behind a login and a handful do not: a shared report, a public profile, a
booking or pricing page. Review only those, and check that the two sides do not leak into each
other. Read the code and, when there is a URL, the response of one page of each side.

1. **List the public routes.** Read the middleware or the route guard, not the menu: what it
   lets through without a session is public, whatever the folder is called.
2. **Decide each one with the owner's intent.** Meant to be found (pricing, a public profile) or
   only reachable by link (a shared report, an invite, a reset page). The second kind needs
   `noindex`; a `Disallow` in robots.txt does not remove a page and hides the `noindex`.

| Check | Finding when | Severity |
|---|---|---|
| Site URL | the base for canonical, sitemap and `og:url` falls back in silence to `localhost` or a preview host when its variable is missing (`process.env.SITE_URL \|\| "http://localhost:3000"`). Fix: fail the production build | blocks |
| Canonical with query params | a public page that takes `?ref=`, `?tab=` or a filter has no canonical, or one that copies the whole query. It names the clean URL, and keeps only a parameter that changes the content | weakens |
| robots.txt and assets | `Disallow` covers `/_next/`, `/assets/` or the API the page needs to draw: a crawler renders an empty page | blocks |
| Private side | a route behind the login answers 200 with a shell and no `noindex`, or is in the sitemap | weakens |
| Link-only page | indexable, or its token ends in a canonical, a sitemap or a share image URL | blocks |
| Title | public routes share the root layout's title (UI-49 in `flowkit ui-scan` lists them) | weakens |

These have no scan id: report them as `J-` rows with the file and line, or the header quoted.
