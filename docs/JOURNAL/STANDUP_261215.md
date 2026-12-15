# Standup 2026-12-15

## Cierre del ciclo de auditoría de evals (#333 a #348)

**Delta**
- Auditoría de las 17 skills en el repo, con lecciones (#335, `f8e41af`). Cuatro lotes mergeados: #336 (`2e5f1e0`), #338 (`a52b54b`), #339 (`bcea4a6`), #340 (`5cc0539`); $29.58 contra ~$27 estimados más $3.40 aprobados.
- Bugs: flechas de screen-map (#334, `b2b481f`); segfault intermitente de la suite por el locale del bash de Homebrew (#342, `b1d2518`).
- Seguimientos con skill medido: modo branch de coding-standards limitado al diff, 3/3 (#343, `db2d6b8`); CS-04 por contrato, reuse-dead 2/3 a 3/3 (#347, `833943a`); seo-review con línea Home y la respuesta como reporte, live 0/3 a 3/3 (#348, `864db15`), tras el intento revertido registrado en #345 (`b53232c`).
- flowkit: `--json` con fingerprint estable en seo-scan y seo-live (#346, `ddd855d`). Suite 815/0.
- Gasto del ciclo: $35.93 ($29.58 lotes, $3.14 y $3.21 en seguimientos).

**Impact**: docs al día en el PR de cierre: lecciones en `docs/GUIDES/SKILL_EVALS.md`, estado de cierre en `docs/RESEARCH/EVAL_AUDIT_261214.md`, pendientes diferidos en `docs/TASK_TODO.md`, archivo en `docs/TASK_COMPLETED/2612.md`.

**Retro**: un loop de espera de CI quedó vivo horas tras cambiar el head del PR que vigilaba; esperar por el estado del PR, no por un sha fijo.

**Routed**: ninguno.

**Abierto**
- #293: espera los hashes del dueño; es lo último antes de 0.5.0.
- Corrida completa con skill sobre el main final (~$38), opcional, a decisión del dueño.

**Next**
- Release 0.5.0 cuando el dueño lo pida.
