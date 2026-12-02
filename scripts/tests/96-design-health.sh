# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT come from 00-helpers.sh via the runner
# ── flowkit design-health: DESIGN.md frontmatter, section order, refs, color drift ──

DH="$TMP/design-health"
make_repo "$DH"
dc() { git -C "$DH" -c user.email=t@t.t -c user.name=t -c core.hooksPath=/dev/null "$@"; }
mkdir -p "$DH/src/styles" "$DH/components"
printf ':root { --ink: #1C1B1A; --accent: oklch(62%% 0.14 45); }\n' > "$DH/src/styles/tokens.css"
printf '<button>x</button>\n' > "$DH/components/button.html"
cat > "$DH/DESIGN.md" <<'MD'
---
name: Shelf
colors:
  ink: "#1c1b1a"   # body text
  accent: "oklch(62% 0.14 45)"
typography:
  body:
    fontFamily: "Source Serif 4, serif"
    fontSize: 16px
rounded:
  md: 8px
components:
  button-primary:
    backgroundColor: "{colors.accent}"
    rounded: "{rounded.md}"
    typography: "{typography.body}"
---

# Design System: Shelf

## Overview
Paper and ink.

## Colors
Ink for text.

```markdown
## Colors
(a fenced example is not a section)
```

## Components
Buttons live in `@components/button.html#primary`.

## Do's and Don'ts
- Don't use gradient text.
MD
dc add -A; dc commit -qm init

"$FLOWKIT" design-health "$DH" > "$TMP/dh1.log" 2>&1; rc=$?
if [[ "$rc" -eq 0 ]] && grep -q 'ok design-health: DESIGN.md holds up$' "$TMP/dh1.log" && ! grep -q 'note' "$TMP/dh1.log"; then
  ok "design-health: valid guide passes (case-insensitive colors, composite typography ref, fenced heading, @ref with fragment)"
else
  nope "design-health: valid guide flagged (rc=$rc, see $TMP/dh1.log)"
fi

cat > "$DH/DESIGN.md" <<'MD'
---
name: Shelf
colors:
  ink: "#1c1b1a"
  ghost: "#7c3aed"
components:
  card:
    backgroundColor: "{colors.paper}"
---

## Colors
x

## Overview
x

## Colors
x

See `@components/missing.html` and `@../outside.md`.
MD
"$FLOWKIT" design-health "$DH" > "$TMP/dh2.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && grep -q 'duplicate section: Colors' "$TMP/dh2.log" \
   && grep -q "'## Overview' is out of the spec order" "$TMP/dh2.log" \
   && grep -q 'token ref {colors.paper} resolves to nothing' "$TMP/dh2.log" \
   && grep -q '@components/missing.html does not exist' "$TMP/dh2.log" \
   && grep -q '@../outside.md points outside' "$TMP/dh2.log" \
   && grep -q 'colors.ghost (#7c3aed) appears in no tracked style' "$TMP/dh2.log" \
   && grep -q 'no typography tokens' "$TMP/dh2.log" && grep -q "no '## Do's and Don'ts'" "$TMP/dh2.log"; then
  ok "design-health: duplicate/out-of-order sections, dead token and @ refs are findings; drift and coverage are notes"
else
  nope "design-health: broken guide not caught (rc=$rc, see $TMP/dh2.log)"
fi

printf -- '---\nname: Shelf\nomitted:\n  - section: typography\n    reason: system fonts\ncolors:\n  ink: "#1c1b1a"\n---\n\n## Do'"'"'s and Don'"'"'ts\n- x\n' > "$DH/DESIGN.md"
"$FLOWKIT" design-health "$DH" > "$TMP/dh3.log" 2>&1; rc=$?
if [[ "$rc" -eq 0 ]] && ! grep -q 'no typography tokens' "$TMP/dh3.log"; then
  ok "design-health: a category listed under omitted: is not a coverage note"
else
  nope "design-health: omitted: ignored (rc=$rc, see $TMP/dh3.log)"
fi


# shellcheck disable=SC2016  # backticks are Markdown, not expansion
printf -- '---\r\nname: Shelf\r\nomitted:\r\n  - reason: "system fonts"\r\n    section: typography\r\n  - section: motion   # none yet\r\ncolors:\r\n  light:\r\n    ink: "#1c1b1a"\r\n  dark: { ink: "#eeeeee" }\r\ncomponents:\r\n  card:\r\n    textColor: "{colors.light.ink}"\r\n    backgroundColor: "{ink}"\r\n---\r\n\r\n## Do'"'"'s and Don'"'"'ts\r\nSee `@parts/x.md`.\r\n' > "$DH/DESIGN.md"
mkdir -p "$DH/sub/parts"; printf 'x\n' > "$DH/sub/parts/x.md"; cp "$DH/DESIGN.md" "$DH/sub/DESIGN.md"
"$FLOWKIT" design-health "$DH" > "$TMP/dh4.log" 2>&1; rc=$?
DESIGN_FILE=sub/DESIGN.md "$FLOWKIT" design-health "$DH" > "$TMP/dh5.log" 2>&1
if [[ "$rc" -eq 1 ]] && ! grep -q 'no typography tokens' "$TMP/dh4.log" && ! grep -q 'x no YAML frontmatter' "$TMP/dh4.log" \
   && grep -q 'inline { } mapping at colors.dark' "$TMP/dh4.log" && ! grep -q '{colors.light.ink}' "$TMP/dh4.log" \
   && grep -q 'token ref {ink} resolves to nothing' "$TMP/dh4.log" && grep -q '@parts/x.md does not exist' "$TMP/dh4.log" \
   && ! grep -q '@parts/x.md does not exist' "$TMP/dh5.log"; then
  ok "design-health: CRLF, omitted reason-first and inline comment, inline mapping flagged, anchored refs, @ref from DESIGN.md's folder"
else
  nope "design-health: review edge cases wrong (rc=$rc, see $TMP/dh4.log, $TMP/dh5.log)"
fi

rm -f "$DH/DESIGN.md"
"$FLOWKIT" design-health "$DH" > /dev/null 2>&1; rc=$?
if [[ "$rc" -eq 2 ]]; then ok "design-health: no DESIGN.md exits 2 (not run)"; else nope "design-health: missing file exit $rc, want 2"; fi
