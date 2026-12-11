# Output

Everything the command writes lives in `docs/ux/screen-map/` of the app, next to the other
docs the team keeps. If that repo's doctos config lists its `docs/` folders, add `ux` there
or the next docs audit will call the folder undeclared.

## Files

| File | Who writes it | What it is |
|---|---|---|
| `screens.json` | the command | path, file, kind (`screen`), dynamic, framework |
| `edges.json` | the command | one control per row, with provenance |
| `map.md` | the command | mermaid generated from the JSON |
| `findings.md` | the command | the `x` rows and the notes. Regenerated |
| `baseline.json` | the command | screens and edges for the next diff |
| `<YYMMDD>-<slug>-<NN>.md` | this skill | the report a person reads |
| `ignore.md` | the owner | accepted ids. This skill does not write it |
| `flows/*.yaml` | the owner, when they name a journey | steps the command checks |

Do not edit `screens.json` or `edges.json` by hand. A fix in the app, then rerun the command.

## Mermaid

The legend in `map.md` is fixed so two runs can be compared:

- rectangle: a screen
- stadium `([...])`: a dynamic route
- dotted arrow: a dynamic target, drawn to a node labeled `dynamic`
- thick arrow: a redirect

A layout or a shared component is its own node. The picture is a view of the JSON. When they
disagree, the JSON wins.

## Flows

Written only when the user names the journey. One file per journey:

```yaml
name: pay
steps:
  - at: /invoices
    do: click
    label: Pay
    to: /invoices/pay
```

`at` and `to` are paths the router has. A path it does not have is `SM-FLOW`. The command
does not record a journey from a trace.

## Diff

`since: added N, removed N` compares `source`, `target`, `label` and `type` with the previous
`baseline.json`. Provenance is not part of the key, so a later browser pass does not show
every edge as changed. First write prints `since: first run`.

Put added and removed edges in the report's Since last map line. An added edge the user
already expected (they asked for the screen) is still listed: the diff is the record, not a
failure.
