# Research: vigilancia y limpieza de una Mac de desarrollo con agentes (dic 2026)

> Estado: **material de campo, sin implementar**. La sección 9 compara una herramienta externa del mismo problema. Sale de cuatro semanas (4 nov a 1 dic 2026)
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
| Versiones viejas del CLI de agentes | `~/.local/share/claude/versions`, `~/.local/share/devin/cli/_versions`, `~/.local/bin/*.old` | 200 a 250 MB por versión; cuatro versiones guardadas por CLI | Autoupdate | Las sesiones vivas pueden seguir en una versión que ya no es `current` (ver regla 11). Claude Code rota las suyas solo |
| VM del modo agente de la app de escritorio | `~/Library/Application Support/Claude/vm_bundles/claudevm.bundle` | 12 GB (`rootfs.img` y `sessiondata.img`, 10 GB cada uno) | La app la descarga y la actualiza con cada versión, se use o no | Se borra con la app cerrada y se vuelve a descargar al primer uso. Preguntar si se usa: aquí la última sesión tenía meses |
| Caches huérfanos | `~/.npm` | 536 MB | `npm` antes de mover su cache (`npm config get cache` apuntaba a otro lado) y `bun`, que guarda ahí sus manifiestos | `npm cache clean` limpia el cache **configurado**, no este. Comparar la ruta real antes de prometer espacio |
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

Trampas que aparecieron en el paso 2, cada una con un comando que la detecta:

- **Un comando puede ser obligatorio aunque nadie lo llame**: `git config --global --get
  filter.lfs.required` en `true` hace que cada `git clone` y `checkout` falle sin `git-lfs`.
- **Entornos virtuales construidos sobre el Python de Intel**: un `.venv` cuyo `pyvenv.cfg`
  apunta a `/usr/local` deja de arrancar al irse el prefijo. Buscar con `rg -u` sobre los
  `pyvenv.cfg` y guardar un `pip freeze` de cada uno antes de tocar nada. Si el proyecto es de
  otro equipo, el desinstalador espera a que lo recreen; aquí eso bloqueó el paso 5.
- **`rg` no ve nada si la raíz del árbol de código tiene un `.gitignore` que lo ignora todo**:
  usar `rg -u` para estas búsquedas.
- **Herramientas que no son de brew aunque vivan ahí**: el AWS CLI oficial se instala como
  `.pkg` en `/usr/local/aws-cli` (recibo `com.amazon.aws.cli2`); se reemplaza con el nativo y
  se borra con sudo más `pkgutil --forget`.
- **Bases de datos viejas**: no se arrancan sobre los datos originales. Copiar el directorio,
  `chmod 700` a la copia, levantarla bajo Rosetta en un puerto libre y sacar `pg_dumpall`.
- **Lo que se necesitará después**: un proyecto Expo que vaya a probar en Android necesita el
  SDK (`~/Library/Android/sdk`, cuyo `adb` ya es universal) y `ANDROID_HOME`. Anotarlo antes de
  borrar las herramientas Android viejas de Intel.

### 4.2 Lo que no es de Homebrew en `/usr/local`

Al quitar las fórmulas queda otra capa: instaladores `.pkg`, scripts de `pip` y `gem` de 2016,
gestores como `n`. Cada uno dejó cosas **fuera** de `/usr/local`, así que borrar solo los
binarios deja restos. El método es la documentación oficial de cada herramienta más una búsqueda
de sus dependencias: `pkgutil --pkgs`, `/Library/LaunchDaemons`, `/Library/PreferencePanes`,
`/Library/Filesystems`, `/etc/apache2/other` y las carpetas ocultas del home.

| Herramienta | Método oficial | Restos que aparecieron fuera |
|---|---|---|
| Node con `n` | `n uninstall` quita el Node activo con `npm`, `npx`, `corepack`, headers y man pages; las versiones guardadas en `/usr/local/n` van a mano | Archivos de root dentro de `include/node` y `corepack`: necesitan sudo |
| Python de python.org | Borrar el framework, `/Applications/Python 3.x` y los enlaces de `/usr/local/bin` | La carpeta de `/Applications` sobrevivió al framework |
| PHP empaquetado (2016) | Borrar `php5-*` y su enlace | `/etc/apache2/other/+php-osx.conf` carga un módulo que ya no existe: Apache fallaría al arrancar |
| Meteor | `rm -rf ~/.meteor` y el script de `/usr/local/bin` | `~/.meteor`, 1.1 GB |
| Docker Toolbox | Borrar los `docker-*.backup` | `~/.docker/machine` con una VM de VirtualBox. Solo esa subcarpeta: el resto de `~/.docker` es de Docker Desktop |
| MySQL `.pkg` | | `/Library/PreferencePanes/MySQL.prefPane` |
| macFUSE | Botón "Remove" en su panel o `uninstall_macfuse.app` dentro de `/Library/Filesystems/macfuse.fs` | Librerías y panel de OSXFUSE de años anteriores |

Antes de borrar, comprobar el reemplazo: `yarn` y `corepack` ya existían en el Node nativo. Y
tres detalles del sistema de archivos:

- `/usr/local` es de root. Aunque el contenido sea del usuario, las carpetas de primer nivel solo
  se pueden quitar con sudo: el `rm` sin sudo las vacía y las deja.
- Un binario de 2014 compilado para i386 y PowerPC (`file` lo dice) no corre desde hace años: se
  borra sin preguntar por su uso.
- Una dependencia reciente puede no tener a nadie que la use: macFUSE estaba instalado del año
  anterior y lo único que lo llamaba era un `sshfs` muerto. Preguntar al dueño antes de quitarla.

## 5. El shell: PATH y tiempo de arranque

El `.zshrc` lo carga cada terminal **y cada sesión de agente** (los harnesses toman una copia del
entorno interactivo). Un segundo de más se paga cientos de veces al día.

- **Rutas rotas y duplicadas**: verificar cada entrada de `$path` en un shell limpio
  (`env -i HOME=$HOME TERM=xterm-256color zsh -ilc 'print -l $path'`). Aparecieron 7 rutas que ya
  no existían (apps desinstaladas, SDKs movidos) y 2 duplicadas.
- **Líneas de instaladores** que quedan cuando la app se va: OrbStack en `.zprofile`, rvm en
  `.zlogin` y `.bashrc`, integraciones de terminales que ya no están.
- **Duplicados que solo aparecen al combinar archivos**: `.zshenv` agrega `~/.local/bin` con
  guarda, luego `/etc/zprofile` corre `path_helper`, que reordena el PATH y manda esa entrada al
  final, y después `.zprofile` (bloque de un instalador) la antepone sin guarda. Ninguna línea
  está repetida y aun así sale dos veces. Arreglo que sobrevive al próximo instalador:
  `typeset -U path PATH` al final de `.zprofile`.
- **Cargas repetidas**: `cargo/env` y `~/.local/bin/env` se cargaban en `.zshenv` y otra vez en
  `.zshrc`; instaladores que agregan su línea sin guarda también en `.bash_profile` y `.profile`.
- Entradas de `/etc/paths.d` que no existen (`10-cryptex`, `10-pmk-global`) las pone macOS: no se
  tocan.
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
- **Medir el arranque desde un entorno limpio**: medido desde la sesión de un agente, el shell
  hereda `FPATH` y otras variables, el dump de completados se reconstruye y el arranque parece
  el doble de lento. `env -i HOME=$HOME USER=$USER TERM=xterm-256color zsh -i -c exit` da el
  número real.
- **Secretos en el rc**: un `export API_KEY=...` en `.zshrc` viaja a todos los procesos y a las
  copias de entorno de los agentes. Señalarlo, no moverlo sin permiso. Con permiso: a un archivo
  `600` en una carpeta `700` que el rc carga si existe. Eso no basta: buscar el valor (sin
  imprimirlo) en las configs de MCP de cada agente y en sus snapshots del shell, que guardan el
  entorno completo. Si aparece en sitios que no se controlan, la única limpieza real es rotarla.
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
11. **Versiones de agentes: preguntar a los procesos, no al enlace `current`**. Con sesiones
    abiertas en un orquestador, 12 procesos seguían en la versión anterior a `current`, y un
    `.old` de otro CLI tenía 5 archivos abiertos. `lsof -a -p <pid> -d txt` dice qué versión usa
    cada proceso; `lsof +D <carpeta>` vacío confirma que una versión se puede borrar.

## 8. Propuesta: skill `devbox-steward`

Una skill con tres modos, todos con reporte antes de actuar.

| Modo | Disparadores | Hace |
|---|---|---|
| **audit** | "revisa el disco", "qué está creciendo", "acabo de actualizar macOS" | Solo lectura: secciones 1 a 6 en un reporte con tamaños medidos por `df`, quién lo genera y propuesta por bloques |
| **clean** | "borra lo aprobado", "haz A y E" | Ejecuta solo bloques aprobados, rutas literales, mide el delta y entrega la lista de comandos sudo para el humano |
| **watch** | "otra vez se llenó", revisión semanal | Delta contra la medición anterior guardada (por repo, por cache, por agente) y a quién pedirle que limpie. Incluye versiones de CLIs de agentes, la VM del modo agente y caches huérfanos |

Lo determinista (inventario, medidas, PATH, `compaudit`, checklist de seguridad) conviene como
script que la skill invoca, para que el reporte no dependa del modelo. Dónde vive ese script es la
decisión abierta:

- dentro de la skill (`scripts/`), autocontenida;
- como subcomando de flowkit (`flowkit devbox audit`), junto a `lint-health`;
- o en un CLI de operaciones aparte que ya tenga limpieza de sistema.

La skill debe leer los límites del dueño desde su config (qué no tocar, qué login items son
obligatorios, qué contenedores conservar), no traerlos escritos.

## 9. Referencia externa: SpaceGuard (revisado 9 dic 2026)

[wjayesh/spaceguard](https://github.com/wjayesh/spaceguard), MIT, en Go, solo macOS (APFS). Al
revisarlo tenía 5 días y 2 estrellas. Resuelve el mismo problema que esta propuesta: un CLI
determinista que la skill invoca (`spaceguard scan --summary`), con escaneo de solo lectura
primero y aprobación del dueño antes de actuar. Es referencia, no dependencia.

**Coincide con lo de arriba:** escaneo antes de borrar (regla 1); medir con `statfs` antes y
después, no sumando `du` (sección 2); separar lo redundante, lo regenerable y lo que es dato del
usuario; detecta `target/` de Rust, `node_modules` en worktrees, `DerivedData`, Docker, snapshots
locales de APFS y worktrees ya mergeados (este último se cruza con `flowkit janitor`, que audita
ramas y worktrees de un repo, no el disco).

**Ideas que vale tomar para `devbox-steward`:**

- **Operaciones sin pérdida**, candidatas al bloque que se puede aprobar de una vez: dedupe con
  `clonefile(2)` de APFS (no borra nada), compresión transparente de APFS para `.jsonl` y logs
  fríos (las rutas no cambian; aplica a los transcripts de `~/.claude/projects`), *freeze-dry*
  (quita solo los entornos regenerables de un worktree inactivo, conserva código y git) y
  *compost* (empaqueta una carpeta fría en `.tar.zst`, la verifica antes de quitar el original y
  nunca borra sola).
- **Memoria de lo desconocido** (*dark matter*): `classify <ruta> "<nota>"` guarda qué es una
  carpeta grande sin regla e `ignore <ruta>` la saca para siempre, así el reporte semanal no
  pregunta lo mismo. Encaja con el modo watch.
- **El "quién" en la carpeta**: marca con atributos extendidos (xattr) qué agente creó cada
  carpeta. Es la lección de la sección 1 resuelta en el origen.
- **Recibo de cada limpieza**: el delta medido de `statfs` y un registro JSON por corrida.
- **Basura de git**: borra `tmp_pack_*` y `tmp_obj_*` de packs abortados y audita packs grandes.

**Lo que no se toma:** `spaceguard init --apply` escribe un bloque propio en `~/.claude/CLAUDE.md`
y `~/.codex/AGENTS.md`, y su statusline vive en la config global de Claude; esta propuesta lee los
límites del dueño desde su config y no edita la global. Instala daemons de `launchd` (vigilante
cada 5 minutos y limpieza nocturna) y compila una app de barra de menú con clang: demasiada
superficie para un repo tan nuevo. Su guía pide al agente bajar el binario con `curl | tar`.
Para probarlo basta `spaceguard scan --summary`, sin `init`, sin daemons y sin `--apply`.
