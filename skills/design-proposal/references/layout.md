# Where a proposal lives

## Contents

- Folder and index
- Status words
- What each file is for
- The other docs folders

## Folder and index

Everything for a proposal is under `docs/designs/` in the target project. One folder per
proposal, one row in the index.

```
docs/designs/INDEX.md
docs/designs/<YYMMDD>-<slug>/
  brief.md
  structure.md
  proposal.html
  checks.md
  handoff.md          # only once a variant is aprobada
  real-def.html       # only after a promotion
```

`<YYMMDD>` is the date the folder is created, six digits, same style as a ui-review report.
`<slug>` is lowercase words joined by single hyphens, taken from the topic (`invoices`,
`empty-state`). The id is `DP-<YYMMDD>-<slug>`. When the user names the date or the slug, use
those.

Create `INDEX.md` with the folder. One row per proposal. Edit the row in place when the status
changes; do not add a second row for the same id.

```markdown
# Design proposals

| Id | Date | Topic | Fidelity | Status | Decision |
|---|---|---|---|---|---|
| DP-260609-invoices | 260609 | invoices | low-def | propuesta | |
```

The fidelity cell lists every level that exists in the folder, comma-separated (`low-def`, or
`low-def, real-def`). While the structure is approved and HTML is not written yet, the cell is
`pending`.

The decision cell quotes the latest decision line from `structure.md`. It stays empty while
the status is `propuesta`.

## Status words

The status cell uses only these four words. They stay in Spanish in the index; the rest of the
file follows the language the project uses for docs.

| Word | Meaning |
|---|---|
| propuesta | Written, not accepted or rejected |
| aprobada | One variant accepted, product code unchanged |
| descartada | Dropped. Files stay in the folder |
| aplicada | The accepted variant is in product code |

A decision line, in `structure.md` under `## Decisions`, one per event:

```markdown
- 260609 structure aprobada: "apruebo S1 con todos sus estados"
- 260610 V2 aprobada: "la lista a la izquierda"
- 260610 V1 descartada
```

The date is the day the person said it. The quotes are their words, in their language.

## What each file is for

| File | Holds |
|---|---|
| `brief.md` | The confirmed brief: who, the job, content range, frozen areas, fidelity |
| `structure.md` | The numbered ids and the `## Decisions` list |
| `proposal.html` | The low-def variants, states and sample data |
| `real-def.html` | The promoted variants. `proposal.html` stays |
| `checks.md` | What ran, and what did not run |
| `handoff.md` | Where the accepted variant goes in product code |

`brief.md` and `structure.md` are written when stop 2 is shown. `proposal.html` and `checks.md`
are written only after the structure ids are approved. `handoff.md` is written when the status
becomes `aprobada`, and it names product files without changing them.

If the project uses doctos and `.doctos.yml` does not list a `designs` folder, say so in
`Next`. Leave the declaration for the owner unless they ask to update it. The HTML still goes
in `docs/designs/`.

## The other docs folders

`docs/design/` is design-guide's long spec, the files `DESIGN.md` points at with `@`.
`docs/designs/` is this skill's proposals. A proposal does not go in `docs/design/`, and a
component spec does not go in `docs/designs/`.

An approved proposal can be linked from `DESIGN.md` with `@docs/designs/<folder>/proposal.html`.
That edit belongs to design-guide, in update mode, when the user asks to apply or to record
the link. Until then the index is the list.
