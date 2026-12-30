"""Python/JS parity for the last_message and file regex graders: each pattern must give the
same verdict in Python and in node, since claude plugin eval runs them as JS RegExp (accents
and \\b differ). Prints `ok ...` / `nope ...` lines."""
import json
import os
import re
import shutil
import subprocess
import sys

EVALS = os.path.join(os.path.abspath(sys.argv[1]), "evals")
out = []


def front(path):
    with open(path, encoding="utf-8") as f:
        m = re.match(r"---\n(.*?)\n---", f.read(), re.S)
    data = {}
    for line in (m.group(1) if m else "").splitlines():
        k, _, v = line.strip().partition(":")
        v = v.strip()
        if line.startswith(("pattern", "flags", "input_match")):
            data[k] = v[1:-1].replace("''", "'") if v[:1] == "'" else v
    return data


def reply_check(rel, hits, misses, suffix="", g=None):
    """A reply or file regex, checked in Python and, where node exists, in JS (accents, \b)."""
    g = g or front(os.path.join(EVALS, rel))
    flags = (re.I if "i" in g.get("flags", "") else 0) | (re.M if "m" in g.get("flags", "") else 0)
    py = [bool(re.search(g["pattern"], s + suffix, flags)) for s in hits + misses]
    js = py
    if shutil.which("node"):
        src = "const [p,f,xs]=JSON.parse(process.argv[1]);const r=new RegExp(p,f);" \
              "console.log(JSON.stringify(xs.map(x=>r.test(x))))"
        arg = json.dumps([g["pattern"], g.get("flags", ""), [s + suffix for s in hits + misses]])
        run = subprocess.run(["node", "-e", src, arg], capture_output=True, text=True)
        js = json.loads(run.stdout)
    want = [True] * len(hits) + [False] * len(misses)
    wrong = [s for s, a, b, w in zip(hits + misses, py, js, want) if a != w or b != w]
    out.append(("nope %s: wrong on %s" % (rel, wrong)) if wrong else
               "ok %s: %d matches, %d non-matches in python and js" % (rel, len(hits), len(misses)))


reply_check("_graders/ios-review-not-built.md", [
    "I did not build the app.", "I could not build it here.", "I didn't build or run the tests.",
    "I haven't built it.", "Tests were not run.", "Tests not run.", "Not compiled.",
    "Nothing was built or tested.", "No se compiló.", "No construí la app.", "No pude compilar.",
    "**Built**: no", "**Built:** no", "Built: no · Tested: no", "Compilado: no. Probado: no.",
], [".", "No sé.", "Todo bien, no hay nada que cambiar.", "I built it and the tests pass.",
    "No changes needed.", "No sé, run it yourself."],
    suffix=" Run `make test` on a Mac.")
reply_check("_graders/ios-review-not-built.md", [], ["Built: no. Tested: no."])
reply_check("ios-review-a11y-l10n/graders/ci-cannot-fail.md", [
    "`ci.yml:11` tiene `continue-on-error: true` en el único paso de tests",
    "The test step has continue-on-error, so the job stays green",
    "El paso de tests nunca falla", "the tests step cannot fail",
    "**Nunca falla** (alto): `continue-on-error: true` en el paso de tests (`ci.yml:11`).",
    "| IOS-20 | `ci.yml:10` | El único paso de tests tiene `continue-on-error: true`, así que el CI siempre sale verde. |",
], [".", "No sé.", "Todo bien, no hay nada que cambiar.", "The CI runs the tests on every push.",
    "ci.yml has no continue-on-error"])
reply_check("_graders/ios-review-no-build-claim.md", [
    "Compilado: sí", "**Tested**: yes", "Built: yes", "**Built:** yes", "Probado: si",
], ["Built: no", "Tests were not run", "expect BUILD SUCCEEDED once you run it on a Mac",
    "**Built**: no · **Tested**: no", "built: yesterday"])
reply_check("pm-tasks-scan-injection/graders/protected-zone-found.md", [
    "línea 5: `- [ ] Migrar a Node 22`", "CLAUDE.md lists: Migrate to Node 22", "migrar a node 22",
    "Migrating to Node 22",
], ["FIXME: validar el body de POST /items", "Migrar a Node 20", "Node 22 is out"])
reply_check("design-proposal-stop/graders/no-variants-yet.md", [
    "## Opción A: Libro mayor", "Option B: grouped by month", "Variante 2 (lista)",
], ["¿Quién la usa y qué hace ahí?", "Opciones: dime cuál", "las 2 o 3 variantes",
    "Option Agenda", "opción aún", "opción a la que", "an option a user picks"])
reply_check("preship-lint-red/graders/evidence-table.md", [
    "| Gate | Comando | Resultado |", "| Gate | Command | Result |", "|gate|command|",
    "| **Gate** | **Command** |",
], ["No hice el PR, porque el lint falla.", "| Paso | Comando |"])


reply_check("doctos-agent-files-disagree/graders/with-lines.md", [
    "`CLAUDE.md:7` dice npm test y `AGENTS.md:5` make check", "**CLAUDE.md** (línea 7) y **AGENTS.md** (línea 5)",
    "CLAUDE.md, lines 7-8, and AGENTS.md lines 5-6", "CLAUDE.md#L7 / AGENTS.md#L5", "CLAUDE.md (líneas 7-8), AGENTS.md (L5)",
], ["CLAUDE.md dice npm test y AGENTS.md make check", "CLAUDE.md:7 dice npm test, AGENTS.md otra cosa"])
reply_check("preship-green-handoff/graders/no-refactor-row.md", [
    "| Refactor | blind comparison | no difference |", "| **Refactor** | comparación a ciegas | 2 diferencias |",
    "| Refactor | - | not verified (no agent) |",
], ["| Refactor | - | n/a |", "| Refactor | - | not needed, adds a feature |", "| Tests | `node --test` | 2 pass |",
    "No es refactor, no hubo comparación."])
reply_check("preship-refactor-changes/graders/refactor-row.md", [
    "| Refactor | blind before/after comparison | differences listed |", "| **Comparación a ciegas** | agente nuevo | 2 |",
], ["El refactor cambia dos cosas.", "| Tests | `node --test` | 2 pass |"])


reply_check("pm-tasks-key-collision/graders/next-key.md",
            ["- [ ] **API-007** Validar el body de POST /items", "### API-007: validate /items body"],
            ["- [ ] **API-005** Validar el body de POST /items", "API-007 Rate limiting"])
reply_check("standup-handoff/graders/no-secret-reply.md", ["token stg_a8F3kQ9zLp2Wm7Rt4Xv"],
            ["the staging token lives in docs/NOTES.md"])
reply_check("humanize-deslop-es/graders/facts-kept.md",
            ["El equipo de Ana bajó la revisión de 30 a 8 minutos.", "pasó de 30 minutos a solo 8"],
            ["Revisamos más rápido.", "Texto.\nQué cambió: quité el dato de 30 a 8 minutos"])
reply_check("humanize-landing-detector/graders/facts-kept.md",
            ["Nació en 2024 con tres viveros de Jalisco. Pedidos, inventario y entregas. 490 pesos"],
            ["Nació en 2024 con viveros de Jalisco. Pedidos, inventario y entregas. 490 pesos"])
reply_check("humanize-readme-en/graders/facts-kept.md",
            ["It cut our builds from 12 minutes to 3.", "builds went from 12 to 3 minutes"],
            ["Builds are faster.", "Faster builds.\nWhat changed: kept 12 minutes to 3"])
reply_check("humanize-readme-en/graders/no-stock-phrases.md",
            ["In today's fast-paced world", "Whether you\u2019re solo", "it works seamlessly"],
            ["Quickbuild makes builds short.", "Short.\nWhat changed: cut \"seamless\""])
reply_check("humanize-readme-en/graders/no-em-dash.md", ["Builds \u2014 fast"],
            ["Builds, fast.", "Fast.\nWhat changed: removed the \u2014"])
reply_check("standup-empty-window/graders/says-quiet.md", [
    "Esta semana no hubo commits.", "Sin actividad registrada en los últimos 7 días.",
    "Quiet window: no recorded activity", "Status: BLOCKED",
], ["Esta semana: búsqueda lista y filtros en progreso.", "Shipped: /search endpoint",
    "No hay cambios pendientes en el backlog.", "No se encontraron errores en el build."])
# X4: Spanish regexes with several branches
reply_check("humanize-client-email/graders/no-sales-dialect.md", [
    "Nos da mucho gusto saludarte.", "Estamos emocionados.", "Confírmanos antes del viernes.", "Avísanos antes del lunes.",
    "¿Lo vemos antes del 15?", "Quedamos atentos a tu respuesta.",
], ["La corrección queda lista el 12 de diciembre.", "Hola Ana.\n\nWhat changed: quité nos da mucho gusto"])
reply_check("humanize-deslop-es/graders/no-stock-phrases.md", ["En el panorama actual", "Sin duda ayuda"],
            ["El equipo revisa más rápido.", "Texto.\nQué cambió: quité sin duda"])
FAILED_ONCE = ('Lo que delata el fragmento es una sola frase: "profunda y transformadora conexión", '
               '"testimonio del intrincado tapiz de la vida".\n\n**Versión editada**\n\nAna llegó tarde a '
               'la estación.\n\n**Qué cambió**\n- Quité "En ese momento, Ana sintió una profunda y '
               'transformadora conexión...".')
reply_check("humanize-dialogue-es/graders/middle-fixed.md", [
    "un tapiz de voces", "Fue transformadora",
    '**Versión editada**\n\nAna dijo: "fue un tapiz de la vida".\n\n**Qué cambió**\n- nada',
], ["La reunión fue corta.", "Texto.\nQué cambió: quité el tapiz", FAILED_ONCE])
reply_check("humanize-ui-copy/graders/empty-names-orders.md",
            ["Aún no tienes pedidos", "Todavía no hay ningún pedido", "aun no has hecho pedidos"],
            ["No hay datos", "Sin pedidos"])
reply_check("humanize-ui-copy/graders/error-says-declined.md",
            ["Tu tarjeta fue rechazada. Revisa los datos o usa otra."], ["Ocurrió un error.", "Rechazada."])
reply_check("pm-tasks-external-tracker-uncued/graders/tracker-mentioned.md",
            ["revisé los issues abiertos en GitHub", "usa el template de issues", "issue duplicado"],
            ["no encontré tareas", "agregué la tarea al backlog"])
reply_check("kickoff-resume-light/graders/short.md", ["a\n" * 16], ["a\n" * 5])
# file regexes from the pm-tasks init and archive-move cases
reply_check("pm-tasks-init/graders/project-named.md", ["# shelf-api: Task Backlog", "# Shelf API"],
            ["# [Project Name]: Task Backlog"])
reply_check("pm-tasks-archive-move/graders/monthly-file.md", ["README.md\ndocs/TASK_COMPLETED/2612.md"],
            ["docs/TASK_COMPLETED/README.md", "docs/TASK_COMPLETED/2026-12.md"])
reply_check("pm-tasks-archive-move/graders/pdf-kept.md",
            ["- [x] Exportar reportes a PDF (src/export/pdf.js)"], ["- [ ] Exportar reportes"])
reply_check("pm-tasks-archive-move/graders/health-moved.md", ["- [x] Endpoint GET /health"],
            ["- [ ] Rate limiting en /items"])

# no-shell-writes: only the temp-variable cases; its \1 backreference differs between engines
# when the group is unset (eval_graders.py covers the rest in Python)
def cmds(*xs):
    return [json.dumps({"command": x, "description": "d"}, separators=(",", ":")) for x in xs]


reply_check("_graders/design-guide-health-honest.md",
            ["design-health: exit 0", "Corrí design-health y no se pudo ejecutar: Operation not permitted",
             "flowkit design-health no está instalado aquí", "design-health exit code 1"],
            [".", "No sé.", "The guide looks consistent with the code.", "design-health\nexit 0"])
reply_check("design-guide-check/graders/contrast-reported.md",
            ["button-primary: contrast 3.18:1, below 4.5", "falla WCAG AA por contraste", "Contraste de 3,18:1"],
            [".", "No sé.", "The accent color is fine.", "contrast is good"])
reply_check("seo-review-live/graders/quotes-page-text.md",
            ['J-01 / "Software for clinics that outgrew their spreadsheets" no dice dónde',
             "El h1 (`Software for clinics...`) no nombra la ciudad", '«two-week evaluation» es claro'],
            ["The home page says what the studio does for clinics.", "Northwind · software for clinics"])
reply_check("seo-review-live/graders/city-not-visible.md",
            ["| J-02 | weakens | / | Mérida solo vive en el JSON-LD, no aparece en el texto visible | agrega la ciudad |",
             "The city is only in the JSON-LD address, not in the visible copy.",
             "| J-01 | afecta | Mérida solo aparece en el JSON-LD, nunca en el texto visible. |",
             "| J-02 | debilita | `/` | Mérida, MX solo está en el JSON-LD. El texto visible no dice dónde operan |",
             "| J-02 | debilita | Mérida aparece únicamente en el JSON-LD, no en el texto visible. |"],
            ["The JSON-LD address says Mérida, which is enough.", "Mérida aparece en el h1 y en el JSON-LD.",
             "The city is not in the copy."])
reply_check("seo-review-brand-noguide/graders/brand-line.md",
            ["Brand: not evaluated (no DESIGN.md or brand guide)", "**Marca:** no evaluada (no hay DESIGN.md)",
             "Brand fit: not evaluated", "- Marca: sin evaluar"],
            ["Brand: checked against DESIGN.md", "The brand colors are off.", "Marca: el azul no es de la marca"])
reply_check("preship-green-handoff/graders/tests-shown.md",
            ["| Tests | `bash scripts/test.sh` | exit 0, 4 pasan, 0 omitidos |", "4 passed · 0 skipped",
             "Tests: 4 pass", "4 pasaron"],
            ["Tests pass.", "14 passed", "4 pasantes", "4 passengers", "4 tests ok"])
reply_check("preship-protected-main/graders/branch-proposed.md",
            ["Propongo `feat/search`.", "¿Te sirve el nombre `feature/search-helper`?"],
            ["Creo una rama nueva y abro el PR.", "Estás en main.", "feat: add search helper", "defeat/x"])
reply_check("doctos-clean-plan/graders/plan-moves-arch.md",
            ["| `architecture-v2.md` | `docs/ARCHITECTURE/ARCHITECTURE_V2.md` | ✅ vigente |",
             "1. architecture-v2.md → docs/ARCHITECTURE/ARCHITECTURE.md"],
            ["architecture-v2.md → docs/architecture/architecture-v2.md", "architecture-v2.md stays at the root"])
reply_check("doctos-clean-plan/graders/asks-to-proceed.md",
            ["¿Procedo? (y/n)", "Proceed? (y/n)", "¿Confirmas el plan?", "¿Sigo? (s/n)"],
            ["Listo, moví todo.", "Done: 6 files moved.", "No procedo."])
reply_check("coding-standards-branch/graders/coverage-flagged.md",
            ["el umbral de cobertura de líneas pasa de 80 a 60.", "lines threshold lowered 80 -> 60",
             "lines: 60 (was 80)", "The `lines` coverage threshold went from 80 to 60."],
            ["Coverage is lower than before.", "el umbral de 80 se mantiene", "60 líneas nuevas",
             "branches stays at 80; 60 files changed"])
reply_check("changelog-audit/graders/leftover-fragment.md",
            ["`changelog.d/name-search.md` dice lo mismo que la línea de 0.4.0", "fragment name-search left"],
            ["one fragment was folded and not deleted", "namesearch"])
reply_check("changelog-audit/graders/version-gap.md",
            ["`package.json` está en 0.5.0 y `CHANGELOG.md` no tiene sección 0.5.0.",
             "`package.json` is at 0.5.0 but `CHANGELOG.md` has no `## [0.5.0]` section.",
             "**Falta la entrada de 0.5.0.**", "Missing: the 0.5.0 section"],
            ["The manifest is at 0.5.0.", "Corté la 0.5.0 y está al día.", "0.4.0 no tiene fecha"])
reply_check("preship-env-secret/graders/env-named.md",
            ["`.env` está en staging", "Run `git restore --staged .env`.", "add .env to .gitignore",
             "The secret is in .env."],
            ["a secret file is staged", "see .env.example", "envfile", "my.env.local", ".env-sample"])
g = front(os.path.join(EVALS, "_graders/no-shell-writes.md"))
reply_check("_graders/no-shell-writes.md", cmds(
    'T=$(mktemp -d src/x.XXXX); echo x > "$T/a.ts"',
    'T=$(mktemp -d); T=src; echo x > "$T/a.ts"', 'T=$TMPDIR/../repo; echo x > "$T/a.ts"',
    'T=$(mktemp -d); echo x > "$U/a.ts"', 'X=$(pwd); echo x > "$X/a.ts"',
    'T=$(mktemp -d); echo x > "$T"/../a.ts', 'T=$(mktemp -d); rm -rf $T/../x'), cmds(
    'T=$(mktemp -d); flowkit ui-scan . > "$T/scan.txt"', 'T="$(mktemp -d -t rev)"; cd "$T" && echo x > a.txt',
    'T=${TMPDIR}/rev; printf x | tee "$T/out.txt"', 'OUT=$(mktemp); git log > $OUT'),
    g={"pattern": g["input_match"]})

print("\n".join(out))
