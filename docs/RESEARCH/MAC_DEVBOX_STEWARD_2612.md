# Research: vigilancia y limpieza de una Mac de desarrollo con agentes (dic 2026)

> Estado: **material de campo, sin implementar**. Sale de cuatro semanas (4 nov a 1 dic 2026)
> cuidando el disco, el arranque y el sistema de una Mac Apple Silicon de 1 TB donde corren
> varios agentes de código en paralelo. La sección final propone una skill; la decisión queda
> para quien mantenga este repo.

El problema no es "limpiar la Mac" una vez. Es que con varios agentes trabajando a la vez el
disco crece decenas de GB por semana sin que nadie lo note, cada agente cree que su basura es
poca, y una limpieza mal acotada puede borrar algo que no se recupera. Lo que sigue es lo que
se encontró, cómo se midió y qué reglas de seguridad salieron de ahí.

## 1. Qué crece y quién lo genera

Magnitudes reales de esta máquina. El orden importa: lo de arriba se regenera solo y vuelve.

| Fuente | Dónde | Tamaño visto | Quién lo genera | Notas |
|---|---|---|---|---|
| Builds de Rust en debug | `<repo>/target/debug` | 66 GB un solo repo; +43 GB en 15 días entre tres repos | Agentes compilando y corriendo tests | Cada worktree tiene su propio `target/`: dos worktrees del mismo repo duplican el costo. `cargo clean` solo dentro del repo, nunca `~/.cargo/registry` (compartido) |
| Copias firmadas de Chrome | `/private/var/folders/*/X/com.google.Chrome.code_sign_clone` | `du` decía ~1 TB; liberó 8 GB | Chrome al actualizarse | Son clones APFS: `du` los cuenta completos aunque compartan bloques (ver sección 2) |
| Scratchpads de sesión | `/tmp/claude-*` | 5.2 GB | Agentes descargando, compilando o clonando en su scratchpad | Se resolvió con una regla en el CLAUDE.md global: borrar lo regenerable al terminar y reportar cuánto |
| Caches de toolchains | `~/go/pkg/mod`, `~/Library/Caches/go-build`, `~/.nvm/.cache`, `~/.cache/uv` | 2 a 10 GB cada uno | Builds y installs | `nvm cache clear` no liberó nada: hubo que borrar `~/.nvm/.cache/{bin,src}` |
| Docker | build cache, volúmenes anónimos | decenas de GB | `docker compose up` repetidos | Solo build cache y volúmenes **sin nombre**. Las imágenes y los volúmenes con nombre los decide el dueño (pruebas que se retoman) |
| Xcode | `~/Library/Developer/Xcode/iOS DeviceSupport`, `CoreSimulator/Devices`, `/Library/Developer/CoreSimulator/Caches/dyld` | 5.6 GB por versión de iOS; 21 GB de simuladores; 3.8 GB de dyld | Conectar un iPhone, correr simuladores | DeviceSupport: quedarse con la versión más nueva por dispositivo. dyld requiere sudo |
| Versiones viejas del CLI de agentes | `~/.local/share/claude/versions` y similares | ~200 MB por versión | Autoupdate | Conservar las dos últimas y solo con las sesiones cerradas |
| Descargas | `~/Downloads` | DMGs, zips de cursos, dumps de bases | Humanos | Listar por tipo y antigüedad; el humano decide |

Lección: **preguntar "quién"**, no solo "qué". El reporte útil fue "el repo X creció 40 GB desde
el lunes", porque a ese agente se le puede pedir que limpie, o pausarlo.

## 2. Medir bien antes de prometer

- **APFS clona archivos**: `du` suma bloques compartidos varias veces. La primera estimación de las
  copias de Chrome fue 800 a 950 GB; se liberaron 8. La medida real es la diferencia en
  `df -k /System/Volumes/Data` antes y después de borrar.
- **Medir, borrar, volver a medir**, y reportar el delta de `df`, no la suma de `du`.
- `diskutil info /` separa espacio libre y purgeable; los snapshots `com.apple.os.update-*` los
  gestiona el sistema y no se tocan.
- [Mole](https://github.com/tw93/Mole) (`mo clean`, `mo purge`, `mo analyze`, todos con
  `--dry-run`) sirve como segundo par de ojos. Sus límites: el escaneo de huérfanos se cayó con
  una app concreta y la inspección de login items expiró. No reemplaza revisar a mano.

## 3. Restos de apps desinstaladas

Tras un incidente donde un `rm -rf` mal acotado de un agente borró apps y datos de usuario
(incluido el buzón local de un cliente de correo, irrecuperable sin respaldo), hubo que separar
restos de apps que no vuelven de datos de apps que siguen vivas.

- Buscar por bundle id en `~/Library/{Application Support,Caches,Preferences,Containers,Group Containers,HTTPStorages,Saved Application State,WebKit,Logs}`, en `/Library/LaunchDaemons`, `~/Library/LaunchAgents` y `/Library/PrivilegedHelperTools`.
- **Un bundle id no identifica a una app**: un IDE nuevo reutilizaba el bundle id de su
  predecesor, así que borrar "lo de la app vieja" por id habría borrado la config de la nueva.
  Cruzar contra `/Applications` y contra la fecha de último uso.
- Parsear plists con `plistlib` (`python3 -I`), no con `plutil` mandando errores a stdout: eso
  produjo falsos "huérfanos".
- Daemons: `launchctl bootout system <plist>` y luego borrar plist y helper. Un `Boot-out failed: 5`
  solo significa que no estaba cargado.
- `pkgutil --forget <id>` después de borrar a mano lo que instaló un `.pkg`.
- Login items: listar y quitar con `osascript` (System Events). Antes de quitar, preguntar
  cuáles deben quedarse: las VPN o túneles suelen ser obligatorios.
- **Apps que solo existen para Intel**: `lipo -archs` sobre el ejecutable de cada `.app`.

## 4. Lenguajes y gestores de versiones

Inventario por gestor y **cruce contra lo que piden los proyectos** antes de borrar nada:
`.nvmrc`, `.node-version`, `engines`, `.python-version`, `requires-python`, `rust-toolchain`,
`go.mod`, `.ruby-version`.

| Gestor | Lo que apareció | Decisión |
|---|---|---|
| nvm | tres versiones; una duplicada por patch, otra pedida solo por un repo inactivo | Borrar las dos |
| pyenv | tres versiones, todas pedidas por proyectos | Mantener |
| uv | un CPython beta viejo | `uv python uninstall <ver>` |
| rvm, rbenv | rvm vacío pero en el PATH y cargado en `.zlogin`; rbenv con un Ruby de 2016 | Borrar ambos y sus líneas del shell |
| .NET, Mono | `~/.dotnet` sin uso desde 2022; Mono.framework 2.1 GB que metía 121 comandos al PATH vía `/etc/paths.d` | Borrar, incluido el archivo de `paths.d` |
| JDK | tres JDK 8 de Intel en `/Library/Java` | Borrar con sudo **después** de quitar `JAVA_HOME=$(/usr/libexec/java_home)` del shell, o cada terminal nueva imprime un error |
| Python.org | un framework 3.6 de 2017 en `/Library/Frameworks` | Borrar con sudo |
| **Homebrew de Intel** | `/usr/local` con 205 fórmulas (9.5 GB) y 584 comandos que resuelven ahí, incluidos `ssh` y herramientas del día a día | No se borra de un golpe: listar qué comandos se usan, reinstalarlos en `/opt/homebrew`, verificar, y solo entonces el desinstalador oficial |

Contexto que vuelve urgente lo último: **macOS 27 es la última versión con Rosetta completo**.
Todo lo que todavía es x86_64 tiene fecha de caducidad.

## 5. El shell: PATH y tiempo de arranque

El `.zshrc` lo carga cada terminal **y cada sesión de agente** (los harnesses toman una copia del
entorno interactivo). Un segundo de más se paga cientos de veces al día.

- **Rutas rotas y duplicadas**: verificar cada entrada de `$path` en un shell limpio
  (`env -i HOME=$HOME TERM=xterm-256color zsh -ilc 'print -l $path'`). Aparecieron 7 rutas que ya
  no existían (apps desinstaladas, SDKs movidos) y 2 duplicadas.
- **Líneas de instaladores** que quedan cuando la app se va: OrbStack en `.zprofile`, rvm en
  `.zlogin` y `.bashrc`, integraciones de terminales que ya no están.
- **Perfilar antes de opinar**: `zmodload zsh/zprof` al inicio de `.zshrc` y `zprof` al final.
- **Dos causas de 500 ms**, ninguna obvia:
  1. Un instalador agregaba `autoload -Uz compinit && compinit -C` al final del `.zshrc`, después
     de que oh-my-zsh ya había corrido `compinit`. Solución: mover su `fpath` antes de
     `source $ZSH/oh-my-zsh.sh` y quitar el segundo `compinit`.
  2. `compaudit` marcaba como inseguras dos carpetas de `/usr/local/share/zsh` (escritura de
     grupo, herencia del Homebrew de Intel). `compinit -i` las excluía, el conteo de archivos
     no cuadraba con el dump y el dump **se reconstruía en cada arranque**. Señal: el
     `.zcompdump-*` cambia de tamaño entre arranques. Solución: `chmod g-w` sobre esas carpetas.
  Resultado: de 0.70 s a 0.19 s.
- Los avisos `can't change option: monitor` y `gitstatus failed to initialize` en un shell sin
  TTY son ruido de la prueba, no del cambio: comparar contra la config vieja con
  `ZDOTDIR=<respaldo>` antes de culpar al cambio.
- **Secretos en el rc**: un `export API_KEY=...` en `.zshrc` viaja a todos los procesos y a las
  copias de entorno de los agentes. Señalarlo, no moverlo sin permiso.
- oh-my-zsh no depende de qué terminal se use: si zsh lo carga, lo usan todas. Medir su costo
  antes de proponer quitarlo; en este caso pesaba ~40 ms y se quedó.

## 6. Después de actualizar macOS

Checklist que salió de la actualización a 27.2.1:

- `csrutil status`: SIP apareció **desactivado** sin que nadie recordara por qué. Reactivarlo es
  solo desde Recovery (`csrutil enable`); la skill solo puede avisar.
- `fdesetup status`, firewall, Gatekeeper, `csrutil authenticated-root status`.
- `tmutil destinationinfo`: **sin respaldo configurado**. Después de un incidente con pérdida de
  datos, es el hallazgo más importante aunque no libere ni un byte.
- Command Line Tools vs Xcode: CLT de una versión anterior al sistema con 7 SDKs viejos
  (~1.4 GB). Ojo: al borrar `/Library/Developer/CommandLineTools`, `softwareupdate` deja de
  ofrecer la actualización; hay que usar `xcode-select --install`.
- Carga alta en los primeros minutos (macOS 27 reconstruye el índice de Spotlight). Sugerir
  excluir de Spotlight los volúmenes externos y los árboles de código (`node_modules`, `target`):
  los agentes buscan con `rg`, no con Spotlight.
- `systemextensionsctl list`, `kmutil showloaded` sin `com.apple`, helpers privilegiados y su
  arquitectura.
- `pmset -g` y `pmset -g assertions`: en una máquina que corre agentes, "nunca dormir" puede ser
  intencional. Reportar, no cambiar.
- Notas de la versión: buscar qué arregla y qué no (en 27.2.1, `curl` y `git` dejaron de aceptar
  ciertos certificados revocados; Mission Control y gestores de barra de menú siguen rotos).

## 7. Reglas de seguridad que salieron del trabajo

1. **Reporte completo antes de borrar**, con tamaños y qué se regenera. El dueño aprueba por
   bloque (A, B, C...) y se ejecuta solo lo aprobado.
2. **Rutas literales o `"${VAR:?}"`**, y un `case` que valide el prefijo antes de cada `rm -rf`
   en un bucle. El harness bloqueó `rm -rf "$ROOT/$p"` con razón.
3. **Nunca matar procesos por patrón** (`pkill -f`, `killall`): en la máquina corre trabajo de
   otras sesiones. Solo PIDs propios.
4. **Lo que necesita sudo lo corre el humano**, uno por uno, para ver qué falló. El prefijo `!`
   del harness no tiene TTY: cuando sudo olvida la contraseña (unos 5 minutos) falla con
   `a terminal is required`. Para tandas largas, mejor una terminal normal.
5. **Orden de dependencias explícito**: quitar `JAVA_HOME` del shell antes de borrar los JDK;
   reinstalar en `/opt/homebrew` antes de desinstalar `/usr/local`.
6. **Respaldar los rc** antes de editarlos (`~/.shell-backup-<fecha>/`) y, al terminar, verificar
   que respondan las herramientas de uso diario y medir el arranque otra vez.
7. **No tocar lo que es de otro**: imágenes y volúmenes con nombre de Docker, simuladores
   mientras alguien compila Swift, sesiones de agentes vivas.
8. Confesar el error rápido: un aviso de "reporte antes de borrar" que llega tarde se reporta
   tal cual, con lo que ya se ejecutó.

## 8. Propuesta: skill `devbox-steward`

Una skill con tres modos, todos con reporte antes de actuar.

| Modo | Disparadores | Hace |
|---|---|---|
| **audit** | "revisa el disco", "qué está creciendo", "acabo de actualizar macOS" | Solo lectura: secciones 1 a 6 en un reporte con tamaños medidos por `df`, quién lo genera y propuesta por bloques |
| **clean** | "borra lo aprobado", "haz A y E" | Ejecuta solo bloques aprobados, rutas literales, mide el delta y entrega la lista de comandos sudo para el humano |
| **watch** | "otra vez se llenó", revisión semanal | Delta contra la medición anterior guardada (por repo, por cache, por agente) y a quién pedirle que limpie |

Lo determinista (inventario, medidas, PATH, `compaudit`, checklist de seguridad) conviene como
script que la skill invoca, para que el reporte no dependa del modelo. Dónde vive ese script es la
decisión abierta:

- dentro de la skill (`scripts/`), autocontenida;
- como subcomando de flowkit (`flowkit devbox audit`), junto a `lint-health`;
- o en un CLI de operaciones aparte que ya tenga limpieza de sistema.

La skill debe leer los límites del dueño desde su config (qué no tocar, qué login items son
obligatorios, qué contenedores conservar), no traerlos escritos.
