# Judgment

Confirm the command's rows, then ask what the graph cannot see. Severity stays `broken`
(the path fails) or `friction` (people can finish, slowly or by accident).

## Ids from the command

| Id | Severity | Meaning |
|---|---|---|
| `SM-BROKEN` | broken | a literal target matches no screen, handler or asset |
| `SM-404` | broken | the running app answered 404, or rendered a not-found page |
| `SM-ERROR` | broken | the running app answered 500 or more |
| `SM-DESTRUCTIVE` | broken | a Delete, Remove, Destroy (or eliminar, borrar) button or form on a screen with no Cancel. A link with that text only navigates, so it is not this row |
| `SM-COLLISION` | broken | two files own one path |
| `SM-FLOW` | broken | a step in `flows/*.yaml` names a path no route owns |
| `SM-ORPHAN` | friction | a static screen nothing links to. `/` is never an orphan. A dynamic route with no static incoming is a note, not this row |
| `SM-DEADEND` | friction | a screen with no way onward except the browser's back button. A layout link counts as a way out. A dynamic-only exit is a note |
| `SM-CYCLE` | friction | two or more screens that link among themselves, with other screens in the app, and no edge out. The whole app linking to itself is not a trap |
| `SM-DUP` | friction | one label on one screen opens two targets |
| `SM-BUTTON` | friction | a button whose label promises navigation and has no destination |

An id is `SM-<RULE>-` plus six hex characters of the rule and the place. It stays put while
the place stays put.

## Questions, after the rows

Ask these of the main paths the command printed, not of every edge:

- Can someone arrive here without already knowing the URL?
- Can they leave, and can they get back to where they were?
- If this step fails (empty, invalid, no permission), is there a next step, or only the
  browser's back button?
- Does the label say the destination? "More", "Manage", "Open" used for two targets, and a
  label that does not match the page title, are friction when you can point at both ends.
- Is a destructive control one step away from a cancel or a back, on the same screen?

A `J-` row needs a file or a route and the question it failed. "The flow feels long" is not
a row.

## Drop, do not hide

Drop a row in the dated report when the code shows it is wrong: the link is a test fixture,
the orphan is the landing the marketing site links to from outside this repo, the cycle is
two steps of a wizard whose last step leaves. Quote the line. Leave `findings.md` alone.

A screen that is `noindex`, or that should be in the XML sitemap, is one line under a
handoff to seo-review. A missing empty state is one line under a handoff to ui-review.
