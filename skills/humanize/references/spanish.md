# Writer, Spanish reference (load for any Spanish or Spanglish draft)

All Spanish-specific material lives here so it stays complete: the tiered ban-list, the pattern
examples that mirror the English patterns (SKILL.md and `patterns.md`), the spoken hedges to
keep, and the detect fixture. The skill body stays English; this file carries the Spanish. Keep it at parity
with the English lists, not at half their weight, since Spanish is the most-used language here.

The rules are the same as the English body: apply the clusters rule, cut every em dash in the
author's own prose (dialogue keeps the raya, `em-dash.md`), and never
translate or switch the draft's language. Mixed Spanish and English (Spanglish technical writing)
is the voice, not a tell.

## Contents

- Ban-list por tiers
- Spoken hedges to keep when they carry real uncertainty
- Pattern examples (mirror of the English patterns table)
- Before/after (galería en español)
- Detect fixture, español

## Ban-list por tiers

**Why Spanish tiers differ from English.** English slop has its own detectable vocabulary
(delve, tapestry) that a human rarely types unprompted. Spanish slop reuses words that already
existed in ordinary prose (impulsar, abordar, integral), so a single Spanish word is a weaker
signal than its English counterpart. Two consequences: (1) the word list is secondary here, the
**structural patterns below carry more weight** (they do not depend on vocabulary); (2) the
co-occurrence threshold is **higher** than in English. Read "Tier 2" as **3 or more per
paragraph** in Spanish, not 2, and lean on structure before reaching for the list.

The `tiers` blocks are read by `flowkit text-scan` as written: `~term (note)` is judgment only (the
scanner skips it, the note decides), `word*` matches its inflections, `cluster: N` is the Tier 2
threshold per paragraph. Edit the block, not a copy of it.

**Tier 1, marcar con una sola aparición:**
```tiers
tier1: sumergirse en, adentrarse en, foment*, aprovechar el potencial, un antes y un después,
  tapiz, panorama en constante evolución, es un testimonio de, pone de relieve, sin precedentes,
  revolucion*, allanar el camino, de vital importancia, abrir un abanico de posibilidades,
  llevar al siguiente nivel, en la era de
```

**Tier 2, marcar solo con 3 o más por párrafo:**
```tiers
cluster: 3
tier2: robusto, ~sólido (figurative), vanguardista, de vanguardia, vibrante,
  juega un papel crucial, multifacético, meticuloso, desbloque*, de la mano de,
  ~fluido (=seamless), holístico, dinámico, ~innovador (as filler), sinergia
```

**Tier 3, solo juicio** (text-scan nunca los marca; pesan solo dentro de un cluster):
```tiers
tier3: ~clave (as universal adjective), esencial, poderoso, garantizar, mejorar, fundamental,
  significativamente, eficiente, potenciar, impulsar, abordar, integral, además, realmente,
  asimismo, verdaderamente
```
"Potenciar", "impulsar", "abordar" and "integral" are
**ordinary Spanish** ("impulsar un proceso", "abordar un tema", "una parte integral"): they are
a tell only inside a real cluster, never on their own. `integral` in particular is usage-bound,
figurative filler versus literal, which a by-word list cannot tell apart, so it never flags alone.
"Además", "realmente" and "clave" are everyday Spanish at a rate English "moreover" is not, and so
are the paired `¡...!`: they weigh only inside a cluster, never as a finding of their own.

**A menudo vacías** (Tier 1 cuando abren o rellenan):
```tiers
empty: cabe destacar, es importante mencionar, hoy en día, en la actualidad, en el mundo de,
  la realidad es que, a fin de cuentas, en definitiva, no es casualidad que, dicho esto,
  en última instancia, sin lugar a dudas, de manera eficaz, en el corazón de, es innegable que
```

## Spoken hedges to keep when they carry real uncertainty

"creo que", "la verdad", "capaz", "medio", "más o menos". Keep them when they carry genuine
uncertainty or spoken rhythm, cut them when they are filler. (English equivalents: just, maybe.)

## Pattern examples (mirror of the English patterns table)

Each maps to a row of the English table. Same fix applies.

| Patrón | Ejemplo | Fix |
|---|---|---|
| Contraste binario | "No es X. Es Y." | Afirmar Y directo |
| Escalada aditiva | "no solo X, sino también Y" | Una sola afirmación, o dos frases planas |
| Listado negativo | "No es un X. No es un Y. Es un Z." | Decir Z |
| Revelación con dos puntos | "Lo mejor: aprende solo." | Frase plana |
| Carraspeo | "Seamos honestos..." | Cortar, ir al punto |
| Falsa revelación | "Lo que nadie te dice..." | La afirmación va sola |
| Falsa agencia | "los datos nos dicen", "el mercado premia" | Nombrar al humano: quién decidió |
| Análisis superficial | gerundio colgante: "...reflejando su compromiso" | Explicar el mecanismo real o cortar |
| Puffery de importancia | "marca un hito" | Dar el hecho, el lector juzga |
| Atribución weasel | "los estudios demuestran" | Nombrar la fuente o cortar |
| Verbo falso-fuerte | "funge como un eje central" | "es"/"tiene" o el verbo concreto |
| Rango falso | "desde startups hasta empresas" sin escala real | Dar el rango real o quitarlo |
| Ciclado de sinónimos | el agente, el asistente, la herramienta | Repetir la palabra clara |
| Regla de tres | "rápido, seguro y escalable" (siempre 3) | Dejar solo lo que se gana su lugar |
| Fragmentación dramática | "Eso es todo. Así de simple." | Frases completas |
| Cierre falso-profundo | metáfora de cierre, frase mic-drop | BORRAR, cerrar en el último dato concreto |
| Cierre recap | "En conclusión..." | Cerrar en el takeaway o siguiente paso |
| Anáfora / pares espejo | "El primero... El segundo..." | Variar la forma o unir |
| Pivote de transformación | "X se convierte en Y" (también en headings) | Decir qué pasó de verdad |
| Optimismo forzado | "El futuro es prometedor" | Cerrar en un hecho o siguiente paso |
| Lección moral automática | "si algo aprendimos es que..." | Borrar, la historia lo dice sola |
| Analogías históricas apiladas | "Apple no construyó Uber. Facebook no construyó Spotify..." | Argumentar por sus méritos |
| Sicofancia | "¡Excelente pregunta!" | Cortar, responder directo |
| Cierre engagement-bait | "¿Tú qué opinas? Cuéntame en comentarios" | Borrar salvo que el autor sí quiera el CTA |
| Pila de hedges | "podría llegar a considerarse" | Un hedge máximo, o comprometerse |
| Artefacto de chatbot | "En este artículo veremos...", "¡Claro! Aquí tienes...", un "¿Te gustaría que...?" al cerrar | Borrar |
| Anuncio emocionado | "Me emociona anunciar...", "Estoy feliz de compartir..." | Empezar por lo que pasó |
| Gancho de venta | "Ya seas principiante o experto, ...", "No busques más", "Imagina un mundo donde..." | Nombrar al lector y la cosa; empezar ahí |

The patterns text-scan counts in Spanish (block format in `vocabulary.md`):
```structures
contraste binario: \bno es (?:solo|sólo|solamente|simplemente) [^.!?\n]{1,50}[,.;]\s*es\b
contraste binario: \bno es [^.!?\n,]{1,40}, es (?:un|una|el|la)\b
escalada aditiva: \bno (?:solo|sólo|solamente)\b[^.!?]{1,80}\bsino (?:también|que)?\b
carraspeo: (?:^|(?<=[.!?]\s))(?:la verdad es que|lo cierto es que|vamos a sumergirnos|te cuento algo|aquí está la clave|y sinceramente[?,])
revelación con dos puntos: (?:^|\n)(?:lo mejor|la clave|el truco|el secreto|el resultado|la trampa|la buena noticia|opinión impopular):\s
cierre recap: \b(?:en conclusión|en resumen)\b|(?:^|(?<=[.!?]\s))para recapitular[,:]
optimismo forzado: \bel futuro es prometedor
cierre falso-profundo: \by eso lo cambia todo
artefacto de chatbot: (?:^|(?<=[.!?]\s))¡(?:claro|por supuesto|desde luego)! aquí (?:tienes|está|están) (?:un|una|unos|unas|algunos|algunas|el|la|los|las|tu|tus) (?:\w+ )?(?:resumen|resúmenes|versión|versiones|borrador|borradores|lista|listas|desglose|ejemplo|ejemplos|explicación|esquema|propuesta|propuestas|respuesta|resultado|resultados)\b|(?:^|(?<=[.!?]\s))como (?:modelo de lenguaje|(?:una )?inteligencia artificial), (?:no |yo |puedo |debo )|¿te gustaría que (?:(?:te|le|les|se) )?(?:(?:lo|la|los|las) )?(?:redacte|escriba|reescriba|resuma|amplíe|genere|cree|explique|profundice|prepare un esquema)\b[^\n?]*\?\s*\Z
anuncio emocionado: (?:^|(?<=[.!?]\s)|¡)(?:me|nos) (?:emociona|complace|enorgullece|alegra) (?:mucho )?(?:anunciar|compartir (?:que|la noticia|una noticia|un nuevo|una nueva))\b|(?:^|(?<=[.!?]\s))(?:(?:estoy|estamos) )?(?:muy |súper )?(?:emocionad[oa]s?|orgullos[oa]s?|feliz|felices|encantad[oa]s?) de (?:anunciar|compartir (?:que|la noticia|una noticia|un nuevo|una nueva))\b
cierre engagement-bait: \bsígueme para más\b|\bcomparte (?:este post |esto )?si (?:te sirvió|te ayudó|te fue útil)\b|♻️?\s*comparte\b
gancho de venta: (?:^|(?<=[.!?]\s))ya seas (?:un |una )?[^.!?\n,]{1,40} o (?:un |una )?[^.!?\n,]{1,40},|\bno busques más\b|\bimagina un mundo (?:donde|en el que)\b
```

## Before/after (galería en español)

**Contraste binario**
- antes: "El problema no es el código. Es el proceso." despues: "El proceso falla antes que el código."

**Revelación con dos puntos**
- antes: "Lo mejor de todo: se configura solo." despues: "Se configura solo."

**Carraspeo**
- antes: "Seamos honestos: nadie lee la documentación." despues: "Nadie lee la documentación."

**Análisis superficial (gerundio colgante)**
- antes: "El módulo genera reportes automáticos, reflejando nuestro compromiso con la eficiencia." despues: "El módulo genera reportes automáticos: el cierre de mes pasó de dos días a una tarde."

**Puffery de importancia**
- antes: "Este lanzamiento marca un hito en la historia del estudio." despues: "Es el primer producto del estudio con clientes pagando desde el día uno."

**Atribución weasel**
- antes: "Los estudios demuestran que los equipos pequeños entregan más rápido." despues: "Los últimos tres proyectos salieron en menos de seis semanas con dos personas."

**Verbo falso-fuerte**
- antes: "La plataforma funge como un eje central para la gestión de clientes." despues: "La plataforma junta clientes, propuestas y cobranza en un solo lugar."

**Proteger el dato concreto**
- antes: "La integración mejoró notablemente la eficiencia operativa." despues: "La integración recortó el deploy de 40 minutos a 4."

**Cierre falso-profundo**
- antes (cierre): "...porque al final, construir software es construirse a uno mismo." despues: borrar, cerrar en el último dato concreto o siguiente paso.

**Cierre recap**
- antes: "En conclusión, como hemos visto, el módulo ofrece ventajas claras..." despues: cerrar en el takeaway: "Siguiente paso: conectar el registro de URLs al snapshot semanal."

**Pivote de transformación**
- antes: "El proyecto se convirtió en algo más que código: se convirtió en una filosofía." despues: "El proyecto terminó con 12 clientes activos."

**Pila de hedges**
- antes: "Podría llegar a considerarse una posible mejora en ciertos casos." despues: "Mejora los casos donde hay más de 10 usuarios."

## Detect fixture, español

Pegar en modo detect, esperar exactamente estos hallazgos.

> Seamos honestos: este lanzamiento no es una actualización más. Es un antes y un después. La plataforma funge como un eje central que pone de relieve nuestro compromiso con la innovación, impulsando la eficiencia y fomentando una cultura de datos. Los estudios demuestran que la visibilidad es clave. ¿Lo mejor de todo? Se configura sola. Rápida. Simple. Potente. Eso es todo.

Hallazgos esperados: carraspeo ("Seamos honestos"), contraste binario ("no es una actualización más. Es..."), vocabulario prohibido y verbo falso-fuerte ("un antes y un después", "funge como", "pone de relieve", "impulsando", "fomentando", "clave"), análisis superficial (gerundios de compromiso), atribución weasel ("Los estudios demuestran"), falsa revelación y fragmentación dramática ("¿Lo mejor de todo?...", "Rápida. Simple. Potente. Eso es todo.").
