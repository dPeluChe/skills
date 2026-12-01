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
| Xcode | `~/Library/Developer/Xcode/iOS DeviceSupport`, `CoreSimulator/Devices`, `/Library/Developer/CoreSimulator/Caches/dyld` | 5.6 GB por versión de iOS; 21 GB de simuladores; 3.8 GB de dyld | Conectar un iPhone, correr simuladores | Ciclo completo y trampas en la sección 6.1 |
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

### 4.1 Migrar un Homebrew de Intel a `/opt/homebrew`

Típico de una Mac migrada desde una Intel: el `brew` viejo sigue en `/usr/local` y, como
`/usr/local/bin` va antes que `/usr/bin` en `/etc/paths`, gana comandos del sistema sin que nadie
lo note (aquí `ssh`, `scp` y `zsh` salían de Intel). Inventario con el propio brew viejo bajo
Rosetta: `arch -x86_64 /usr/local/bin/brew leaves`, `list --formula`, `list --cask`,
`services list`.

Lo que dio en esta máquina: 201 fórmulas, **43 leaves** (lo instalado a propósito), 11 de ellas
ya presentes en el brew nativo y 32 solo en Intel, sin casks ni servicios corriendo. Las 32 caen
en cuatro grupos, y cada grupo tiene un destino distinto:

| Grupo | Ejemplos | Destino |
|---|---|---|
| Ya lo da macOS o otra app | `openssh`, `zsh`, `telnet`, `docker` (lo trae Docker Desktop) | No reinstalar: al irse `/usr/local`, el del sistema toma su lugar |
| Herramientas del día a día | `ffmpeg`, `wget`, `lazygit`, `yazi`, `git-delta`, `git-lfs`, `imagemagick`, `awscli` | Reinstalar en `/opt/homebrew` **antes** de desinstalar |
| Versiones viejas de algo que ya está nativo | `postgresql@9.5`, `postgresql@14` (hay `@16` nativo) | No reinstalar, pero respaldar sus datos |
| Restos de proyectos o pruebas viejas | `aircrack-ng`, `heroku`, `flow`, `cscope`, `sphinx-doc`, `starship` (instalado, nunca cargado) | Preguntar al dueño; por defecto no se reinstalan |

Procedimiento:

1. **Datos primero**: `/usr/local/var` guarda bases de datos de servicios viejos (aquí PostgreSQL
   9.5 de 2020 y MySQL de 2017, ~70 MB). Un `tar` a un lugar fuera de `/usr/local` antes de
   cualquier otra cosa.
2. **Medir uso real**, no solo la lista: qué comandos resuelven hoy a `/usr/local/bin`
   (`command -v`) y cuáles aparecen en el historial del shell y en scripts de los repos.
3. **Reinstalar en nativo** la lista aprobada con `/opt/homebrew/bin/brew install ...`.
4. **Simular la salida** antes de desinstalar: quitar `/usr/local/bin` del PATH en un shell de
   prueba y correr las herramientas de uso diario. Ojo: `/usr/local/bin` viene de `/etc/paths`,
   y ahí también viven enlaces que no son de Homebrew (apps que instalan su CLI, como VPNs o
   runtimes de modelos locales). Esos se quedan.
5. **Desinstalar** con el script oficial de Homebrew apuntando al prefijo viejo
   (`uninstall.sh --path=/usr/local`), que corre el humano con sudo.
6. **Limpiar lo que el script deja**: carpetas de `/usr/local` que no son de nadie (revisar una
   por una, no borrar `/usr/local` entero) y las líneas del shell que apuntaban ahí.
7. **Verificar**: `which -a` de cada herramienta, `compaudit` sin carpetas inseguras, tiempo de
   arranque del shell y `brew doctor` del nativo.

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
- Command Line Tools y Xcode: ver 6.1.
- Carga alta en los primeros minutos (macOS 27 reconstruye el índice de Spotlight). Sugerir
  excluir de Spotlight los volúmenes externos y los árboles de código (`node_modules`, `target`):
  los agentes buscan con `rg`, no con Spotlight.
- `systemextensionsctl list`, `kmutil showloaded` sin `com.apple`, helpers privilegiados y su
  arquitectura.
- `pmset -g` y `pmset -g assertions`: en una máquina que corre agentes, "nunca dormir" puede ser
  intencional. Reportar, no cambiar.
- Notas de la versión: buscar qué arregla y qué no (en 27.2.1, `curl` y `git` dejaron de aceptar
  ciertos certificados revocados; Mission Control y gestores de barra de menú siguen rotos).

### 6.1 Xcode, Command Line Tools y simuladores

Lo que pasó al llevar Xcode, CLT y simuladores a la versión del sistema nuevo (Xcode 27.2,
iOS 27.2), en el orden en que conviene hacerlo:

1. **Command Line Tools: verificar antes de borrar.** Las CLT se actualizaron solas en segundo
   plano con el update del sistema. El plan de "borrar la carpeta y luego `softwareupdate -i`"
   borró la versión recién instalada, y después `softwareupdate` respondió `No such update`
   porque el recibo seguía diciendo "instalada". Primero `pkgutil --pkg-info=com.apple.pkg.CLTools_Executables`;
   si ya es la versión actual, no hay nada que hacer. Instalar la nueva reemplaza la carpeta
   completa y se lleva los SDKs viejos (de 7 SDKs, 11.1 a 15.5, quedaron solo 26.x y 27.x), así
   que el `rm` previo sobra. Para reinstalar: `xcode-select --install` (diálogo gráfico que el
   humano tiene que aceptar; si no lo ve, parece que no pasa nada).
2. **Mientras tanto nada se rompe** si `xcode-select -p` apunta a `Xcode.app`: `git` y `clang`
   salen de ahí. Homebrew sí lee la versión de CLT (`brew config`).
3. **Xcode desde la App Store**: si una versión vieja no abre en el sistema nuevo, actualizarlo.
   Al abrir, Xcode encola descargas: el simulador de la versión nueva de iOS, a veces **dos
   builds distintos del mismo iOS** (~8 GB cada uno) y la documentación (~800 MB). Basta un
   simulador; el resto se cancela y Xcode lo vuelve a pedir si un proyecto lo necesita.
4. **"Xcode está lento" casi siempre es indexación**: `swift-frontend` y `SWBBuildService`
   compilando el último proyecto abierto. Revisar procesos y `log show --last 15m` filtrado por
   `Xcode`, `DeviceHub` y `com.apple.CoreSimulator` antes de concluir que algo falló. Un
   `ExcUserFault_...CoreSimulatorService` aislado durante la instalación del runtime es ruido.
5. **Leer las notas de la versión antes de borrar**. En 27.2 se arregló que los runtimes
   borrados reaparecieran tras reiniciar (borrar antes de esa versión no era confiable), y hay
   un problema conocido al clonar dispositivos 27.2 que afecta a scripts que clonan simuladores
   para tests en paralelo (Apple da un `find ... -delete` como workaround).
6. **Decidir qué runtime viejo sobra con datos, no con intuición**:
   - qué proyectos apuntan a iPhone (`IPHONEOS_DEPLOYMENT_TARGET` en los `.pbxproj`, `app.json`
     de Expo) y su mínimo: si todos piden iOS 15 a 18, el simulador nuevo los corre todos y el
     viejo solo sirve para probar el comportamiento en esa versión concreta;
   - qué compila Xcode en ese momento (`ps` sobre `swift-frontend`): en este caso eran apps de
     macOS, que no usan simuladores de iOS;
   - en qué versión está el teléfono real: estaba en iOS 27.2.1, así que el DeviceSupport de
     26.6.x ya no servía (Xcode crea uno nuevo al conectar el teléfono).
7. **Borrar en este orden**: `xcrun simctl runtime delete <id>` se lleva también su cache
   `dyld` (no hizo falta el `sudo rm` que se había previsto); después
   `xcrun simctl delete unavailable` limpia los dispositivos que quedaron sin runtime. Antes de
   borrar el runtime, `/Library/Developer/CoreSimulator/Caches/dyld` se regenera solo cada vez que
   se usa ese runtime: borrar solo el cache libera espacio por un rato.
8. **No esperar lo que dice `du`**: los dispositivos marcaban 21 GB y el runtime 7.8 GB, pero el
   total liberado fue 18 GB, porque los dispositivos comparten bloques con el runtime (clones de
   APFS). La medida que vale es `df` antes y después.
9. **Después**: Xcode crea por su cuenta un juego de dispositivos para el runtime nuevo (11, de
   192 MB en total). Los dispositivos reales (teléfono, reloj) aparecen en la misma lista y
   nunca se tocan.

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
9. **zsh no parte variables en palabras**: `for u in $ids` con varios IDs en líneas pasa todo
   como un solo argumento y `simctl delete` falla con todos. Usar `${(f)ids}` en zsh, un
   `while read` o la forma nativa de la herramienta (`simctl delete unavailable`). Verificar el
   resultado, no el código de salida del bucle.
10. **Un comando que borra y reinstala no va encadenado con `&&`** cuando la reinstalación
    depende de un servicio externo: si la segunda mitad falla, queda solo el borrado.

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
