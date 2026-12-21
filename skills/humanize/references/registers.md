# Writer, channel registers (load the one that matches the target channel)

Each register overrides the generic rules for its channel only. Load the section that matches
what's being edited; ignore the rest.

## Contents

- CV / application
- Business / client comms (email, proposals, prospect updates)
- UI and landing (buttons, errors, empty states, confirmations, alt, headlines)
- Social post (LinkedIn, X, Instagram captions, newsletters)
- STE (opt-in)
- Claims and evidence

## CV / application register

CV slop is its own dialect. Add these to the ban list when editing CVs, resumes, or application
answers: results-oriented professional, proven track record, spearheaded, facilitated
cross-functional synergies, demonstrated ability to drive, dynamic self-starter, detail-oriented
team player, "passionate about [field]" as a qualification.

CVs bound for ATS parsers also need ASCII-safe text: em or en dashes become plain hyphens, curly
quotes become straight, no zero-width or non-breaking spaces, no tables, reverse-chronological
`Company, Title` plus date lines, standard section headers (Summary, Experience, Skills,
Education). If the project has a normalize-on-export pipeline the source may keep typography; with
no pipeline, normalize the source.

## Business / client comms register (email, proposals, prospect updates)

Agent drafts default to a **"sales email" dialect**, the business-register equivalent of AI slop.
It reads as a vendor template, not as the author. Cut it:

- **No manufactured warmth or ingratiation.** Kill openers like "nos da gusto que...", "great
  news", "excited to share". A warm compliment the author didn't feel reads as a template.
- **No urgency or deadline CTA.** Kill "¿avanzan antes del [fecha]?", "act now so we can...", any
  pressure-to-decide close. State the relevant fact plainly ("the charge recurs each month") and
  let the reader decide, don't push. A date tied to a request is one of two things: something
  that happens that day ("the domain expires on the 3rd"), which stays as its own statement; or only
  the limit for the reader's answer, which comes out of the email, softened forms included
  ("ideally by", "if we hear from you before"). Name the removed date in What changed
  (embedded: in the `WARN humanize:` line), so the author can restore a real cutoff.
- **Flip the next step toward help.** The next step is what the SENDER will do to help ("we'll
  analyze the charges and share the amount"), NOT what the receiver must decide. Help flows
  outward; pressure never flows inward. Offering an action the draft already names is not
  inventing; one it never mentions is a question for the author.
- **Show the real artifact.** Link to what was actually built ("the proposal: <url>"), don't just
  describe it. Builder shows work, doesn't narrate it.
- **Plain prose, no section bold.** Client emails are read as prose, not scanned as a deck.
  Reserve emphasis; and explain a choice when you make one ("we thought email, but put it on a
  page so it reads without clutter").

This is the portfolio voice ("honest, not aspirational") extended to business: an honest peer
sharing findings and offering help, never a vendor closing a deal.

## UI and landing register (buttons, errors, empty states, confirmations, alt, headlines)

Interface text is scanned, not read: short labels, one job each, in the product's language and
the tone DESIGN.md's Voice & Content Strategy sets. Essay structure rules do not apply, and one
hype word in a six-word headline is the whole claim, no cluster needed (ui-review UI-07).

| Element | Rule | Before | After |
|---|---|---|---|
| Button, action | verb plus object; the same verb on the button and in its confirmation. Continue and Confirm are right inside a wizard step | "Submit" / "Enviar" | "Save changes" / "Guardar cambios" |
| Error | what happened, why when known, how to fix it, next to the field | "An error occurred" / "Ocurrió un error" | "Card declined: check the number or use another card" / "Tarjeta rechazada: revisa el número o usa otra" |
| Empty state | what goes here and the action to start; for a search, repeat the query and offer to clear it | "No data" / "No hay datos" | "No invoices yet. Create the first one" / "Aún no hay facturas. Crea la primera" |
| Confirmation, destructive action | name what goes and say whether it can be undone | "Are you sure?" / "¿Estás seguro?" | "Delete invoice F-102? This can't be undone" / "¿Borrar la factura F-102? No se puede deshacer" |
| `alt` | the image's job or content, never the file name; empty `alt=""` when it is decoration | `alt="IMG_2041.jpg"` | `alt="Sourdough loaf cut open"` / `alt="Pan de masa madre abierto"` |
| Headline, landing | who it is for and what it does, with a real number when there is one | "Seamless next-gen ordering" / "Pedidos sin fricción" | "Order bread by 8 pm, pick it up at 7 am" / "Pide antes de las 8 pm, recoge a las 7 am" |

Never invent the number, the testimonial, the name or the feature that would make a line
concrete: ask for it, or leave a proof gap as in Claims and evidence.

## Social post register (LinkedIn, X, Instagram captions, newsletters)

A post is read on a phone between other posts, so the generated version optimizes for the feed,
not for the reader. The author's past posts decide the register (SKILL.md, Voice): some authors
do use emojis, short lines or a question at the end, and then those are the voice, not slop.
Without a sample, cut what only growth templates produce:

- **Broetry.** One short sentence per line, a blank line after each, for a whole post. Join the
  lines into paragraphs; keep a line alone only when it is the point. `text-scan` notes it
  (score only: poems and plain release notes share the shape).
- **Announcement opener.** "I'm thrilled to announce", "humbled to share", "me emociona
  anunciar". Start with what happened: "We shipped X", "Empiezo en Y el lunes".
- **Cliffhanger first line.** A first line written to force the "see more" click ("I got fired
  last week."), then the real news three lines down. Put the news first.
- **Setback, lesson, pitch.** A failure story that turns into a lesson list and ends on the
  author's product or course. Tell the story or make the pitch, not one dressed as the other.
- **Numbered lessons.** "7 lessons from 10 years of X" with seven one-line platitudes. Keep the
  one lesson with a real example behind it.
- **Hot-take frame.** "Unpopular opinion:", "Hot take:", "Opinión impopular:" before an opinion
  most readers already hold. State the opinion; if it is unpopular the reader will notice.
- **Engagement bait.** "Agree?", "Follow me for more", "Repost ♻️ if this helped", "Comparte si
  te sirvió", tagging people who are not in the story. Delete unless the author asks for the CTA.
- **Feed formatting.** Math-letter bold, hashtag piles, emoji bullets and a wall of `!` (SKILL.md,
  `text-scan` reports them). Three hashtags at most, at the end, when the platform needs them.

Never invent the number, the client, the quote or the anecdote that would make the post
concrete: ask for it, as in Claims and evidence.

## STE register (opt-in, never default)

Only when the user asks for it ("reporta en STE", "in STE", "Simplified Technical English"), apply
ASD-STE100-style rules for technical reports and procedures: sentences of 20 words or less (25 for
description), one instruction per sentence, active voice, simple tenses, one meaning per word,
plain everyday vocabulary. Voice-pack rules do not apply in this register; STE is deliberately
voiceless. Never use it for social posts, essays, or anything where voice matters.

## Claims and evidence (docs, product copy, applications)

- Every strong claim answers: what actually happened, how do I say it without inflating, what
  evidence backs it. If the author has no source, ask, never invent one.
- Metrics stay concrete and live where they belong; a piece shouldn't need many metrics to be credible.
- No formulaic "Despite challenges... Future outlook..." sections. No "committed to excellence" filler.
- LLM failure mode to reverse: regression to the mean makes text **less specific and more
  exaggerated at once**. The fix is always the specific fact.

**Evidence-bound mode (anti-laundering).** When the input is vague copy ("faster decisions",
"better alignment", "reduced friction", "seamless integration"), do NOT polish it into cleaner
vague copy. That launders emptiness into something that sounds backed. Convert each unbacked
phrase into either a **proof gap** (mark it: "needs a number or a source") or a **question to the
author** ("faster than what, do we have the before and after?"). Never invent the feature, date,
or metric that would fill it.
