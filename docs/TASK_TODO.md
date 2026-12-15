# skills: Task TODO

> Roadmap **público** de flowkit y la mecánica de las agent skills (tooling
> verificable). El material **editorial** (humanize, anuncios sociales, la voz del
> autor, estrategia de anuncios) vive en un backlog privado.
> Lo terminado se archiva en `docs/TASK_COMPLETED/YYMM.md` (pm-tasks); el journal guarda el relato de cada sesión.

## flowkit: mejoras de campo

- [ ] **Fallo intermitente de lefthook 2.1.12: "either run, script, or group must be provided" en todos los jobs**: visto en dos repos distintos el mismo día; un reintento o `lefthook run pre-commit` a mano pasa, y una copia limpia de la config no lo reproduce. Hipótesis sin probar: el refetch diario del remote dentro de un hook de git (con `GIT_DIR`/`GIT_INDEX_FILE` del commit en el entorno) deja la copia a medias para esa corrida. Siguiente paso: reproducirlo con la caché vencida dentro de un `git commit` real; si se confirma, que `flowkit upgrade` refresque la caché fuera del hook o que el stub limpie esas variables. Aparte, el aviso de `core.hooksPath` local + global es el diseño encadenado (test 40), solo ruido. `added: 2026-12-01`
- [ ] **`lint-health`: medir el gate real y lo que no se lintea**: dos huecos del mismo comando. (1) `--measure` que lea el comando de gate de `package.json` (ej. `lint:strict --max-warnings 0`) y diga si las N violaciones **romperían el gate**, no solo cuántas hay (caso de campo: `warn` ahí equivale a `error`). (2) Scope-check: un `eslint app/**` que deja carpetas (`convex/`, `scripts/`) sin lintear. Prioridad: valioso pero puntual (al decidir encender una regla en un repo con gate estricto), esperar más field-tests; el scope-check es nice-to-have. `added: 2026-07-31`

### Validar con un clon nuevo de blueprint

Las tres salen del field-test en un workspace de apps (2026-11-21) y se prueban juntas: clonar un blueprint, dejar que su agente corra `flowkit prompt hooks` y hacer el primer commit.

- [ ] **`flowkit hooks` como paso de afterclone**: un repo clonado de blueprint llega con `lefthook.yml` (remotes) pero sin el pin local de `core.hooksPath`: `flowkit hooks --verify` falla ("hooks NOT active") hasta correr `flowkit hooks` a mano dentro del clon. Cada app nueva necesita el paso manual. Opciones: que el quickstart/afterclone del blueprint lo corra cuando flowkit esté en PATH, o un modo workspace (`flowkit hooks --all`?) que cablee todos los repos de un directorio. **7 dic:** `flowkit prompt hooks` (#225, #226) ya cablea un repo nuevo cuando su agente lo corre; falta confirmar en un clon real si basta o el blueprint debe correrlo solo. Origen: field-test en un workspace de apps (2026-11-21). Prioridad: media - fricción por repo, no por sesión. `added: 2026-11-21`
- [ ] **`flowkit about`: remedio de orphan-stubs es de un solo camino**: en un repo sin `lefthook.yml` sugirió `flowkit unhook` (correcto si no se quieren hooks), pero para un repo que SÍ debe tenerlos el remedio es "commitea un lefthook.yml" o "corre flowkit hooks". Ofrecer ambos caminos según contexto (p. ej. si el repo tiene ship config o viene de un blueprint). Origen: mismo field-test - el workspace raíz se resolvió commiteando el lefthook del contenedor, no con unhook. Prioridad: baja, es UX de diagnóstico. `added: 2026-11-21`
- [ ] **`default-branch-nudge` dispara en commits iniciales legítimos**: "committing directly to 'main'" sonó en el commit inicial del scaffold de cada app recién clonada (sin remote, sin PR posible). Ruido no bloqueante; sugerencia: suprimir cuando el repo no tiene remote o tiene <2 commits, o respetar `default_branch_ok: true` desde el primer commit. Origen: mismo field-test. Prioridad: baja. `added: 2026-11-21`

## preship y el /ship nativo

- [ ] **Migrar repos ya conectados a `## preship config`, de paso**: el encabezado viejo se sigue leyendo, así que no urge ni amerita una ronda por los ~55 repos. Que `flowkit hooks` / `flowkit upgrade` lo renombre cuando ya estén en ese repo por otra razón. `added: 2026-11-24`

## Evals: pendientes para otro día

- [ ] **Benchmark firme por modelo**: la suite completa a `--runs 3` por brazo en Haiku, Sonnet y Opus (unos $15 a $20), publicado en el journal como la referencia. Hoy Haiku tiene 2 corridas y Opus 1 sobre 8 casos (`docs/JOURNAL/STANDUP_261125.md`). La corrida completa con skill en Sonnet sobre el main final (~$38, opcional antes de 0.5.0, fila Close de `docs/RESEARCH/EVAL_AUDIT_261214.md`) cubre la parte de Sonnet. `added: 2026-11-25`
- [ ] **Caso de deploy-doctor para la regla de parar**: la fase 3 (parar tras hipótesis fallidas) y la fase 4 (la causa raíz se vuelve regla) no tienen caso. El prompt debe decir de quién son los arreglos fallidos que cuentan para el tope de 3. ~$0.70 con ambos brazos. Ver `docs/RESEARCH/EVAL_AUDIT_261214.md` (Status at close). `added: 2026-12-15`
- [ ] **screen-map: modos observe y rerun sin caso**: el sandbox de evals no levanta un servidor, así que la capa 2 (app corriendo) y el `--write` rerun no se miden. Necesita un fixture que sirva páginas estáticas sin servidor o un sandbox que lo permita. Ver la auditoría. `added: 2026-12-15`
- [ ] **ui-review-cards en 2/3**: una de tres respuestas da el hallazgo sin arreglo concreto; la regla de arreglo concreto se probó y se revirtió (#339). Ver la auditoría. `added: 2026-12-15`
- [ ] **Residual de CS-04 en coding-standards-reuse-dead**: una de tres respuestas pone las dos `normalize` en la tabla de CS-04 marcadas "no es duplicado" en vez de debajo como candidato revisado (#347). Pasa el juez; medir antes de tocar redacción. Ver la auditoría. `added: 2026-12-15`
- [ ] **Set de triggers por skill**: 8 a 10 frases que deben activarla y otras tantas que casi la activan, al estilo skill-creator. Origen: en Haiku, pm-tasks no se activó con "que hay pendiente en este proyecto?" en 1 de 2 corridas. `added: 2026-11-25`

## Research en pausa

- [ ] **Decidir la propuesta de `docs/RESEARCH/SKILLS_ECOSYSTEM_2611.md`** (evals, loop estilo `/correct`, anti-slop de UI, auditoría de seguridad, guard freeze). `added: 2026-11-24`
- [ ] **Skill `devbox-steward` (vigilancia y limpieza de la Mac de desarrollo)**: material de campo y propuesta en `docs/RESEARCH/MAC_DEVBOX_STEWARD_2612.md`. Decidir dónde vive el script determinista (en la skill, `flowkit devbox` o un CLI de operaciones) y qué config del dueño lee. `added: 2026-12-01`

## Deuda técnica (no bloqueante)

- [ ] **Seguimiento de rendimiento (#264)**: quedan el canario en paralelo (riesgo de choque en `index.lock`), ajustes al flujo de evals y las paradas largas intermitentes de la suite, que no se reprodujeron. `added: 2026-12-10`
