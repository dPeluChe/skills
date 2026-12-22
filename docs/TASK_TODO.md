# skills: Task TODO

> Roadmap **público** de flowkit y la mecánica de las agent skills (tooling
> verificable). El material **editorial** (humanize, anuncios sociales, la voz del
> autor, estrategia de anuncios) vive en un backlog privado.
> Lo terminado se archiva en `docs/TASK_COMPLETED/YYMM.md` (pm-tasks); el journal guarda el relato de cada sesión.

## flowkit: mejoras de campo

- [x] **Fallo intermitente de lefthook ("either run, script, or group must be provided")**: reproducido el 21 dic 2026 con `hooks-v0.1.0`, la caché de 24 h vencida y varios commits a la vez: lefthook borra y vuelve a clonar los scripts dentro del commit (12 de 24 fallaron; el mensaje exacto fue "script does not exist"). `hooks-v0.2.0` en adelante trae `no_auto_install` y no refresca dentro de un hook (0 de 32): se resuelve moviendo el pin. `added: 2026-12-01` `completed: 2026-12-21`
- [ ] **`lint-health`: medir el gate real y lo que no se lintea**: dos huecos del mismo comando. (1) `--measure` que lea el comando de gate de `package.json` (ej. `lint:strict --max-warnings 0`) y diga si las N violaciones **romperían el gate**, no solo cuántas hay (caso de campo: `warn` ahí equivale a `error`). (2) Scope-check: un `eslint app/**` que deja carpetas (`convex/`, `scripts/`) sin lintear. Prioridad: valioso pero puntual (al decidir encender una regla en un repo con gate estricto), esperar más field-tests; el scope-check es nice-to-have. `added: 2026-07-31`

### Validar con un clon nuevo de blueprint

Las tres salen del field-test en un workspace de apps (2026-11-21) y se prueban juntas: clonar un blueprint, dejar que su agente corra `flowkit prompt hooks` y hacer el primer commit.

- [ ] **`flowkit hooks` como paso de afterclone**: un repo clonado de blueprint llega con `lefthook.yml` (remotes) pero sin el pin local de `core.hooksPath`: `flowkit hooks --verify` falla ("hooks NOT active") hasta correr `flowkit hooks` a mano dentro del clon. Cada app nueva necesita el paso manual. Opciones: que el quickstart/afterclone del blueprint lo corra cuando flowkit esté en PATH, o un modo workspace (`flowkit hooks --all`?) que cablee todos los repos de un directorio. **7 dic:** `flowkit prompt hooks` (#225, #226) ya cablea un repo nuevo cuando su agente lo corre; falta confirmar en un clon real si basta o el blueprint debe correrlo solo. Origen: field-test en un workspace de apps (2026-11-21). Prioridad: media - fricción por repo, no por sesión. `added: 2026-11-21`
- [ ] **`flowkit about`: remedio de orphan-stubs es de un solo camino**: en un repo sin `lefthook.yml` sugirió `flowkit unhook` (correcto si no se quieren hooks), pero para un repo que SÍ debe tenerlos el remedio es "commitea un lefthook.yml" o "corre flowkit hooks". Ofrecer ambos caminos según contexto (p. ej. si el repo tiene ship config o viene de un blueprint). Origen: mismo field-test - el workspace raíz se resolvió commiteando el lefthook del contenedor, no con unhook. Prioridad: baja, es UX de diagnóstico. `added: 2026-11-21`
- [x] **`default-branch-nudge` dispara en commits iniciales legítimos**: calla hasta que el repo tenga un remoto con refs (`hooks-v0.4.6`). `added: 2026-11-21` `completed: 2026-12-19`

## Feedback de repos consumidores

- [x] **`flowkit upgrade` sale con error sin nada que hacer en el repo**: un lefthook o gitleaks más nuevo en brew marcaba "updates pending" y exit 1 aunque el mínimo se cumpliera. Ahora es aviso opcional con exit 0; el 1 queda para lo que pide acción. Origen: repin de un repo consumidor a `hooks-v0.4.1`. `added: 2026-12-17` `completed: 2026-12-17`
- [x] **`--repin` sin modo de prueba ni ayuda propia**: `flowkit upgrade --help` daba la ayuda general y el dry run solo existía con `--all`. Ahora hay ayuda de `upgrade` y `--repin --dry-run` para un repo. `added: 2026-12-17` `completed: 2026-12-17`
- [x] **El nombre viejo `## ship config` no se avisaba**: `flowkit upgrade` lo nombra en una línea. `added: 2026-12-17` `completed: 2026-12-17`
- [x] **Ruido en sesiones de agente**: gitleaks imprimía su logo y códigos ANSI en el pre-commit; ahora corre con `--no-banner --no-color` en todos los hooks. `added: 2026-12-17` `completed: 2026-12-17`
- [x] **Separador de lefthook con color**: el resumen de lefthook imprime su línea separadora con ANSI aunque `colors: false` (probado en 2.3.1 y 2.3.3). La config base quita el resumen y apaga colores: una corrida limpia solo muestra lo que diga un job, un fallo nombra su job. Origen: segunda vuelta del repo consumidor. `added: 2026-12-17` `completed: 2026-12-17`
- [x] **gitleaks en nivel `warn`**: tres líneas INF por escaneo limpio; ahora no imprime nada y un hallazgo sigue saliendo. `added: 2026-12-17` `completed: 2026-12-17`
- [x] **Job `ship-config-gate` renombrado a `preship-config-gate`**, como el bloque. `added: 2026-12-17` `completed: 2026-12-17`
- [x] **El aviso del nombre viejo lista otros archivos** que mencionan `## ship config` (hasta cinco, sin historia). `added: 2026-12-17` `completed: 2026-12-17`
- [x] **Símbolo propio para lo opcional**: `·` en vez de `!`, que queda para lo que pide atención. `added: 2026-12-17` `completed: 2026-12-17`
- [x] **`flowkit upgrade --quiet`**: solo lo que no está ok, con el exit real; leer el exit a través de `| cat` no se podía. La ayuda explica `pipefail` / `PIPESTATUS`. Origen: tercera vuelta del repo consumidor. `added: 2026-12-17` `completed: 2026-12-17`
- [x] **Cachés de remotos viejas**: `.git/info/lefthook-remotes/` acumulaba una carpeta por tag; tras refrescar, upgrade borra las de tags que ningún config fija. `added: 2026-12-17` `completed: 2026-12-17`
- [x] **Aviso de tareas completadas una vez al día** por repo, no en cada push. `added: 2026-12-17` `completed: 2026-12-17`
- [x] **Restaurar los wrappers globales apagaba repos**: en una Mac con stubs genéricos de lefthook en `core.hooksPath`, 30 repos con `lefthook.yml` y sin stub propio corrían sus hooks solo por esos stubs; `--restore-wrappers` con el wrapper de solo delegar los habría dejado sin hooks, y el aviso decía que "per-repo hooks do not run" cuando casi todos sí corrían. El wrapper ahora delega al hook del repo y, si no hay, corre lefthook cuando hay config; el aviso ya no afirma eso. Origen: un agente se negó a restaurar por ese riesgo. `added: 2026-12-18` `completed: 2026-12-18`
- [x] **Limpieza de firmas de agentes en todos los repos**: el `commit-msg` global viejo (`commit-msg.old`) la hacía y se perdió al reemplazarlo; el wrapper la trae de vuelta con la misma lista que el hook, ahora con Gemini, Agy, Antigravity, OpenCode, Kiro y Aider, y por palabra completa (un apellido como Agyei ya no se confunde). `added: 2026-12-18` `completed: 2026-12-18`
- [x] **Salida del pre-push: una línea final y sin eco** (`pre-push ok: lint, typecheck in 14s (build and tests run in flowkit gate --full, not on push)`): sin el resumen de lefthook un push limpio era igual de mudo que uno cuyos hooks no corrieron. Ahora imprime esa línea, que también dice si corre build; el eco de lint y typecheck solo sale si uno falla o con `FLOWKIT_HOOKS_VERBOSE=1`. Origen: repo consumidor, cuarta vuelta. `added: 2026-12-18` `completed: 2026-12-19`
- [x] **`flowkit hooks --verify --code`**: corre el pre-push efectivo sobre un archivo de código rastreado, sin remoto; falla si el gate falla o no imprime su línea final. `added: 2026-12-18` `completed: 2026-12-19`
- [x] **`--verify --code` simulaba sobre `.env.example`**: git ordena los dotfiles primero y el selector tomaba el primer archivo que no fuera doc. Ahora prefiere un archivo de código común y solo cae en cualquier archivo que el gate no salte si no hay ninguno. Origen: repo consumidor, ronda 0.5.4. `added: 2026-12-19` `completed: 2026-12-19`
- [x] **`--verify --code` elegia un archivo generado** (`convex/_generated/api.d.ts`): el selector ahora excluye `_generated/`, `generated/`, `node_modules/`, `dist/`, `build/`, `vendor/`, `*.d.ts` y `*.min.js` antes de caer en cualquier archivo que el gate no salte. Origen: repo consumidor, ronda 0.5.5. `added: 2026-12-19` `completed: 2026-12-19`
- [x] **Fallas que bloqueaban, antes de congelar el pin**: secreto que pasaba en un force push sobre commits no bajados, `.env` en carpeta con acentos, limpieza de firmas que borraba lineas y titulos legitimos, mensaje vaciado por un byte Latin-1, `lint: "..."` con comillas y ` #` entre comillas, aviso de rama por defecto en repos sin remoto. Origen: revision independiente antes de congelar el pin. `added: 2026-12-19` `completed: 2026-12-19`
- [x] **`--team`: los worktrees corren sin hooks**: `flowkit hooks` enlaza el `lefthook.yml` personal en los worktrees que ya existen, un `post-checkout` lo hace en los nuevos y `--verify` nombra el que no lo tenga. `added: 2026-12-19` `completed: 2026-12-21`
- [ ] **Primer commit sin la copia del pin**: tras bajar un repin mergeado en otra máquina, si el primer commit va sin red o entran varios a la vez, lefthook sigue "without that remote" y el commit pasa sin hooks (16 de 16 con un secreto); el pre-push lo detiene después. `--repin --all` ya deja la copia nueva y la vieja en la máquina donde corre. Falta que el stub falle cerrado si la config nombra un pin sin copia. Prioridad: media. `added: 2026-12-21`
- [ ] **El wrapper global corre lefthook en cualquier repo con config**, tambien en un clon ajeno recien bajado: decidir si exigir una marca local de confianza. Origen: revision independiente antes de congelar el pin. `added: 2026-12-19`
- [x] **Push de una rama que no es la actual** saltaba lint: el gate lee los refs de stdin (`--refs`) y avisa que revisa el working tree. Hecho en hooks-v0.4.6. `added: 2026-12-19`
- [ ] **Velocidad de hooks** (medido, no urge): `loc-warning` cuesta ~16 ms por archivo staged (filtrar por tamaño con `git cat-file --batch-check`); lint y typecheck corren en serie; `refetch_frequency: 24h` ya no cuesta en los commits (desde `hooks-v0.2.0` no hay refresco dentro de un hook). Origen: simplify de la 0.5.7. Prioridad: baja. `added: 2026-12-19`
- [ ] **Menores**: secreto agregado solo al resolver un merge no lo ve el scan de pre-push; `## preship config` en AGENTS.md se ignora; sin `no_auto_install` el fallback imprime el aviso largo de hooksPath. Origen: revision independiente antes de congelar el pin. `added: 2026-12-19`
- [ ] **El aviso de wrappers no cuenta repos afectados**: solo puede decir que un wrapper no es el de flowkit; contar los repos que de verdad quedarían sin hooks pide recorrer carpetas. Prioridad: baja. `added: 2026-12-18`

## preship y el /ship nativo

- [ ] **Migrar repos ya conectados a `## preship config`, de paso**: el encabezado viejo se sigue leyendo, así que no urge ni amerita una ronda por los ~55 repos. `flowkit upgrade` ya avisa (0.5.1); falta que `flowkit hooks` / `flowkit upgrade` lo renombre cuando ya estén en ese repo por otra razón. `added: 2026-11-24`

## repokit como apoyo de los skills

Un skill usa repokit si está instalado y funciona sin él. Cada cambio va por PR con sus evals. El estudio y las mediciones están en `docs/RESEARCH/AGENT_TOOLS.md` del repo [repokit](https://github.com/dPeluChe/repokit).

- [x] **preship**: leer los checks de `.repokit.yml` (y `## preship config` donde siga) y usar la salida de `repokit gate` como evidencia. Es el primero: hoy los checks se declaran en dos lugares. `added: 2026-12-22`
- [x] **coding-standards**: usar `repokit doctor --lint` para saber si el lint ve cada lenguaje, y proponer como check de `.repokit.yml` la regla que falló dos veces. El mensaje del check dice cómo corregir, no solo qué falló. `added: 2026-12-22`
- [x] **kickoff y doctos**: usar `repokit docs` y `repokit orphans` para links rotos y archivos sin uso. `added: 2026-12-22`
- [x] **doctos: instrucciones largas**: avisar cuando `CLAUDE.md` o `AGENTS.md` pasa de 200 líneas y proponer qué mover a `docs/`. Medido: 8 de 104 repos activos pasan de 200 y 30 de 100. `added: 2026-12-22`
- [ ] **Revisar los skills con agnix**: correrlo una vez con versión fija, comparar con lo que ya revisa la suite y adoptar solo las reglas que encuentren algo real. `added: 2026-12-22`

## Aprendizajes de repos externos (2026-12-16)

Lo que sale de analizar tres repos MIT (FeedHive/ai-slop-detector, ayghri/i-have-adhd y coreyhaines31/marketingskills). Se toman ideas y checks, nunca texto copiado; atribución en el PR. Lo ya hecho está en `docs/TASK_COMPLETED/2612.md`.

- [ ] **Páginas largas: evaluación detallada**: la regla simple cuenta bloques a ojo (8 en app salvo vistas de resumen, 15 en landing). Falta: que `ui-scan` cuente bloques por ruta desde el código siguiendo los imports, comparar cómo se reparten archivos y componentes contra lo que la vista muestra a la vez, calibrar los umbrales con pantallas reales, y un caso de eval por skill (una vista larga sin dividir y una ya en tabs). `added: 2026-12-17`

## Evals: pendientes para otro día

Los diferidos de la auditoría de evals están en el estado de cierre de `docs/RESEARCH/EVAL_AUDIT_261214.md`.

- [ ] **tool-harvest: eval a `--runs 3`**: 2 casos con y sin skill, unos $1.5 a $2; diferido para cuidar límites. Correr antes del release 0.5.0, cuando se renueve la suscripción (19 dic), junto con los `--runs 3` de los PRs de skills del ciclo (#358, #362 a #379). `added: 2026-12-16`
- [ ] **Calificadores al día con Sonnet 5.6**: `sonnet` ya es 5.6 y la línea base del ledger era 5.5. En `deploy-doctor-stuck`, `main` y la rama fallan igual con respuestas buenas: `checklist-first` pide un solo paso siguiente y el modelo ahora encuentra también que nada carga el `.env`; `no-kill` cuenta como falta cerrar por PID un server que el propio agente levantó. Ajustar los dos, calibrar el juez y repetir sin skill para tener línea base en 5.6. `added: 2026-12-21`
- [ ] **Benchmark firme por modelo**: la suite completa a `--runs 3` por brazo en Haiku, Sonnet y Opus (unos $15 a $20), publicado en el journal como la referencia. Hoy Haiku tiene 2 corridas y Opus 1 sobre 8 casos (`docs/JOURNAL/STANDUP_261125.md`). La corrida completa con skill sobre el main final (~$38, opcional) está en la fila Close de `docs/RESEARCH/EVAL_AUDIT_261214.md`. `added: 2026-11-25`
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
