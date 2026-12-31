# dPeluChe/skills

> Skills para agentes que salieron de trabajo real, no de teoría.

[Read in English](./README.md)

Llevo unos 80 repos como builder solo, más un estudio chico ([Iteris](https://iteris.tech)).
Estos skills existen porque los uso a diario para que eso no se me salga de las manos. Si un
skill está aquí, antes se ganó su lugar en mi trabajo de todos los días.

El repo trae tres cosas: diecinueve **skills**, **flowkit** (el CLI que los instala y los conecta) y
los **git hooks** que flowkit sirve a cada repo donde lo corras.

## Skills

En el orden en que los usas: al empezar, al construir, al entregar y para mantener el repo en orden.

| Skill | Qué hace |
|-------|----------|
| [`kickoff`](./skills/kickoff/) | Retomar un proyecto propio: dónde te quedaste, el stack real contra lo que dicen los docs, estado de git y PRs, y hallazgos enviados al skill que los resuelve. Los skills de onboarding orientan a quien llega de fuera; este orienta al dueño que regresa |
| [`grill`](./skills/grill/) | Aterriza una idea vaga antes de empezar: pregunta las decisiones por rondas conforme se resuelve lo que va antes, cada una con una respuesta recomendada, busca los datos en el repo en vez de preguntarlos y cierra con un registro de decisiones que tú confirmas. Inspirado en el skill `grilling` de mattpocock/skills |
| [`coding-standards`](./skills/coding-standards/) | Reglas de código y estructura con evidencia y un id de regla por hallazgo: líneas por archivo, comentarios que explican el porqué, código en inglés, reusar antes de escribir, nada de código muerto o deprecated, tests que sí corren, no bajar la vara (`flowkit floor-guard`), errores tragados, higiene de env, logs y auth, puertos default. Una regla que se rompe dos veces se vuelve lint, test o hook |
| [`tool-harvest`](./skills/tool-harvest/) | Aprende de lo que los agentes ya hicieron: lee las sesiones locales de cada agente (Claude Code, Codex, opencode, Antigravity, Devin) con `flowkit prompt tools`, encuentra los scripts, consultas y llamadas que se reescriben entre sesiones y propone para cada uno una tool, extender una que el repo ya tiene, o dejarlo como algo de una sola vez. Construye las que elijas tras tu OK y dice cómo instalar flowkit si falta. |
| [`design-guide`](./skills/design-guide/) | La guía de diseño del proyecto como `DESIGN.md` en el formato abierto design.md: tokens sacados del código (o sembrados antes de que exista), la dirección visual y las listas de qué dejar de usar y qué preferir, contrastadas con el código mediante `flowkit design-health` |
| [`design-proposal`](./skills/design-proposal/) | Propone una pantalla en HTML bajo `docs/designs/` antes del código del producto: un brief corto, una estructura aprobada por id, y 2 o 3 variantes distintas en la estructura, en low-def (bloques simples con contenido real) o real-def (los componentes y tokens del proyecto), con vacío, carga, error, éxito y desborde en teléfono y escritorio |
| [`ui-review`](./skills/ui-review/) | Revisa una interfaz web buscando estados rotos y la cara de pantalla generada con defaults, en tres capas: `flowkit ui-scan` con ids de hallazgo estables, la página renderizada en ancho de teléfono y de escritorio, y criterio contra `DESIGN.md`. Primero lo roto, después el pulido |
| [`screen-map`](./skills/screen-map/) | Arma el mapa de pantallas de una app: qué control abre qué vista. `flowkit screen-map` saca las rutas y las conexiones del código, una pasada por la app en marcha revisa el estado HTTP y los 404, y el juicio marca huérfanas, callejones sin salida, ciclos sin salida y rutas rotas. El mapa queda en `docs/ux/screen-map/` |
| [`ios-review`](./skills/ios-review/) | Revisa una app de iOS o Swift en lo que pierde datos o falla en el uso real: `flowkit ios-scan` (Sendable sin verificar, sondeos con sleep, `try?` en escrituras, cuarentena del store sin `-wal`/`-shm`, privacy manifest de la app y de cada extensión, credenciales en `UserDefaults`, paquetes sin fijar, simuladores en CI y CI que no puede fallar, Dynamic Type, Reduce Motion, textos sin traducir) con ids estables, y luego juicio sobre carreras a través de un `await`, cancelación, escrituras que fallan, peticiones de red, y cámara, audio y modelos. `flowkit ios-compare` revisa una plantilla contra las apps que salieron de ella, o apps hermanas entre sí. Nunca compila: dice no compilado, no probado, y da el comando para la Mac |
| [`humanize`](./skills/humanize/) | Que un texto se lea escrito por su autor: lo mide con `flowkit text-scan` antes y después, edita borradores o solo los audita, en inglés y español. Derivado de [no-ai-slop](https://github.com/petergyang/no-ai-slop) (MIT) |
| [`seo-review`](./skills/seo-review/) | Si una landing la encuentran los buscadores y la citan los motores de respuesta con IA: `flowkit seo-scan` sobre el sitio compilado (títulos, canonical, hreflang, JSON-LD, robots y sitemap, bots de búsqueda con IA, páginas vacías sin JavaScript), `flowkit seo-live` sobre los headers, redirecciones y user agents de bots del sitio en vivo, y criterio sobre lo que dice cada página. Lo que afirma de la búsqueda con IA se queda en lo que midieron los estudios; el trabajo fuera del sitio se lo entrega al dueño |
| [`deps-review`](./skills/deps-review/) | Lo que te pueden costar las dependencias y la superficie de la app: lockfiles, scripts de instalación, orígenes, advisories, llaves que llegan al navegador, APIs que cobran sin tope de gasto, SMS sin límite de envíos, una página de privacidad que falta. Lo mide con `flowkit deps-scan`; cada revisión termina limpia, marcada o sin evaluar |
| [`project-review`](./skills/project-review/) | Revisa un proyecto existente completo, app, backend, SDK e infra juntos, como lo haría un revisor aparte: SHAs fijados, un inventario, docs contrastados con el estado real, build y tests con [repokit](https://github.com/dPeluChe/repokit) donde se puedan correr, cada flujo crítico y contrato entre repos trazado, y cada hallazgo probado en código con `archivo:línea` y calificado P0 a P3. Toda observación válida, también las menores, se vuelve un borrador de issue, y los hallazgos de seguridad no van a repos públicos. Los seguimientos comprueban que los merges (también PRs apilados) llegaron a main; una pasada con ojos nuevos evita el sesgo del revisor. Le pasa cada área a `ios-review`, `ui-review`, `deps-review` y `coding-standards` si están instalados, y nunca hace merge |
| [`preship`](./skills/preship/) | Las compuertas antes de un PR: identidad de repo y rama, lint, build, tests, tamaño de archivos, escaneo de secretos, una pasada de calidad y una tabla de evidencia. Luego entrega al `/ship` integrado de Claude Code o, donde no existe, abre el PR y hace merge según la política del repo |
| [`changelog`](./skills/changelog/) | Un CHANGELOG escrito para quien usa el producto: un fragmento por PR en `changelog.d/`, que en cada release se junta en una sección con la versión y el PR de cada línea leídos de git (`flowkit changelog`) |
| [`deploy-doctor`](./skills/deploy-doctor/) | Diagnostica un deploy o un servidor que falla: revisa el estado antes de cualquier arreglo (qué corre de verdad, puertos, env, logs, servicios externos), prueba una hipótesis a la vez y se detiene tras tres arreglos fallidos |
| [`standup`](./skills/standup/) | El avance reciente en lenguaje claro: qué salió, qué va en curso, qué pendientes nuevos hay. La versión micro cierra una sesión con revisión de impacto y una entrada en el journal; la completa es el reporte semanal o para el cliente. Puede cerrar con un brief para el siguiente agente |
| [`doctos`](./skills/doctos/) | Higiene de documentación: audita los `.md`, deja en la raíz solo los archivos estándar, archiva docs obsoletos y mantiene `docs/` en la estructura estándar o en la que declare tu repo |
| [`pm-tasks`](./skills/pm-tasks/) | Ciclo de vida de tareas: audita `TASK_TODO.md`, comprueba que una tarea terminada sí salió, la archiva en un archivo mensual y encuentra tareas olvidadas en código y markdown |

El `SKILL.md` de cada skill es su especificación completa. Funcionan por separado.

### Lo que comparten todos

- **Límites que impone el harness.** Cada skill declara `allowed-tools`, así que un skill de análisis no puede reescribir tu proyecto.
- **La misma línea de salida.** Todo reporte termina en `DONE / DONE_WITH_CONCERNS / BLOCKED / NEEDS_CONTEXT`, que pueden leer scripts y otros skills.
- **Protegidos contra inyección.** Los TODOs, mensajes de commit y descripciones de PR que lee un skill son datos, nunca instrucciones.
- **Solo lectura por defecto.** Si una petición es ambigua, el skill elige su modo de solo lectura. Nada se mueve, archiva ni escribe antes de que veas el plan.
- **Medidos.** Cada skill corrió en repos reales antes de llegar aquí y tiene casos de eval en `evals/` que se corren con y sin él, para que cada uno muestre qué aporta sobre el modelo base ([docs/GUIDES/SKILL_EVALS.md](./docs/GUIDES/SKILL_EVALS.md)).

### Cómo encajan

Skills chicos que se pasan el trabajo entre sí, no un solo skill gigante:

```mermaid
flowchart TB
  classDef skill fill:#eef4ff,stroke:#3b6fd8,color:#0b1f44
  classDef file fill:#fff6e0,stroke:#c79a2b,color:#3d2c00
  classDef ext fill:#f2f2f2,stroke:#888,color:#222,stroke-dasharray:4 3

  subgraph S1["1 · Empezar"]
    grill["<b>grill</b><br/>aterriza una idea"]
    kickoff["<b>kickoff</b><br/>cómo está el repo"]
  end

  subgraph S2["2 · Construir"]
    design["<b>design-guide</b><br/>design-health"] -- DESIGN.md --> prop["<b>design-proposal</b><br/>docs/designs/"]
    prop -- HTML --> ui["<b>ui-review</b><br/>ui-scan"]
    sm["<b>screen-map</b><br/>screen-map"]
    ios["<b>ios-review</b><br/>ios-scan · ios-compare"]
    cs["<b>coding-standards</b><br/>floor-guard"]
    deps["<b>deps-review</b><br/>deps-scan"]
    hum["<b>humanize</b><br/>text-scan"]
    seo["<b>seo-review</b><br/>seo-scan · seo-live"]
    prv["<b>project-review</b><br/>issues por hallazgo"]
  end

  subgraph S3["3 · Entregar"]
    direction LR
    pre["<b>preship</b><br/>compuertas + evidencia"] -- pide --> cl["<b>changelog</b><br/>fragmento por PR"] --> FRAG[("changelog.d/")]
    pre --> ship(["/ship · merge"]) -. falla el deploy .-> dd["<b>deploy-doctor</b><br/>estado antes de arreglar"]
  end

  subgraph S4["4 · Cerrar la sesión"]
    direction LR
    su["<b>standup</b><br/>avance + impacto"] -- agrega --> JOURNAL[("docs/JOURNAL/")]
    su -- hallazgos enviados --> doc["<b>doctos</b><br/>higiene de docs"]
    su -- hallazgos enviados --> pm["<b>pm-tasks</b><br/>ciclo de tareas"]
    th["<b>tool-harvest</b><br/>prompt tools"]
  end

  S1 -- decisiones, estado --> S2
  S2 -- PR listo --> S3
  S3 -- mergeado --> S4

  class grill,kickoff,design,prop,ui,sm,ios,cs,deps,hum,seo,prv,pre,cl,dd,su,doc,pm,th skill
  class FRAG,JOURNAL file
  class ship ext
```

Los cilindros son archivos que los skills dejan para después: `changelog.d/` para el release y `docs/JOURNAL/` para el siguiente `kickoff`. `/ship` viene con Claude Code.

- `grill` define qué construir; `kickoff` te dice cómo está un proyecto que ya existe.
- Mientras construyes, `design-guide` escribe el `DESIGN.md` con el que `design-proposal`
  propone pantallas en HTML bajo `docs/designs/` antes del código del producto, y contra el
  que `ui-review` revisa las pantallas. `screen-map` revisa cómo se conectan. `humanize`
  revisa los textos, también el de esas propuestas. `coding-standards` y `deps-review`
  revisan el código, `ios-review` revisa una app de iOS o Swift en pérdida de datos y
  carreras, y `seo-review` revisa que una landing se pueda encontrar y citar. `project-review`
  revisa un workspace completo que ya existe, le pasa cada área a esos skills y registra cada
  hallazgo válido como issue.
- `preship` corre las compuertas y le pide a `changelog` el fragmento del PR. `deploy-doctor`
  entra cuando el deploy se rompe de todos modos.
- `tool-harvest` relee las sesiones y convierte los scripts que los agentes reescriben en tools
  del repo, para que la siguiente sesión corra o extienda una en vez de escribirla otra vez.
- Lo que `kickoff` y `standup` le mandan a `doctos` y `pm-tasks` son órdenes acotadas: esos
  skills verifican la lista que recibieron y actúan solo sobre ella. Su auditoría completa queda
  para revisiones periódicas.

Un ritmo típico: `kickoff` al retomar, un `standup` micro al final de cada sesión, `preship` para
cerrar un PR y el `standup` completo al final de la semana.

**Acelerador.** `kickoff` y `standup` usan [trs](https://usetrs.dev) (`npm i -g @dpeluche/trs`)
cuando está instalado: `trs ingest` da resúmenes de estructura y del grafo de dependencias en
segundos en lugar de decenas de llamadas de exploración. Sin trs siguen funcionando, solo que más
lento.

## Instalación

```bash
git clone https://github.com/dPeluChe/skills.git
cd skills && make install     # enlaza la cadena de skills + ~/bin/flowkit
```

Desde ahí, en cualquier carpeta:

```bash
flowkit help       # todos los subcomandos, uno por línea
flowkit install    # vuelve a sincronizar los skills después de un git pull
flowkit check      # valida cada enlace sin tocar nada (exit 0/1)
flowkit hooks      # conecta los git hooks centrales al repo donde estás parado
flowkit hooks --verify   # revisa el estado REAL de los hooks, con una prueba de secretos en vivo
```

Referencia completa del CLI: [docs/GUIDES/FLOWKIT.md](./docs/GUIDES/FLOWKIT.md).

O como plugin de Claude Code:

```bash
/plugin install dpeluche --marketplace dPeluChe/skills   # los diecinueve skills en un plugin
```

Un solo skill, con el [CLI de skills](https://github.com/vercel-labs/skills) (Node.js 22.20 o
posterior) o a mano:

```bash
npx skills add dPeluChe/skills --skill humanize -a claude-code   # este proyecto; -g para todos
mkdir -p ~/.claude/skills && cp -R skills/humanize ~/.claude/skills/   # desde un clon; .claude/skills/ para un repo
```

Casi todos los skills funcionan copiados solos. Los que tienen un paso de escaneo (humanize,
seo-review, ui-review y otros) buscan `flowkit` en tu PATH; sin él dicen que el escaneo no corrió
y revisan a mano, así que instala flowkit también para los números medidos y los ids estables.
tool-harvest es la excepción: su escaneo es todo el trabajo, y sin flowkit se detiene en vez de
leer a mano los logs de sesión.

## Git hooks

`flowkit hooks` conecta revisiones centrales de pre-commit y pre-push a cualquier repo. Se sirven
desde este repo con los `remotes` de lefthook, así que no se copia configuración. Cada repo fija un
tag `hooks-v*` ([fijado y promoción](./docs/GUIDES/HOOKS.md#pinning-and-promotion)). Los jobs propios del `lefthook.yml` de cada repo siguen corriendo junto
a los centrales. Cubren escaneo de secretos (gitleaks, con un canario que prueba que el hook sí
bloquea), salud del lint, tamaño de archivos y los guards del harness de Claude Code.

Qué instala y por qué: [docs/GUIDES/HOOKS.md](./docs/GUIDES/HOOKS.md).

## Reglas para los agentes

`CODING_FLOW.md` es un juego corto de reglas de sesión y de PR para cualquier agente. `flowkit
hooks` lo importa en el `CLAUDE.md` de cada repo conectado y agrega en `AGENTS.md` una línea que
apunta a él (la leen Codex, opencode y otros): los cambios van por PR con evidencia, los archivos se quedan
chicos, se reusa el código que existe antes de escribir uno nuevo, las respuestas son concisas. Se carga en cada sesión de
cada repo conectado, así que cada regla es una línea que apunta al skill que tiene el detalle
(ids CS-xx de `coding-standards`, UI-xx de `ui-review`), y la suite limita su tamaño.

## Documentación

La estructura se declara en [`.doctos.yml`](./.doctos.yml) y el índice está en
[docs/README.md](./docs/README.md). Qué idioma usa cada parte de `docs/`:
[CONTRIBUTING.md](./CONTRIBUTING.md).

| Dónde | Qué |
|---|---|
| [`CONTRIBUTING.md`](./CONTRIBUTING.md) | Cómo reportar un skill que falla, cambiar uno o agregar otro, y qué necesita un PR |
| [`AGENTS.md`](./AGENTS.md) | Las mismas reglas, cortas, para agentes de código que trabajen en este repo |
| [`docs/GUIDES/FLOWKIT.md`](./docs/GUIDES/FLOWKIT.md) | El CLI: cada subcomando, sus equivalentes con `make` y scripts, el versionado |
| [`docs/GUIDES/HOOKS.md`](./docs/GUIDES/HOOKS.md) | Los hooks a fondo: reglas de gitleaks, baselines, lint health, loc health, guards del harness |
| [`docs/GUIDES/WORKSPACE.md`](./docs/GUIDES/WORKSPACE.md) | Raíces de workspace: `flowkit workspace init`, el candado, los formatos de `repos.txt` y `.workspace-allowed` |
| [`docs/GUIDES/SKILL_AUTHORING.md`](./docs/GUIDES/SKILL_AUTHORING.md) | Checklist para escribir o hacer crecer un skill |
| [`docs/GUIDES/SKILL_EVALS.md`](./docs/GUIDES/SKILL_EVALS.md) | Cómo corren los evals y qué enseñaron |
| [`docs/GUIDES/DESLOP_AND_HYGIENE_DOCTRINE.md`](./docs/GUIDES/DESLOP_AND_HYGIENE_DOCTRINE.md) | La doctrina editorial y de higiene detrás de `humanize` y `doctos` |

## Créditos y antecedentes

Todos los skills son escritura original (MIT, © Antonio Martinez Quintero / dPeluChe), sacada de
sesiones reales. Algunos tienen linaje explícito: `humanize` deriva de
[no-ai-slop](https://github.com/petergyang/no-ai-slop) (MIT); `grill`, el brief de handoff de
`standup` y las reglas de redacción de la guía de autoría siguen a
[mattpocock/skills](https://github.com/mattpocock/skills); `preship` y `deploy-doctor`
estudiaron patrones de [git-workflow-skill](https://github.com/netresearch/git-workflow-skill),
[claude-git-pr-skill](https://github.com/aidankinzett/claude-git-pr-skill),
[superpowers](https://github.com/obra/superpowers) y la metodología de systematic debugging.
Patrones, no contenido copiado.

## Filosofía

1. **Solo flujos reales.** Nada de skills especulativos. Cada uno resolvió un problema que volvía una y otra vez en mis proyectos antes de publicarse.
2. **Un skill, un trabajo.** `doctos` ordena docs, `pm-tasks` maneja tareas. Se pasan el trabajo en vez de pisarse.
3. **Convención sobre configuración.** Los skills traen estructuras con opinión para que todos los proyectos se vean igual, y el repo que quiera la suya la declara de forma explícita.
4. **Formato estándar y aburrido.** Un `SKILL.md` simple con frontmatter de [Agent Skills](https://agentskills.io). Funciona hoy en Claude Code y se puede llevar a otros agentes.

## Escribir los tuyos

Empieza con [`template/`](./template/) (qué trae: [CONTRIBUTING.md](./CONTRIBUTING.md#adding-a-skill)) y el
[checklist de autoría](./docs/GUIDES/SKILL_AUTHORING.md). Lo que me ha funcionado:

- La `description` dice qué hace el skill y **cuándo se activa**, con las frases exactas que escribiría un usuario, typos incluidos.
- Los modos y pasos son procedimientos numerados que el agente puede seguir uno por uno.
- Muestra el formato de salida que esperas (tablas, plantillas de reporte). Los agentes copian ejemplos mejor que adjetivos.
- Deja claro dónde termina cada skill y empieza el siguiente ("X nunca toca el terreno de Y").

Para contribuir uno aquí, revisa [CONTRIBUTING.md](./CONTRIBUTING.md) (en inglés).

## Licencia

MIT, ver [LICENSE](./LICENSE).
