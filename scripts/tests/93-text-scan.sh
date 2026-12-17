# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT come from 00-helpers.sh via the runner
# ── flowkit text-scan: generated-prose tells counted the same way every run ──

TS="$TMP/text-scan"; mkdir -p "$TS"
cat > "$TS/slop.md" <<'MD'
# Plataforma

En la era de la inteligencia artificial, nuestra plataforma no es solo una herramienta, es un aliado estratégico para tu negocio. No solo optimiza procesos, sino que también transforma la manera en que trabajas.

Con un enfoque robusto, vanguardista y holístico, ayudamos a las empresas a llevar al siguiente nivel su operación. La verdad es que el mercado cambia rápido — y necesitas estar preparado.

Nuestra solución integra datos, procesos y personas. Nuestra solución reduce costos, tiempos y errores. Nuestra solución impulsa la innovación, la eficiencia y el crecimiento. Nuestra solución es la clave.

En conclusión, el futuro es prometedor para quienes se atreven a dar el salto.
MD
cat > "$TS/human.md" <<'MD'
# Cómo cobramos

Cobramos por usuario activo al mes. Si alguien no entra en treinta días, no cuenta.

Lo probamos primero con tres clientes en marzo. Uno nos dijo que el precio fijo le salía caro porque la mitad de su equipo solo abría la app en cierre de mes, y tenía razón: pagaba por gente que no la usaba. Cambiamos el modelo en abril.

¿Funciona? A medias. Los clientes pequeños pagan menos y se quedan más tiempo, pero facturar se volvió más difícil, porque ahora el monto cambia cada mes y algunos departamentos de compras odian eso. Todavía no lo resolvemos del todo.

Si tu equipo es de menos de diez personas, probablemente te conviene. Si son cien y todos entran a diario, da casi igual.
MD

"$FLOWKIT" text-scan "$TS/slop.md" > "$TMP/ts1.log" 2>&1; rc=$?
m="$(missing_lines "$TMP/ts1.log" 'lang es' 'x em dash' 'x contraste binario' 'x escalada aditiva' 'x carraspeo' 'x cierre recap' 'x optimismo forzado' \
  'x tier-1 word' 'llevar al siguiente nivel' 'x tier-2 cluster' 'rule of three' "open with 'nuestra'" 'score: ')"
if [[ "$rc" -eq 1 && -z "$m" ]]; then ok "text-scan: Spanish slop shows its frames, tier words from the skill's lists, triads and openers"
else nope "text-scan: Spanish slop not caught (rc=$rc, missing:$m, see $TMP/ts1.log)"; fi

"$FLOWKIT" text-scan "$TS/human.md" > "$TMP/ts2.log" 2>&1; rc=$?
if [[ "$rc" -eq 0 ]] && grep -q 'score: 100/100' "$TMP/ts2.log"; then ok "text-scan: plain human Spanish is clean and scores 100"
else nope "text-scan: human text flagged (rc=$rc, see $TMP/ts2.log)"; fi

# slop inside ~~~ and four-backtick fences is code, not prose; a nested ```bash must not close the outer fence
cp "$TS/human.md" "$TS/fenced.md"
cat >> "$TS/fenced.md" <<'MD'

~~~
No es solo una herramienta, es un aliado — sin duda.
~~~

````markdown
```bash
No es solo una herramienta, es un aliado — sin duda.
````
MD
"$FLOWKIT" text-scan "$TS/fenced.md" > "$TMP/ts2f.log" 2>&1; rc=$?
if [[ "$rc" -eq 0 ]] && grep -q 'score: 100/100' "$TMP/ts2f.log"; then ok "text-scan: ~~~ and four-backtick fences are skipped, nested \`\`\`bash included"
else nope "text-scan: fenced slop counted as prose (rc=$rc, see $TMP/ts2f.log)"; fi

sed 's/precio/pr\xe2\x80\x8becio/; s/clientes pequeños/clientes p\xd0\xb5queños/' "$TS/human.md" > "$TS/evasion.md"
"$FLOWKIT" text-scan "$TS/evasion.md" > "$TMP/ts3.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && grep -q 'invisible character U+200B' "$TMP/ts3.log" && grep -q 'look-alike letter' "$TMP/ts3.log"; then
  ok "text-scan: zero-width characters and look-alike letters are findings, not fixes"
else nope "text-scan: evasion residue missed (rc=$rc, see $TMP/ts3.log)"; fi

# chatbot copy-paste residue flags alone, even in a link target or a text too short to score;
# the same tokens written as code (docs about them) are not prose and stay silent
sed 's/no cuenta\./no cuenta. citeturn0search1 :contentReference[oaicite:2]{index=2}/' "$TS/human.md" > "$TS/residue.md"
printf '\nMás en [la guía](https://example.com/precios?utm_source=chatgpt.com).\n' >> "$TS/residue.md"
printf 'Hi [Your Name]: thanks for writing. [Insert your company] is ready. See <https://e.com/?utm_source=chatgpt.com>.\nMore at https://e.com/b?utm_source=openai.\n' > "$TS/slot.md"
cp "$TS/human.md" "$TS/docs.md"
cat >> "$TS/docs.md" <<'MD'

Los marcadores `oaicite` y `[Your Name]` salen al pegar desde un chat. Pon [Tu nombre](https://example.com/perfil)
en el formulario, [add a screenshot] luego, y revisa [Add to cart], [add-ons] e [insertar] en la tabla.
Los enlaces de referencia [Tu nombre][perfil] y [Su empresa] tampoco cuentan, ni la fuente openai.commercial
en ?utm_source=openai.commercial ni ?utm_source=chatgpt.com.evil, que son otros valores.

    print("utm_source=chatgpt.com")
    x = "oaicite"

[perfil]: https://example.com/perfil
[Su empresa]: https://example.com/empresa
MD
"$FLOWKIT" text-scan "$TS/residue.md" > "$TMP/ts3r.log" 2>&1; rc=$?
"$FLOWKIT" text-scan "$TS/slot.md" > "$TMP/ts3s.log" 2>&1; rs=$?
"$FLOWKIT" text-scan "$TS/docs.md" > "$TMP/ts3d.log" 2>&1; rd=$?
if [[ "$rc" -eq 1 && "$rs" -eq 1 && "$rd" -eq 0 ]] && grep -q 'chatbot residue .*citeturn0search1' "$TMP/ts3r.log" \
   && grep -q 'chatbot residue .*oaicite' "$TMP/ts3r.log" && grep -q 'chatbot residue .*utm_source=chatgpt' "$TMP/ts3r.log" \
   && grep -q 'chatbot residue .*\[Your Name\]' "$TMP/ts3s.log" && grep -q 'chatbot residue .*\[Insert your company\]' "$TMP/ts3s.log" \
   && grep -q 'chatbot residue .*utm_source=chatgpt.com' "$TMP/ts3s.log" && grep -q 'chatbot residue .*line 2 .*utm_source=openai' "$TMP/ts3s.log" \
   && ! grep -q 'chatbot residue' "$TMP/ts3d.log"; then
  ok "text-scan: chatbot residue (citation markers, utm_source in a link, unfilled slots) flags alone, also in <autolinks>; as code (indented too), link text (reference style too), [add ...] or another utm value it does not"
else nope "text-scan: chatbot residue wrong (rc=$rc/$rs/$rd, see $TMP/ts3r.log $TMP/ts3s.log $TMP/ts3d.log)"; fi

printf 'It is not just a tool. It is a partner. We leverage AI to delve into your data and empower teams with seamless, robust workflows across the board for every single customer we serve today. Our team built it over two years with partners in three countries, and it now runs in production for teams of every size.\n' \
  | "$FLOWKIT" text-scan - > "$TMP/ts4.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && grep -q 'lang en' "$TMP/ts4.log" && grep -q 'binary contrast' "$TMP/ts4.log" && grep -q 'x tier-1 word.*leverage' "$TMP/ts4.log"; then
  ok "text-scan: English on stdin, contrast frame and Tier 1 words"
else nope "text-scan: English stdin wrong (rc=$rc, see $TMP/ts4.log)"; fi

printf 'Too short.\n' > "$TS/short.md"
"$FLOWKIT" text-scan "$TS/short.md" > /dev/null 2>&1; rc=$?
if [[ "$rc" -eq 2 ]]; then ok "text-scan: under 40 words exits 2 (not measured)"; else nope "text-scan: short text exit $rc, want 2"; fi

for f in vocabulary spanish; do
  # shellcheck disable=SC2016  # python source, not shell
  if python3 -I -c '
import re, sys
blocks = re.findall(r"```tiers\n(.*?)```", open(sys.argv[1], encoding="utf-8").read(), flags=re.S)
keys = sorted(re.findall(r"^(\w+):", "\n".join(blocks), flags=re.M))
bad = [ln for b in blocks for ln in b.split("\n") if ln and not re.match(r"(\w+: |  )\S", ln)]
print(keys, bad)
sys.exit(0 if keys == ["cluster", "empty", "tier1", "tier2", "tier3"] and not bad else 1)
' "$REPO_DIR/skills/humanize/references/$f.md" > "$TMP/ts-tiers-$f.log" 2>&1; then
    ok "text-scan: $f.md tiers blocks parse (tier1, tier2, tier3, empty, cluster; no stray lines)"
  else nope "text-scan: $f.md tiers blocks malformed: $(cat "$TMP/ts-tiers-$f.log")"; fi
done

printf 'The latency budget is 100μs per call and the α build runs on the β branch. Note: this only applies on macOS. We did not ship a patch. A full rewrite landed later that month. The file is not JSON. The truth is we waited too long, and that was on us; next time we ship the fix the same week we find it.\n' \
  | "$FLOWKIT" text-scan - --lang en > "$TMP/ts6.log" 2>&1
n="$(grep -c '^  x ' "$TMP/ts6.log")"
if [[ "$n" -eq 1 ]] && grep -q 'x empty phrase.*The truth is' "$TMP/ts6.log"; then
  ok "text-scan: Greek units, 'Note:' labels and plain negations are not findings; an empty phrase counts once"
else nope "text-scan: false positives ($n findings, see $TMP/ts6.log)"; fi

# a note costs by how marked it is, and the file's readers scale the deductions
TV="$TMP/text-vis"; mkdir -p "$TV"
heavy='We build tools that are fast, secure, and scalable. Our platform is simple, reliable, and modern. Teams get speed, focus, and clarity every day. Docs stay short, clear, and current. Support is quick, kind, and direct. Pricing is fair, open, and flexible. Setup is easy, guided, and fast for everyone.'
printf '%s\n' "$heavy" > "$TV/README.md"; printf '%s\n' "$heavy" > "$TV/llms.txt"
"$FLOWKIT" text-scan "$TV/README.md" --lang en > "$TMP/tv1.log" 2>&1
"$FLOWKIT" text-scan "$TV/llms.txt" --lang en > "$TMP/tv2.log" 2>&1
"$FLOWKIT" text-scan "$TV/llms.txt" --lang en --visibility high > "$TMP/tv3.log" 2>&1
if grep -q 'strong, -12' "$TMP/tv1.log" && grep -q 'score: 88/100' "$TMP/tv1.log" && grep -q 'visibility: high' "$TMP/tv1.log" \
   && grep -q 'visibility: low' "$TMP/tv2.log" && grep -q 'score: 94/100' "$TMP/tv2.log" && grep -q 'score: 88/100' "$TMP/tv3.log"; then
  ok "text-scan: a strong note costs 12; the same text scores 88 as a README, 94 as llms.txt, 88 with --visibility high"
else nope "text-scan: graded notes or visibility (see $TMP/tv1.log $TMP/tv2.log $TMP/tv3.log)"; fi
rc=0; "$FLOWKIT" text-scan "$TV/README.md" --visibility hgih > "$TMP/tv4.log" 2>&1 || rc=$?
if [[ "$rc" -eq 2 ]] && grep -q "takes high, medium or low" "$TMP/tv4.log"; then ok "text-scan: a mistyped --visibility exits 2 instead of falling back"
else nope "text-scan: --visibility typo (rc $rc, see $TMP/tv4.log)"; fi

# #165: a flag with no value is a usage error (2), not "findings" (1); --lang is checked
rc=0; "$FLOWKIT" text-scan "$TV/README.md" --lang > "$TMP/tv5.log" 2>&1 || rc=$?
rc2=0; "$FLOWKIT" text-scan "$TV/README.md" --lang xx > "$TMP/tv6.log" 2>&1 || rc2=$?
rc3=0; "$FLOWKIT" text-scan "$TV/README.md" --visibility > "$TMP/tv7.log" 2>&1 || rc3=$?
if [[ "$rc" -eq 2 && "$rc2" -eq 2 && "$rc3" -eq 2 ]] && grep -q -- '--lang needs a value' "$TMP/tv5.log" \
   && grep -q 'takes en, es or auto' "$TMP/tv6.log" && grep -q -- '--visibility needs a value' "$TMP/tv7.log"; then
  ok "text-scan: --lang or --visibility without a value, and --lang xx, exit 2 with a message"
else nope "text-scan: flag errors (rc $rc/$rc2/$rc3, see $TMP/tv5.log $TMP/tv6.log $TMP/tv7.log)"; fi

# humanize precision: one tell is noise (printed, exit 0); two distinct tells or one em dash is a finding
plain='We moved the billing job to a nightly run because the daytime one kept timing out on large accounts. It took two attempts. The first broke invoices for a day, so we rolled it back and added a dry run that prints the totals before anything is charged. Now support gets fewer tickets on the first of the month, and nobody has to watch the queue.'
printf '%s We leverage it.\n' "$plain" | "$FLOWKIT" text-scan - --lang en > "$TMP/ts7.log" 2>&1; rc=$?
printf '%s We leverage it to delve into usage.\n' "$plain" | "$FLOWKIT" text-scan - --lang en > "$TMP/ts8.log" 2>&1; rc2=$?
printf '%s We ran it once \xe2\x80\x94 it held.\n' "$plain" | "$FLOWKIT" text-scan - --lang en > "$TMP/ts9.log" 2>&1; rc3=$?
if [[ "$rc" -eq 0 && "$rc2" -eq 1 && "$rc3" -eq 1 ]] && grep -q 'x tier-1 word.*leverage' "$TMP/ts7.log" \
   && grep -q 'one isolated tell' "$TMP/ts7.log" && grep -q 'x text-scan: findings' "$TMP/ts8.log"; then
  ok "text-scan: a lone Tier 1 word prints and exits 0; two distinct tells or one em dash exit 1 (humanize precision)"
else nope "text-scan: precision rule (rc $rc/$rc2/$rc3, see $TMP/ts7.log $TMP/ts8.log $TMP/ts9.log)"; fi

# the frames the scanner counts are read from the references, named after the pattern tables (SKILL.md + patterns.md)
names_en="$({ awk '/^## Patterns to cut/,0' "$REPO_DIR/skills/humanize/SKILL.md"; cat "$REPO_DIR/skills/humanize/references/patterns.md"; } | grep '^| ' | cut -d'|' -f2 | sed 's/^ *//; s/ *$//' | tr '[:upper:]' '[:lower:]')"
names_es="$(grep '^| ' "$REPO_DIR/skills/humanize/references/spanish.md" | cut -d'|' -f2 | sed 's/^ *//; s/ *$//' | tr '[:upper:]' '[:lower:]')"
st_bad=""
for pair in "vocabulary:$names_en" "spanish:$names_es"; do
  f="${pair%%:*}"; names="${pair#*:}"
  kinds="$(python3 -I -c 'import sys; sys.path.insert(0, sys.argv[2]); import text_scan as t
print("\n".join(sorted({k for k, _ in t.structures(open(sys.argv[1], encoding="utf-8").read())})))' \
    "$REPO_DIR/skills/humanize/references/$f.md" "$REPO_DIR/scripts/lib")"
  [[ -n "$kinds" ]] || st_bad+=" $f:no-block"
  while IFS= read -r k; do
    [[ -z "$k" ]] && continue
    grep -qxF -- "$k" <<<"$names" || st_bad+=" $f:'$k'"
  done <<<"$kinds"
done
if [[ -z "$st_bad" ]] && ! grep -q 'STRUCTURE' "$REPO_DIR/scripts/lib/text_scan.py"; then
  ok "text-scan: structure frames live in the references' structures blocks, each named after a patterns-table row"
else nope "text-scan: structures drift from the tables:$st_bad"; fi

# review of #165: notes never stand in for a finding; a tier-2 cluster counts alone; a repeated
# Tier 1 word is still one tell; an unknown flag is a usage error
"$FLOWKIT" text-scan "$TV/README.md" --lang en > "$TMP/ts10.log" 2>&1; rc=$?
printf '%s It is a robust and seamless setup.\n' "$plain" | "$FLOWKIT" text-scan - --lang en > "$TMP/ts11.log" 2>&1; rc2=$?
printf '%s Ops can leverage it. Later the team will leverage logs as well, and support may leverage alerts.\n' "$plain" | "$FLOWKIT" text-scan - --lang en > "$TMP/ts12.log" 2>&1; rc3=$?
rc4=0; "$FLOWKIT" text-scan "$TV/README.md" --bogus > "$TMP/ts13.log" 2>&1 || rc4=$?
if [[ "$rc" -eq 0 && "$rc2" -eq 1 && "$rc3" -eq 0 && "$rc4" -eq 2 ]] && grep -q 'note: ' "$TMP/ts10.log" \
   && ! grep -q '^  x ' "$TMP/ts10.log" && grep -q 'x tier-2 cluster' "$TMP/ts11.log" \
   && [[ "$(grep -c 'x tier-1 word' "$TMP/ts12.log")" -eq 3 ]] && grep -q 'unknown flag: --bogus' "$TMP/ts13.log"; then
  ok "text-scan: notes alone exit 0, a tier-2 cluster alone exits 1, one Tier 1 word three times is one tell, --bogus exits 2"
else nope "text-scan: review cases (rc $rc/$rc2/$rc3/$rc4, see $TMP/ts10.log $TMP/ts11.log $TMP/ts12.log $TMP/ts13.log)"; fi

# #248: a dialogue line, a > quote and «» keep their dashes; straight and curly quotes mixed is a finding, consistent curly is not
cat > "$TS/dialogue.md" <<'MD'
# El encuentro

Ana llegó tarde a la estación. El tren ya se había ido y el andén estaba vacío, salvo por un hombre que leía el periódico bajo la única lámpara encendida.

—¿Sabe a qué hora pasa el siguiente? —preguntó ella.

—A las once —dijo él sin levantar la vista—. Si es que pasa.

El hombre dobló el periódico y repitió lo que decía el letrero: «último tren — 23:00».

Ana se sentó en la banca de enfrente y sacó el teléfono. No tenía señal. Pensó en caminar al pueblo, pero eran seis kilómetros de terracería y ya estaba oscuro. Se quedó.

> Las cosas que no se dicen pesan más — escribió su abuela en una carta que ella todavía guardaba.
MD
cat > "$TS/curly.md" <<'MD'
# Notes on the release

We shipped the new importer on Tuesday. It reads the “orders” export from the old system and writes the rows into the ledger, one per line, so nobody has to retype them by hand anymore.

The team called it “the bridge” during the sprint, and the name stuck. It doesn’t handle refunds yet; we’ll add them after the audit closes next month, once finance signs off on the mapping.
MD
sed 's/“orders”/"orders"/' "$TS/curly.md" > "$TS/mixed.md"
"$FLOWKIT" text-scan "$TS/dialogue.md" > "$TMP/ts-dlg.log" 2>&1; r1=$?
"$FLOWKIT" text-scan "$TS/mixed.md" > "$TMP/ts-mix.log" 2>&1
"$FLOWKIT" text-scan "$TS/curly.md" > "$TMP/ts-curly.log" 2>&1
if [[ "$r1" -eq 0 ]] && ! grep -q 'em dash' "$TMP/ts-dlg.log" && grep -q 'x mixed quotes' "$TMP/ts-mix.log" \
   && ! grep -q 'mixed quotes' "$TMP/ts-curly.log"; then
  ok "text-scan: dialogue, > quotes and «» keep their em dashes; mixed straight and curly quotes flagged, consistent curly clean"
else nope "text-scan: em dash carve-outs or quote mixing (see $TMP/ts-dlg.log, $TMP/ts-mix.log, $TMP/ts-curly.log)"; fi

# post formatting: math-letter bold, a pile of hashtags, symbol bullets and wall-to-wall '!' are
# tells; a few '!' in Spanish (¡...!), two hashtags, math variables, hex colours and ✅ status lines are not
cat > "$TS/post.md" <<'MD'
𝗕𝗶𝗴 𝗻𝗲𝘄𝘀 for our team today! We shipped the new billing flow after three months of work!

🚀 Faster invoices for every customer in the queue
- ⚡ Fewer support tickets about refunds this quarter
💡 A cleaner dashboard for the finance people

We could not have done it without the whole crew! Thanks to everyone who tested it late at night!
The next step is the mobile app, and we start on Monday with a small pilot group!
Stay tuned for more updates and follow the page to see what comes next!

#billing #saas #startup #fintech #product #growth #team #launch #mobile #engineering #3dprinting
MD
cat > "$TS/fiesta.md" <<'MD'
# La posada

¡Ya tenemos fecha! Nos vemos el sábado 20 en la casa de Lupe, a partir de las siete de la noche.
Cada quien trae un platillo y algo de tomar; la piñata la ponemos nosotros. Si no puedes llegar
temprano no pasa nada, la cena empieza como a las nueve. Los niños pueden ir disfrazados si quieren.
Para el intercambio el tope es de trescientos pesos, y el sorteo de nombres lo hacemos el martes por
el grupo. ¡Avisen si llevan a alguien más! Hay lugar para estacionar en la calle de atrás. #posada #2026
Sea 𝑥 el número de invitados y 𝑛 los platillos: con 𝑥 𝑦 = 20 y 𝑥𝑦𝑧 alcanza. Los colores del cartel son #fff, #c0392b,
#27ae60, #f1c40f, #2980b9, #8e44ad, #2c3e50, #d35400, #16a085, #7f8c8d y #bdc3c7.

✅ Lugar confirmado
✅ Piñata comprada
✅ Lista de invitados
MD
"$FLOWKIT" text-scan "$TS/post.md" > "$TMP/ts-post.log" 2>&1; rp=$?
"$FLOWKIT" text-scan "$TS/fiesta.md" > "$TMP/ts-fiesta.log" 2>&1; rf=$?
if [[ "$rp" -eq 1 ]] && grep -q 'math-letter bold' "$TMP/ts-post.log" && grep -q 'hashtag pile .*11 hashtags' "$TMP/ts-post.log" \
   && grep -q 'emoji or glyph bullets .*3 lines' "$TMP/ts-post.log" && grep -q 'note: exclamations' "$TMP/ts-post.log" \
   && [[ "$rf" -eq 0 ]] && ! grep -qE 'exclamations|hashtag|glyph bullets' "$TMP/ts-fiesta.log"; then
  ok "text-scan: math-letter bold, 10+ hashtags, symbol bullets and '!' density are tells; a Spanish note with two '¡!' and two tags is not"
else nope "text-scan: post formatting wrong (rc=$rp/$rf, see $TMP/ts-post.log $TMP/ts-fiesta.log)"; fi

# chatbot residue and pitch hooks flag in both languages; the same words in ordinary use, and sign-offs, do not
cat > "$TS/pitch.md" <<'MD'
Certainly! Here are the results of the billing migration this quarter.
Whether you're a solo founder or a large finance team, the new export saves hours. Look no further than the ledger view.
Imagine a world where invoices reconcile themselves overnight. As an AI, I cannot see your account. And honestly? It works.
To recap, the export runs nightly and the totals match the ledger.
Would you like me to draft the email for the team?
MD
cat > "$TS/plain.md" <<'MD'
Whether you are right or wrong matters less than whether the test passes. I asked Sam if he would like me to drive.
Of course the build failed again on Tuesday, so we reran it. Honestly, the old script was fine until the vendor changed
the format. Moreover, the cache was cold. Would you like me to send the file? The team wanted a recap of the incident,
so Ana wrote one on Friday with the timeline and the fix. She works as an AI engineer now. Whether you're on Linux or
macOS, run make install. I'll send a note to recap the meeting. Llama, as an AI language model, is trained on text.
Of course! Here's the file. I hope this helps, and feel free to reach out. Would you like me to send the file?
MD
cat > "$TS/gancho.md" <<'MD'
¡Claro! Aquí tienes algunos ejemplos de la migración de facturación de este trimestre.
Ya seas principiante o experto, la nueva exportación te ahorra horas. No busques más.
Imagina un mundo donde las facturas se concilian solas. Como modelo de lenguaje, no puedo ver tu cuenta. Y sinceramente, funciona.
Para recapitular, la exportación corre cada noche. Espero que te sea útil.
¿Te gustaría que te lo redacte para el equipo?
MD
cat > "$TS/casa.md" <<'MD'
Además, la posada es el sábado y realmente queremos que vengan todos. La clave del portón la tiene Lupe.
Claro que llevamos piñata, ya la compramos el martes. ¿Te gustaría que pasemos por ti? Si alguien no puede
llegar temprano no pasa nada: la cena empieza a las nueve y hay lugar para estacionar en la calle de atrás.
En la oficina usamos Ollama como modelo de lenguaje local. ¡Claro! Aquí tienes el archivo. No dudes en escribirme.
Espero que te sea útil. ¿Te gustaría que pasemos por ti?
MD
for f in pitch plain gancho casa; do "$FLOWKIT" text-scan "$TS/$f.md" > "$TMP/ts-$f.log" 2>&1; done
pk="$(grep -cE 'chatbot / reasoning artifact|pitch hook|throat-clearing|summary-recap' "$TMP/ts-pitch.log")"
gk="$(grep -cE 'artefacto de chatbot|gancho de venta|carraspeo|cierre recap' "$TMP/ts-gancho.log")"
if [[ "$pk" -eq 8 && "$gk" -eq 8 ]] && grep -q '^ok' "$TMP/ts-plain.log" && grep -q '^ok' "$TMP/ts-casa.log"; then
  ok "text-scan: chatbot residue, pitch hooks, 'and honestly' and 'to recap' flag in en and es; ordinary uses do not"
else nope "text-scan: phrases wrong (en $pk/8, es $gk/8, see $TMP/ts-pitch.log $TMP/ts-plain.log $TMP/ts-gancho.log $TMP/ts-casa.log)"; fi

# social posts: broetry, announcement openers, hot-take frames and engagement bait, en and es; a doc of short sections is not broetry
cat > "$TS/bro.md" <<'MD'
I'm thrilled to announce that I'm starting a new role on Monday.

Three years ago I got rejected from this exact company.

I almost gave up.

But I kept building.

Every weekend. Every late night.

Unpopular opinion: rejection is a gift.

It shows you what to fix.

And it makes the win taste better.

Follow me for more stories like this. ♻️ Repost if this helped someone.
MD
cat > "$TS/bro-es.md" <<'MD'
Me emociona anunciar que empiezo un nuevo trabajo el lunes.

Hace tres años me rechazaron en esta misma empresa.

Casi me rindo.

Pero seguí construyendo.

Cada fin de semana. Cada noche.

Opinión impopular: el rechazo es un regalo.

Te muestra qué arreglar.

Y hace que la victoria sepa mejor.

Sígueme para más historias así. Comparte si te sirvió.
MD
{ printf '# Setup\n\nInstall the CLI with the package manager of your platform and check the version it prints.\n'
  for h in Config Run Logs Upgrade Remove Help License; do printf '\n## %s\n\nSee the %s notes in the wiki.\n' "$h" "$h"; done
  printf '\nWe are proud to share our results with the board. Estamos felices de compartir la mesa. Put the bottle in the bin \xe2\x99\xbb\xef\xb8\x8f.\n'
  fence="$(printf '\140\140\140')"
  for s in Intro Next Then Done Also Later More Last; do printf '\n%s step.\n\n%ssh\nmake %s\n%s\n\n- item\n' "$s" "$fence" "$s" "$fence"; done
  for i in 1 2 3 4 5; do printf '\n**How do I reset step %s?**\n\nOpen settings and press reset.\n\nAna: Did run %s pass?\n\nLuis: Yes, it passed.\n' "$i" "$i"; done; } > "$TS/sections.md"
L='The team ships the billing export next week, and finance already tested it against two months of real invoices.'
printf 'Thrilled to announce that I joined a new team this month. %s\n\nRepost \xe2\x99\xbb\xef\xb8\x8f if this helped. Follow for more stories. Share this if it helped.\n' "$L" > "$TS/bait.md"
printf 'Feliz de anunciar que me uno a un nuevo equipo este mes, después de muchas entrevistas en tres ciudades distintas del país. El equipo construye la exportación de facturas y ya la probó con dos meses de datos reales.\n\nEncantado de compartir una noticia más. Comparte este post si te sirvió.\n' > "$TS/bait-es.md"
for f in bro bro-es sections bait bait-es; do "$FLOWKIT" text-scan "$TS/$f.md" > "$TMP/ts-$f.log" 2>&1; done
bk="$(grep -cE 'announcement opener|one-line paragraphs|colon reveal|engagement-bait closer' "$TMP/ts-bro.log")"
ek="$(grep -cE 'anuncio emocionado|one-line paragraphs|revelación con dos puntos|cierre engagement-bait' "$TMP/ts-bro-es.log")"
if [[ "$bk" -eq 5 && "$ek" -eq 5 ]] && grep -q '^ok' "$TMP/ts-sections.log" && ! grep -q 'one-line' "$TMP/ts-sections.log" \
   && [[ "$(grep -c '^  x' "$TMP/ts-bait.log")" -eq 4 && "$(grep -c '^  x' "$TMP/ts-bait-es.log")" -eq 3 ]]; then
  ok "text-scan: broetry, announcement openers, hot-take frames and engagement bait flag in en and es; short sections, code steps, FAQ questions, speaker turns, 'proud to share our results' and a lone recycling sign do not; subjectless openers and bait variants count"
else nope "text-scan: social register wrong (en $bk/5, es $ek/5, see $TMP/ts-bro.log $TMP/ts-bro-es.log $TMP/ts-sections.log $TMP/ts-bait.log $TMP/ts-bait-es.log)"; fi
