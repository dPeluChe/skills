The scanners stop saying `ok` for what they did not check. `flowkit deps-scan` closes with `incomplete` when a check was not assessed, and its privacy page check takes a page or a route, names it, and no longer counts a note in `docs/`. `flowkit lint-health` names a lint config with no base rule set. `flowkit loc-health` reads `loc_exempt:`, the files an owner keeps long, with a reason and an end date.

It also fixes a crash: with no `LANG` set, as in a terminal opened by a desktop app, `flowkit loc-health` could stop with exit 139 and print nothing.
