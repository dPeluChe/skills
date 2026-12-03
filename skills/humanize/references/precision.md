# Writer, detect precision (load for detect, or when unsure whether to cut)

The detector's number-one failure is the **false positive**: flagging human writing because it
has one semicolon or one word from the ban list. A tell in isolation is noise. This file is what
keeps detect honest.

## Clusters, not isolated tells

The rule and its two standing exceptions (any em dash, forensic residue below) are in SKILL.md §
Precision. Where the line falls: perfect grammar is just clean writing; perfect grammar plus
rule-of-three plus "vibrant tapestry" plus a "Conclusion" heading is AI.

## What NOT to flag (leave it alone)

These read as slop to a nervous detector but are signs of a real writer:

- **Perfect grammar or punctuation by itself.** Clean does not mean generated.
- **A semicolon.** AI *underuses* semicolons, so their presence leans human. (An em dash is the
  opposite signal, and is always a finding.)
- **Legitimate in-domain jargon.** "weighted interval score" in a stats paper is precise, not
  slop. The tell is generic business jargon (leverage, ecosystem, landscape) leaking in, not
  correct technical vocabulary.
- **Mixed registers or code-switching** (Spanglish technical writing): that IS the voice.
- **Strong opinions, real hedges, digressions, self-interruption, admissions of not knowing.**
- **Numbers, named entities, specific dates, concrete examples:** the opposite of slop.
- **Uneven, emotional, or spoken rhythm.** Human cadence is bursty by nature.

If a passage's only "tell" is on this list, it is not a finding. Say the piece reads clean.

## Signs the writing is human (positive checks)

- **Burstiness:** sentence length varies (short, medium, long mixed), not a uniform march.
- **Survives compression badly:** see summary-loss below.
- **Fails the topic-swap:** it is tied to its actual subject, not portable boilerplate.
- **Carries a defensible stance:** an opinion someone could disagree with.

## Density tests (operational, cheap, no scripts)

Run these when a passage feels off but no ban word fires. They catch generic prose that every
ban list misses:

- **Summary-loss / unsummarizability.** Compress the passage to half. Strong writing loses
  concrete ideas immediately; slop shrinks without losing anything because it was scaffolding.
- **Topic-swap.** Replace the domain nouns with another field's. If the paragraph still reads
  fine, it says nothing specific: cut it or make it concrete. (unslop's one-liner: "if the
  sentence fits unchanged in another project's docs, it isn't saying anything.")
- **Sentence-load.** Every sentence should carry at least one of: claim, example, constraint,
  number, named entity, decision, tradeoff, mechanism, consequence, change of stance. A sentence
  that carries none is connective scaffolding: cut it or load it.

## Forensic residue (always a finding, mechanical not stylistic)

Copy-paste leftovers from an LLM UI. No cluster needed, report on sight:

- **Citation tokens:** `citeturn0search0`, `contentReference[oaicite:0]`, `oaicite`
- **Tracking:** `utm_source=chatgpt.com` (or other model hosts) in pasted links
- **Placeholders left unfilled:** `[Your Name]`, `[insert X]`, `2025-XX-XX`, `[Company]`
- **Unicode obfuscation:** zero-width chars (U+200B, U+FEFF), Cyrillic or Greek homoglyphs sitting
  inside Latin words

These are tool tells, not voice; they never fall under the sample-outranks exception.

## Register gate for "sterile is also a tell"

The soul and personality checks apply **only in expressive genres**: posts, essays, opinion,
personal writing. In technical, reference, or legal text, plain and neutral IS the correct human
voice, and injecting stance or humor there is its own kind of slop. Gate before you flag flatness:
ask what genre this is first.

## Repo-wide detect

A detect job over a whole repo or site adds four steps (learned in the field, all found real bugs
on day one):

- **Prose surface mapping first.** Before auditing, locate ALL surfaces with user-facing text: i18n files, data catalogs, canned bot responses, special pages, meta descriptions, not just the obvious ones. Grep for user-facing strings; auditing 3 files when prose lives in 5 produces a false "clean". **Site metadata is a bio, not a footnote:** the browser `<title>`, the OG title, and the Twitter title (usually in `layout`/`head`) are the highest-leverage prose in the repo. They show in Google and in every share preview, so a slop tell or an em dash there ("Name — CEO & Builder") outranks anything in a buried doc. Map them first, not as an afterthought under "meta descriptions".
- **Source before derived.** Order the surface map by the source-to-derived relationship, and fix the source first. `docs/profile/` (or wherever CV, LinkedIn, bios, and landing copy are generated from) is the source; a README, a landing page, or a bio that quotes it is derived. Cleaning the derived surface while leaving the source dirty just makes the tell regenerate on the next pass. Fix the source, then let the derived surfaces re-derive (or fix them in the same sweep).
- **Count in the emitted output, not the source.** To audit a tell, grep the artifact a reader actually gets (the rendered page, the generated report, the installed prompt), not the source files. Source over-counts (tells in comments, dead code, or examples that never render) and under-counts (tells that enter by interpolation, e.g. a `package.json`/`Cargo.toml` `description` spliced into a header). Details in `references/em-dash.md`.
- **Claims consistency sweep.** The same fact must carry the same value on every surface: metrics ("60% here, 60-90% there"), product names, package names, dates. Cross-check each hard claim across all surfaces found in the mapping; a claim that disagrees with itself is a finding even when no sentence is slop.
