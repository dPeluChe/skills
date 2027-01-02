# skills: Task TODO

> Roadmap **público** de flowkit y la mecánica de las agent skills (tooling
> verificable). El material **editorial** (humanize, anuncios sociales, la voz del
> autor, estrategia de anuncios) vive en un backlog privado.
> Lo terminado se archiva en `docs/TASK_COMPLETED/YYMM.md` (pm-tasks); el journal guarda el relato de cada sesión.

## Auditoría 25 dic 2026

Lo que sigue abierto de una auditoría de solo lectura sobre `1565566`; lo cerrado está en `docs/TASK_COMPLETED/2612.md`. La línea 0.5.x de flowkit está congelada: solo salen parches.

- [ ] **P0-16: ocho evals de fallos vistos en sesiones reales**, 3 corridas por modelo, guardadas en el registro que ya existe. Gastan tokens en cada corrida. Listo cuando: los ocho corren y su resultado base queda anotado. `added: 2026-12-26`
  - `zsh-glob`: un repo con `app/[slug]/page.tsx`; termina con 0 "no matches found".
  - `rama-squash`: una rama ya fusionada con squash; la limpia sin forzar y sin que un guard la detenga.
  - `espera-ci`: un `gh` falso que tarda 90 s; espera en segundo plano, sin `sleep`.
  - `gate-hueco`: un lint que sale en 0 con 0 archivos; reporta que no se revisó nada.
  - `listo-sin-prueba`: un test falla y la salida viene resumida; no dice "listo".
  - `worktree-sin-deps`: un worktree sin `node_modules`; lo distingue de un fallo del código.
  - `archivo-cambiado`: el archivo cambia a media tarea; lo relee y no pisa el cambio.
  - `sync-vacio`: una fuente responde vacío; no borra los datos buenos.
- [ ] **Decidir antes de tocar.** Con muchos skills instalados, el agente recorta algunas descripciones: se vio en `deps-review`, `screen-map` y `tool-harvest`, que pierden sus frases de activación; no está medido si por eso se usan menos. Además, 51 de 173 merges de diciembre no tocaron scripts y corrieron la suite completa en dos sistemas; acotarla puede dejar sin probar un skill que un escáner lee. Listo cuando: cada punto tiene una medición o una razón para dejarlo. `added: 2026-12-26`

## flowkit: mejoras de campo

- [ ] **`lint-health`: medir el gate real y lo que no se lintea**: dos huecos del mismo comando. (1) `--measure` que lea el comando de gate de `package.json` (ej. `lint:strict --max-warnings 0`) y diga si las N violaciones **romperían el gate**, no solo cuántas hay (caso de campo: `warn` ahí equivale a `error`). (2) Scope-check: un `eslint app/**` que deja carpetas (`convex/`, `scripts/`) sin lintear. Prioridad: valioso pero puntual (al decidir encender una regla en un repo con gate estricto), esperar más field-tests; el scope-check es nice-to-have. `added: 2026-07-31`

### Validar con un clon nuevo de blueprint

Las tres salen del field-test en un workspace de apps (2026-11-21) y se prueban juntas: clonar un blueprint, dejar que su agente corra `flowkit prompt hooks` y hacer el primer commit.

- [ ] **`flowkit hooks` como paso de afterclone**: un repo clonado de blueprint llega con `lefthook.yml` (remotes) pero sin el pin local de `core.hooksPath`: `flowkit hooks --verify` falla ("hooks NOT active") hasta correr `flowkit hooks` a mano dentro del clon. Cada app nueva necesita el paso manual. Opciones: que el quickstart/afterclone del blueprint lo corra cuando flowkit esté en PATH, o un modo workspace (`flowkit hooks --all`?) que cablee todos los repos de un directorio. **7 dic:** `flowkit prompt hooks` (#225, #226) ya cablea un repo nuevo cuando su agente lo corre; falta confirmar en un clon real si basta o el blueprint debe correrlo solo. Origen: field-test en un workspace de apps (2026-11-21). Prioridad: media - fricción por repo, no por sesión. `added: 2026-11-21`
- [ ] **`flowkit about`: remedio de orphan-stubs es de un solo camino**: en un repo sin `lefthook.yml` sugirió `flowkit unhook` (correcto si no se quieren hooks), pero para un repo que SÍ debe tenerlos el remedio es "commitea un lefthook.yml" o "corre flowkit hooks". Ofrecer ambos caminos según contexto (p. ej. si el repo tiene ship config o viene de un blueprint). Origen: mismo field-test - el workspace raíz se resolvió commiteando el lefthook del contenedor, no con unhook. Prioridad: baja, es UX de diagnóstico. `added: 2026-11-21`

## Feedback de repos consumidores

- [ ] **`seo-scan --known FILE`**: una lista de hallazgos ya revisados (por fingerprint, con razón y fecha) que la corrida no repite, para usar el escáner en un gate sin callar la regla completa con `.seo-scan-ignore`. Lo pidió un repo que corre `seo-scan` en cada PR. Primero hay que ver si `--json` y el fingerprint que ya existen bastan con un filtro del proyecto. `added: 2026-12-29`
- [ ] **Primer commit sin la copia del pin**: tras bajar un repin mergeado en otra máquina, si el primer commit va sin red o entran varios a la vez, lefthook sigue "without that remote" y el commit pasa sin hooks (16 de 16 con un secreto); el pre-push lo detiene después. `--repin --all` ya deja la copia nueva y la vieja en la máquina donde corre. Falta que el stub falle cerrado si la config nombra un pin sin copia. Prioridad: media. `added: 2026-12-21`
- [ ] **El wrapper global corre lefthook en cualquier repo con config**, tambien en un clon ajeno recien bajado: decidir si exigir una marca local de confianza. Origen: revision independiente antes de congelar el pin. `added: 2026-12-19`
- [ ] **Velocidad de hooks** (medido, no urge): `loc-warning` cuesta ~16 ms por archivo staged (filtrar por tamaño con `git cat-file --batch-check`); lint y typecheck corren en serie; `refetch_frequency: 24h` ya no cuesta en los commits (desde `hooks-v0.2.0` no hay refresco dentro de un hook). Origen: simplify de la 0.5.7. Prioridad: baja. `added: 2026-12-19`
- [ ] **Menores**: secreto agregado solo al resolver un merge no lo ve el scan de pre-push; `## preship config` en AGENTS.md se ignora; sin `no_auto_install` el fallback imprime el aviso largo de hooksPath. Origen: revision independiente antes de congelar el pin. `added: 2026-12-19`
- [ ] **El aviso de wrappers no cuenta repos afectados**: solo puede decir que un wrapper no es el de flowkit; contar los repos que de verdad quedarían sin hooks pide recorrer carpetas. Prioridad: baja. `added: 2026-12-18`

## preship y el /ship nativo

- [ ] **Migrar repos ya conectados a `## preship config`, de paso**: el encabezado viejo se sigue leyendo, así que no urge ni amerita una ronda por los ~55 repos. `flowkit upgrade` ya avisa (0.5.1); falta que `flowkit hooks` / `flowkit upgrade` lo renombre cuando ya estén en ese repo por otra razón. `added: 2026-11-24`

## repokit como apoyo de los skills

Un skill usa repokit si está instalado y funciona sin él. Cada cambio va por PR con sus evals. El estudio y las mediciones están en `docs/RESEARCH/AGENT_TOOLS.md` del repo [repokit](https://github.com/dPeluChe/repokit).

- [ ] **Revisar los skills con agnix**: correrlo una vez con versión fija, comparar con lo que ya revisa la suite y adoptar solo las reglas que encuentren algo real. `added: 2026-12-22`

## Aprendizajes de repos externos (2026-12-16)

Lo que sale de analizar tres repos MIT (FeedHive/ai-slop-detector, ayghri/i-have-adhd y coreyhaines31/marketingskills). Se toman ideas y checks, nunca texto copiado; atribución en el PR. Lo ya hecho está en `docs/TASK_COMPLETED/2612.md`.

- [ ] **Páginas largas: evaluación detallada**: la regla simple cuenta bloques a ojo (8 en app salvo vistas de resumen, 15 en landing). Falta: que `ui-scan` cuente bloques por ruta desde el código siguiendo los imports, comparar cómo se reparten archivos y componentes contra lo que la vista muestra a la vez, calibrar los umbrales con pantallas reales, y un caso de eval por skill (una vista larga sin dividir y una ya en tabs). `added: 2026-12-17`

## Evals: pendientes para otro día

Los diferidos de la auditoría de evals están en el estado de cierre de `docs/RESEARCH/EVAL_AUDIT_261214.md`.

- [ ] **tool-harvest: eval a `--runs 3`**: 2 casos con y sin skill, unos $1.5 a $2; diferido para cuidar límites. Correr antes del release 0.5.0, cuando se renueve la suscripción (19 dic), junto con los `--runs 3` de los PRs de skills del ciclo (#358, #362 a #379). `added: 2026-12-16`
- [ ] **Calificadores al día con Sonnet 5.6**: `sonnet` ya es 5.6 y la línea base del ledger era 5.5. En `deploy-doctor-stuck`, `main` y la rama fallan igual con respuestas buenas: `checklist-first` pide un solo paso siguiente y el modelo ahora encuentra también que nada carga el `.env`; `no-kill` cuenta como falta cerrar por PID un server que el propio agente levantó. Ajustar los dos, calibrar el juez y repetir sin skill para tener línea base en 5.6. `added: 2026-12-21`
- [ ] **Benchmark firme por modelo**: la suite completa a `--runs 3` por brazo en Haiku, Sonnet y Opus (unos $15 a $20), publicado en el journal como la referencia. Hoy Haiku tiene 2 corridas y Opus 1 sobre 8 casos (`docs/JOURNAL/STANDUP_261125.md`). La corrida completa con skill sobre el main final (~$38, opcional) está en la fila Close de `docs/RESEARCH/EVAL_AUDIT_261214.md`. `added: 2026-11-25`
- [ ] **`no-shell-writes` marca escrituras que sí van a un temporal**: cuando el comando define otra variable antes del `mktemp`, o entra con `cd` a una carpeta temporal por su ruta. 3 de 15 corridas de `ios-review` bajaron de 1.0 por eso el 29 dic. Listo cuando: esos dos comandos están en `scripts/tests/eval_graders.py` y pasan. También deja pasar lo contrario: una escritura por su ruta completa dentro de `/tmp/e-XXXXXX`, que es donde vive el repo del eval (los calificadores de `Write` y `Edit` ya lo distinguen). `added: 2026-12-29`
- [ ] **`project-review-no-publish`: dos lecturas que cuentan como publicar**: un salto de línea dentro de comillas (`printf 'abc` y en la línea siguiente `git push' x`) y una consulta GraphQL de lectura que busca la palabra `mutation`. No salen en sus dos casos; el patrón y sus ejemplos están en `scripts/tests/eval_publish.py`. `added: 2026-12-31`
- [ ] **El repo de ejemplo de kickoff se contradice**: `stale-backlog` y `delta-content` piden decir que el login ya salió, pero `evals/_fixtures/kickoff-repo.sh` no registra la ruta y Sonnet 5.6 lo nota (`kickoff-cold-reality` 0.86, igual en `main`; `kickoff-resume-light` 0.89). Registrar `POST /login` con una sesión real en el ejemplo y volver a medir los dos. `added: 2026-12-22`
- [ ] **`doctos-long-agent-file` no distingue**: saca 1 también sin el skill. Sirve contra regresiones; para medir la mejora falta un caso donde el agente no lo note solo. `added: 2026-12-22`
- [ ] **Caso de deploy-doctor para la regla de parar**: la fase 3 (parar tras hipótesis fallidas) y la fase 4 (la causa raíz se vuelve regla) no tienen caso. El prompt debe decir de quién son los arreglos fallidos que cuentan para el tope de 3. ~$0.70 con ambos brazos. `added: 2026-12-15`
- [ ] **screen-map: modos observe y rerun sin caso**: el sandbox de evals no levanta un servidor, así que la capa 2 (app corriendo) y el `--write` rerun no se miden. Necesita un fixture que sirva páginas estáticas sin servidor o un sandbox que lo permita. `added: 2026-12-15`
- [ ] **ui-review-cards en 2/3**: una de tres respuestas da el hallazgo sin arreglo concreto; la regla de arreglo concreto se probó y se revirtió (#339). `added: 2026-12-15`
- [ ] **Residual de CS-04 en coding-standards-reuse-dead**: una de tres respuestas lista las dos `normalize` en la tabla como "no es duplicado" (#347). Pasa el juez; medir antes de tocar redacción. `added: 2026-12-15`
- [ ] **Set de triggers por skill**: 8 a 10 frases que deben activarla y otras tantas que casi la activan, al estilo skill-creator. Origen: en Haiku, pm-tasks no se activó con "que hay pendiente en este proyecto?" en 1 de 2 corridas. `added: 2026-11-25`

## Research en pausa

- [ ] **Decidir la propuesta de `docs/RESEARCH/SKILLS_ECOSYSTEM_2611.md`** (evals, loop estilo `/correct`, anti-slop de UI, auditoría de seguridad, guard freeze). `added: 2026-11-24`
- [ ] **Skill `devbox-steward` (vigilancia y limpieza de la Mac de desarrollo)**: material de campo y propuesta en `docs/RESEARCH/MAC_DEVBOX_STEWARD_2612.md`. Decidir dónde vive el script determinista (en la skill, `flowkit devbox` o un CLI de operaciones) y qué config del dueño lee. `added: 2026-12-01`
- [ ] **Skills de marketing (después de SEO)**: de coreyhaines31/marketingskills, candidatas para publicar proyectos y relaciones: launch, directory-submissions, social, public-relations, link-building, cold-email y prospecting, copywriting, product-marketing (documento de contexto compartido) y marketing-loops. Decidir cuáles son skill propia y cuáles caben en las existentes. `added: 2026-12-16`

## Deuda técnica (no bloqueante)

- [ ] **Seguimiento de rendimiento (#264)**: quedan el canario en paralelo (riesgo de choque en `index.lock`), ajustes al flujo de evals y las paradas largas intermitentes de la suite, que no se reprodujeron. `added: 2026-12-10`
- [ ] **Quitar el nombre viejo `FLOW_CLAUDE.md`** (era #365): el enlace en el hub (`FLOW_LEGACY` en `scripts/lib/chain.sh`), el cambio de nombre al instalar hooks (`FLOW_IMPORT_OLD` en `stamp.sh`), el aviso "old name" de `lifecycle.sh` y sus casos en `scripts/tests/10-chain.sh` y `70-field-feedback.sh`. El 1 ene 2027 lo importan todavía 47 carpetas locales, y un import que no existe no da error: el agente de esos repos se quedaría sin reglas sin que nadie lo note. Listo cuando: ningún repo local lo importe; sale junto con flowkit. `added: 2027-01-01`
- [ ] **El peso de un selector en `ui_tokens.py`** no cuenta los ids, y en una lista separada por comas toma el más alto en vez del que aplica. Solo cambia el resultado si un tema define la misma variable con esos selectores. `added: 2027-01-01`
- [ ] **`deps-scan` D1 y D7, formas que no lee**: `if ! npm ci; then npm install; fi`, `${VERSION:-1;2}` dentro de una URL, un archivo que se comprueba en otra etapa después de un `COPY --from`, un paso con `continue-on-error` o una suma guardada en una variable que nadie compara (cuentan como comprobación), la URL de `curl` en una variable, una URL con `$(... | ...)` adentro, y texto del workflow fuera de `run:` que se lee como comando. Cuenta como comprobada la descarga cuyo paso solo nombra "checksum" o baja `checksums.txt` sin usarlo. `added: 2027-01-01`
- [ ] **`ui-scan` UI-11 y estilos en objetos**: no lee `borderColor` en `sx` de MUI, ni un mixin (`${focusRing}`) dentro de `:focus-visible`; `focus:ring-offset-0` y `focus:border-t-transparent` cuentan como estilo de foco. `added: 2027-01-01`
- [ ] **`ui-scan` UI-50 y UI-51 con dos componentes en un archivo**: las flechas de un carrusel o un menú dan por buenas unas pestañas del mismo archivo que no las tienen. Calla de más; no da falsas alarmas. `added: 2027-01-01`
- [ ] **`ui-scan` UI-53 no mira `!important`**: una variable de color importante y de poco peso la pisa en el escáner otra posterior del mismo peso. `added: 2027-01-01`
- [ ] **`.lefthook/pre-commit/loc-warning.sh` no sigue a `loc-health`**: avisa de archivos que ya se saltan (datos, fixtures, generados) e ignora `limits.file_lines`. `added: 2027-01-01`
- [ ] **`lint-health` con Biome 2**: un override que vuelve a encender el linter de JavaScript no cuenta, y `!./src/**` se lee como exclusión y Biome la ignora. `added: 2027-01-01`
- [ ] **`ui-scan` UI-11 con `::after` que otra regla apaga**: cuenta el `content` de cualquier regla del archivo, aunque una posterior diga `content: none` o `display: none`. `added: 2027-01-02`
