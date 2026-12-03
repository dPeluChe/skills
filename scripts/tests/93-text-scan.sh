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
m="$(missing_lines "$TMP/ts1.log" 'lang es' 'x em dash' 'x contraste binario' 'x escalada aditiva' 'x carraspeo' 'x remate' \
  'x tier-1 word' 'llevar al siguiente nivel' 'x tier-2 cluster' 'rule of three' "open with 'nuestra'" 'score: ')"
if [[ "$rc" -eq 1 && -z "$m" ]]; then ok "text-scan: Spanish slop shows its frames, tier words from the skill's lists, triads and openers"
else nope "text-scan: Spanish slop not caught (rc=$rc, missing:$m, see $TMP/ts1.log)"; fi

"$FLOWKIT" text-scan "$TS/human.md" > "$TMP/ts2.log" 2>&1; rc=$?
if [[ "$rc" -eq 0 ]] && grep -q 'score: 100/100' "$TMP/ts2.log"; then ok "text-scan: plain human Spanish is clean and scores 100"
else nope "text-scan: human text flagged (rc=$rc, see $TMP/ts2.log)"; fi

sed 's/precio/pr\xe2\x80\x8becio/; s/clientes pequeños/clientes p\xd0\xb5queños/' "$TS/human.md" > "$TS/evasion.md"
"$FLOWKIT" text-scan "$TS/evasion.md" > "$TMP/ts3.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && grep -q 'invisible character U+200B' "$TMP/ts3.log" && grep -q 'look-alike letter' "$TMP/ts3.log"; then
  ok "text-scan: zero-width characters and look-alike letters are findings, not fixes"
else nope "text-scan: evasion residue missed (rc=$rc, see $TMP/ts3.log)"; fi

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
