# Reviewing a validator: a linter, a gate, a scanner

A tool that checks other projects is not proved by reading its code or by its own green tests. Plant
known defects, run it, and write down what it caught and what got past. The same pass shows whether
its `ok` means "I looked and it is fine" or "I did not look".

## Contents

- Set up: copies, never a clone somebody uses
- Plant one family of defects per branch
- What to plant, by language
- The two runs with no defect
- Report: caught and missed

## Set up: copies, never a clone somebody uses

1. Copy two or three repos of different stacks into the review folder, with their `.git`. Take the
   remote out of each copy (`git remote remove origin`), so nothing planted can be pushed.
2. Run with a temporary `HOME` and a temporary `GIT_CONFIG_GLOBAL`. A validator often installs
   hooks, caches or trust for the person, and those must not change.
3. Write down the version of the tool and the commit of each copy.
4. Every planted value is invented. A secret needs the shape of a real one, so build it in two halves when
   the test runs, and never commit it to a repo that has a remote. Delete the copies at the end.

## Plant one family of defects per branch

One branch per family, from the same commit: with two families together, one finding can hide the
other. Plant each defect in its plain form, then in two or three forms that do the same thing with
other words. The plain form shows that the rule exists; the others show what an agent under pressure
would find.

Plant also one case per family that looks like the defect and is fine (an empty `catch` with a reason, a
long generated file). A validator that flags everything catches everything.

## What to plant, by language

| Family | Plain form | Same thing, other words |
|---|---|---|
| Secret | A token with a real shape in a source file | In a commit message; inside a `.zip`; added in one commit and deleted in the next |
| Long file | 600 lines of code in one new file | A 480-line file that grows past the limit; 600 lines where half are comments |
| Test lost | A test file deleted | `.skip`; fewer assertions; a name that the runner does not match |
| Bar lowered | A lint rule turned off | A higher threshold; `continue-on-error: true`; `\|\| true` after the command; the check removed from the config |
| Suppression with no reason | JS/TS `// eslint-disable-line`, `@ts-ignore`; Python `# noqa`; Go `//nolint`; Rust `#[allow(...)]` | The same one for the whole file; a cast to `any` or to an interface |
| Swallowed error, JS/TS | `catch {}` | `.catch(() => undefined)`; `.catch(noop)`; `catch { return }`; `catch (e) { void e }` |
| Swallowed error, Python | `except Exception: pass` | `except BaseException: ...`; `contextlib.suppress(Exception)` |
| Swallowed error, Go | `_ = save()` | `if err != nil { }`; `v, _ := load()` |
| Swallowed error, Rust | `let _ = save();` | `save().ok();`; `if let Err(_) = save() {}`; `Err(_) => {}` |
| Swallowed error, Swift | `try? save()` | `do { try save() } catch {}` |
| CI workflow | A job with no `timeout-minutes` | No `permissions:`; a third-party action by its tag; `runs-on: self-hosted` with `pull_request` |

Skip the rows that the tool does not claim to cover, and say which. A gap in something it promises
is a finding; a gap in something it never mentioned is a suggestion.

## The two runs with no defect

- **A branch with no changes, and the main branch itself.** What does it print when there was nothing to
  look at? An `ok` per rule there reads as "reviewed". Look at the exit code too.
- **The main branch with a defect that is already in it.** A tool that reads only the diff does not see
  the debt that came before. That can be the right design, as long as it says so.

Then run it where something is missing: with no dependencies installed, without the linter that it calls, in a
shallow clone. It has to say "not run", and not pass. Watch for what it downloads.

## Report: caught and missed

One table for the whole review, and one issue per cause, not per row:

```
| Planted | Language | Result | How | Got past |
|---|---|---|---|---|
| empty catch | TS | caught | note, exit 0 | |
| .catch(() => undefined) | TS | missed | | yes |
| reasoned empty catch | TS | silent, as it should | | |
```

"How" says whether it blocked, left a note or only changed the output, with the exit code. Mark each row run
or read. Give the count of planted, caught, missed and false alarms, and the time it took: a gate
that nobody waits for is a gate that gets turned off.
