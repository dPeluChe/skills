"""deps-scan: what a repo's dependencies and app surface can cost, measured offline.

Run by scripts/lib/deps-scan.sh as `python3 -I deps_scan.py <dir> <costs.md>`. Never installs,
builds or calls the network. Each check prints x (finding), ? (question the owner answers) or
-- (not assessed here, with the reason). An absent measurement is never a clean verdict.
Package lists come from the ```packages blocks in references/costs.md, read as written.
Exit 0 no findings (the last line says "incomplete" when a lockfile was not read), 1 findings,
2 nothing to scan.
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import deps_locks as locks  # noqa: E402
from fsutil import read, walk as walk_dirs  # noqa: E402

SKIP_DIRS = {"node_modules", "vendor", "dist", "build", "out", "target", "coverage", "__pycache__",
             "venv", "storybook-static", "playwright-report", "test-results"}
NPM_LOCKS_READ = ("package-lock.json", "npm-shrinkwrap.json")
PNPM_LOCK = "pnpm-lock.yaml"
NPM_LOCKS_UNREAD = ("yarn.lock", "bun.lockb", "bun.lock")
# a build file that names one of these installs from a lockfile, so its absence here is odd
LOCK_USE = re.compile(r"(package-lock\.json|npm-shrinkwrap\.json|pnpm-lock\.yaml|yarn\.lock|bun\.lockb?\b|npm ci\b|--frozen-lockfile|--immutable\b)")
BUILD_FILE = re.compile(r"(^|/)([^/]*Dockerfile[^/]*|Containerfile|\.github/workflows/[^/]+\.ya?ml)$")
PIPED = re.compile(r"\b(?:curl|wget)\b[^|;&]*\|\s*(?:sudo\s+(?:-\S+\s+)*)?(?:env\s+)?(?:\w+=\S*\s+)*(?:/(?:usr/)?bin/)?(?:ba|z|da)?sh\b")
# a name with no dot is this machine or a service of the same compose
DOWNLOAD = re.compile(r"\b(curl|wget)\b[^|;&]*?(https?)://(?!127\.|0\.0\.0\.0)([^\s\"'/:]*\.[^\s\"'|;&]*)[^|;&]*(\|\s*(?:sudo\s+)?(?:bsdtar|tar|zstd|unzip|gunzip|bunzip2|xz|gpg|tee|dpkg|python3?(?!\s+-[cm])|node(?!\s+-[ep])|cat\s*>)\b)?")
QUOTED_URL = re.compile(r"""(["'])(https?://[^"'\s]*)\1""")
SAVES = re.compile(r"(?:^|\s)(?:-[a-zA-Z]*[oO]|--output|--remote-name)(?:[=\s]|$)|(?<![0-9&])>\s*[^&\s]")
SAVED_AS = re.compile(r"(?:\s-[a-zA-Z]*[oO]|--output)[=\s]+[\"']?([^\s\"']+)|(?<![0-9&])>\s*[\"']?([^\s&\"']+)")
ADDED = re.compile(r"^\s*ADD\s+(?!.*--checksum)[^#]*?(https?)://(\S+)")
STEP = re.compile(r"^\s*- (?:name|run|uses|id|if|env|shell|with|working-directory):")
CHECKED = re.compile(r"sha(?:256|512)|shasum|\bgpgv\b|\bgpg\b.*--verify|cosign\s+verify|minisign\s+-\w*V|checksum", re.I)
LOOSE_INSTALL = re.compile(r"(?:\bnpm ci\b|--frozen-lockfile|--immutable)[^|;&]*\|\|\s*(?:npm|pnpm|yarn|bun)\b(?!\s+ci\b)(?![^|;&]*(?:--frozen-lockfile|--immutable))")
PY_DEV = {"pytest", "black", "flake8", "isort", "mypy", "ruff", "pylint", "tox", "pre-commit", "coverage"}
PY_LOCKS = ("uv.lock", "poetry.lock", "Pipfile.lock", "pdm.lock")
UI_DEPS = {"react", "next", "vue", "nuxt", "svelte", "@sveltejs/kit", "astro", "solid-js", "@angular/core", "expo", "react-native"}
SOURCE_EXT = (".js", ".jsx", ".ts", ".tsx", ".mjs", ".cjs", ".vue", ".svelte", ".astro", ".html", ".css", ".py")

ENV_FILE = re.compile(r"(^|/)\.env[^/]*$")
NOT_SHIPPED = re.compile(r"(^|/)(scripts|tests?|__tests__|e2e|fixtures?)/|\.(test|spec|stories)\.|\.min\.js$")
SERVER_FILE = re.compile(r"(^|/)(pages|app)/api/|^api/|(^|/)(server|convex|functions|scripts)/|\.server\.|(^|/)server\.(ts|js)$"
                         r"|(^|/)(route|middleware)\.(ts|js|mjs)$|(^|/)(next|vite|astro|nuxt|svelte)\.config\.|\.py$")
SERVER_ONLY = re.compile(r"""^\s*(import\s+['"]server-only['"]|['"]use server['"])""", re.M)
USE_CLIENT = re.compile(r"""^\s*['"]use client['"]""", re.M)
PRIVACY = re.compile(r"privac|aviso[-_]de[-_]privacidad|aviso[-_]privacidad|politica[-_]de[-_]privacidad|datenschutz", re.I)
CLIENT_SECRET = re.compile(r"\b((?:NEXT_PUBLIC_|VITE_|EXPO_PUBLIC_|REACT_APP_|PUBLIC_|NUXT_PUBLIC_|GATSBY_)[A-Z0-9_]*"
                           r"(?:SECRET|PRIVATE|API_?KEY|TOKEN|PASSWORD|PASSWD|SERVICE_ROLE|ACCESS_KEY)[A-Z0-9_]*)\b")
PUBLIC_BY_DESIGN = re.compile(r"(ANON_?KEY|PUBLISHABLE|PUBLIC_?KEY|SITE_?KEY|_URL$|_ID$|MEASUREMENT|DSN$)", re.I)
CHAT_HINT = re.compile(r"\b(useChat|chatbot|ChatWidget|role:\s*[\"']assistant[\"'])", re.I)
A1_RANK = {"client": 0, "server": 1, "env": 2}


def downloads(line, docker):
    """(scheme, name of the file) of what a line brings and keeps: a call to an API keeps nothing."""
    added = ADDED.match(line) if docker else None
    if added:
        yield added.group(1), os.path.basename(added.group(2)) or added.group(2)
    line = QUOTED_URL.sub(lambda m: re.sub(r"[|;&]", "_", m.group(2)), line)
    for m in DOWNLOAD.finditer(line):
        tool, scheme, url, pipe = m.groups()
        saved = SAVED_AS.search(m.group(0))
        name = (saved.group(1) or saved.group(2)) if saved else url.split("?")[0]
        if name == "/dev/null" or "--spider" in m.group(0) or not (pipe or tool == "wget" or SAVES.search(m.group(0))):
            continue
        yield scheme, os.path.basename(name.rstrip("/")) or url


def packages(md):
    """{'senders': {...}, 'billed': {...}, 'hosts': {file: label}, 'biometric': {...}, 'install-ok': {...}}"""
    out = {}
    text = open(md, encoding="utf-8").read()
    for block in re.findall(r"```packages\n(.*?)```", text, flags=re.S):
        key = None
        for line in block.split("\n"):
            m = re.match(r"([\w-]+):\s*(.*)", line)
            key, rest = (m.group(1), m.group(2)) if m else (key, line)
            if key:
                out.setdefault(key, set()).update(t.strip() for t in rest.split(",") if t.strip())
    hosts = {}
    for t in out.get("hosts", ()):
        f, _, label = t.partition("=")
        hosts[f.strip()] = label.strip() or f.strip()
    out["hosts"] = hosts
    return out


def walk(root):
    for d, files in walk_dirs(root, lambda x: x in SKIP_DIRS or (x.startswith(".") and x != ".github")):
        for f in files:
            yield os.path.join(d, f)


def npm_deps(pkg):
    out = {}
    for k in ("dependencies", "devDependencies", "optionalDependencies", "peerDependencies"):
        v = pkg.get(k)
        if isinstance(v, dict):
            out.update({n: str(s) for n, s in v.items()})
    return out


def py_deps(text):
    names = set()
    for m in re.finditer(r"^\s*([A-Za-z0-9_.\-]+)\s*(?:\[[^\]]*\])?\s*(?:[<>=!~;@]|$)", text, re.M):
        names.add(m.group(1).lower())
    for m in re.finditer(r"[\"']([A-Za-z0-9_.\-]+)\s*(?:\[[^\]]*\])?\s*(?:[<>=!~;@][^\"']*)?[\"']", text):
        names.add(m.group(1).lower())
    return names


class Scan:
    def __init__(self, root, pk):
        self.root, self.pk = root, pk
        self.findings, self.questions, self.gaps, self.oks = [], [], [], []
        self.apps = {}          # project dir -> set of dependency names
        self.ui = set()         # project dirs whose runtime dependencies include a UI framework
        self.unread = []        # lockfiles found and not read: the scan is incomplete
        self.lock_uses = []     # (build file, the lockfile or flag it names)
        self.lock_dirs = set()  # folders with an npm, pnpm, yarn or bun lockfile
        self.locks_read = set()

    def rel(self, p):
        return os.path.relpath(p, self.root)

    def npm(self, pj):
        d = os.path.dirname(pj)
        try:
            pkg = json.loads(read(pj) or "{}")
        except ValueError:
            self.gaps.append("%s does not parse as JSON" % self.rel(pj)); return
        deps = npm_deps(pkg)
        if not deps:
            return
        self.apps.setdefault(d, set()).update(deps)
        if UI_DEPS & set(pkg.get("dependencies") or {}):
            self.ui.add(d)
        here = self.rel(pj)
        foreign = []
        for n, spec in sorted(deps.items()):
            s = spec.strip()
            if re.match(r"(git\+|git:|github:|gitlab:|bitbucket:|https?:)", s):
                foreign.append(("D3 non-registry source", here, "%s -> %s" % (n, s[:70])))
            elif s in ("*", "latest", "x", ""):
                self.findings.append(("D4 floating version", here, "%s: \"%s\" resolves to whatever is newest" % (n, s)))
        lock_dir = next((x for x in self._up(d) if x in self.lock_dirs
                         and (x == d or locks.npm_covers(x, os.path.relpath(d, x).replace(os.sep, "/")))), None)
        lock = lock_dir and next((os.path.join(lock_dir, l) for l in NPM_LOCKS_READ if os.path.isfile(os.path.join(lock_dir, l))), None)
        if not lock:
            self.findings.extend(foreign)
        if not lock_dir:
            self.no_lock(here, d)
        elif lock_dir not in self.locks_read:   # once, whichever package of the workspace comes first
            self.locks_read.add(lock_dir)
            if lock:
                self.npm_lock(lock)
            elif os.path.isfile(os.path.join(lock_dir, PNPM_LOCK)):
                self.pnpm_lock(os.path.join(lock_dir, PNPM_LOCK))
            else:
                unread = next(l for l in NPM_LOCKS_UNREAD if os.path.isfile(os.path.join(lock_dir, l)))
                self.not_read(os.path.join(lock_dir, unread), "only package-lock.json and pnpm-lock.yaml are")

    def _up(self, d):
        while d.startswith(self.root):
            yield d
            if d == self.root:
                return
            d = os.path.dirname(d)

    def no_lock(self, here, d):
        # with a lockfile somewhere in the tree, a build file elsewhere may be about that one
        uses = [u for u in self.lock_uses if not self.lock_dirs or os.path.dirname(os.path.join(self.root, u[0])) == d]
        if uses:
            self.questions.append(("D1 no lockfile in this tree", here, "%s uses %s: is this a partial copy of the repo, or is the lockfile not committed?" % uses[0]))
        else:
            self.findings.append(("D1 no lockfile", here, "installs resolve fresh versions on every machine and CI run"))

    def not_read(self, lock, why):
        self.unread.append(self.rel(lock))
        self.gaps.append("D2 install scripts, D3 resolved sources: %s is not read (%s)" % (self.rel(lock), why))

    def foreign_source(self, lock, name, url):
        self.findings.append(("D3 resolved outside the npm registry", self.rel(lock),
                              "%s <- %s (integrity pinned by the lockfile; who controls that URL?)" % (name, url[:70])))

    def install_scripts(self, lock, ids, name_of, maybe=()):
        """D2 for packages known to run code at install: native builds on the list are not asked about."""
        ok = self.pk.get("install-ok", set())
        listed = lambda n: n in ok or n.split("/")[0] + "/*" in ok  # noqa: E731
        known = sorted({i for i in ids if listed(name_of(i))})
        maybe = sorted(n for n in maybe if not listed(n))
        if maybe:
            self.gaps.append("D2 install scripts: %d optional package(s) in %s may run code at install (%s); pnpm marks them without opening them"
                             % (len(maybe), self.rel(lock), ", ".join(maybe[:12])))
        asked = sorted(set(ids) - set(known))
        if asked:
            self.questions.append(("D2 install scripts", self.rel(lock), "%d package(s) run code at install (%s): does the build need them, or does it work with --ignore-scripts?"
                                   % (len(asked), ", ".join(asked[:12]))))
        if known or not (asked or maybe):
            what = "%d known native build(s) not asked" % len(known) if asked else "only known native builds (%s)" % ", ".join(known[:6]) if known else "none"
            self.oks.append("D2 install scripts: %s in %s" % (what, self.rel(lock)))

    def pnpm_lock(self, lock):
        try:
            pkg = json.loads(read(os.path.join(os.path.dirname(lock), "package.json")) or "{}")
        except ValueError:
            pkg = {}
        version, foreign, builds, maybe = locks.pnpm_lock(read(lock, 50_000_000))
        if not version:
            self.not_read(lock, "no lockfileVersion, or too large"); return
        for key, url in foreign:
            self.foreign_source(lock, locks.pnpm_name(key), url)
        workspace = read(os.path.join(os.path.dirname(lock), "pnpm-workspace.yaml"))
        allowed = locks.pnpm_allowed(pkg, workspace)
        if re.search(r"^dangerouslyAllowAllBuilds:\s*true", workspace, re.M):
            self.questions.append(("D2 install scripts", self.rel(lock), "dangerouslyAllowAllBuilds lets every dependency run code at install: which ones need it?"))
        elif allowed is not None:
            self.install_scripts(lock, allowed, str)
        elif float(version.split(".")[0]) < 9:
            self.install_scripts(lock, builds, str, maybe)
        else:
            self.gaps.append("D2 install scripts: %s (version %s) does not record them and no allowBuilds or onlyBuiltDependencies says which may run; `pnpm ignored-builds` lists them" % (self.rel(lock), version))

    def npm_lock(self, lock):
        try:
            pkgs = json.loads(read(lock, 50_000_000) or "{}").get("packages")
        except ValueError:
            self.gaps.append("%s does not parse" % self.rel(lock)); return
        if not isinstance(pkgs, dict):
            self.gaps.append("D2/D3: %s is lockfileVersion 1 (no per-package install-script flag)" % self.rel(lock)); return
        scripts = []
        for path, meta in pkgs.items():
            if not path or not isinstance(meta, dict) or meta.get("link"):
                continue
            name = "%s@%s" % (meta.get("name") or path.split("node_modules/")[-1], meta.get("version", "?"))
            if meta.get("hasInstallScript"):
                scripts.append(name)
            res = meta.get("resolved", "")
            if res and not res.startswith((locks.REGISTRY, "file:")):
                self.foreign_source(lock, name, res)
        self.install_scripts(lock, scripts, lambda i: i.rsplit("@", 1)[0])

    def build_file(self, p, text):
        """D7 and D1 in a Dockerfile, or in a workflow step by step."""
        here = self.rel(p)
        lines = re.sub(r"\\\n", " ", text).splitlines()
        docker = not p.endswith((".yml", ".yaml"))
        step, steps = 0, []
        for ln in lines:
            step += docker or bool(STEP.match(ln))
            steps.append(step)
        checks = [(steps[i], ln) for i, ln in enumerate(lines) if CHECKED.search(ln)]
        for i, ln in enumerate(lines):
            shown = " ".join(ln.split())[:90]
            if PIPED.search(ln):
                self.findings.append(("D7 download run as it comes", here, "%s: whoever controls that URL runs code in the build" % shown))
            else:
                for scheme, name in downloads(ln, docker):
                    # in its own step any check counts; in another one it has to name this file
                    if any(s == steps[i] or re.search(r"(?<![\w.-])%s(?![\w-])" % re.escape(name), c) for s, c in checks):
                        continue
                    over = "over plain HTTP, so anybody on the way can change it" if scheme == "http" else "is it pinned to a version, and who checks what arrives?"
                    self.questions.append(("D7 download with no checksum", here, "%s: %s" % (shown, over)))
                    break
            if LOOSE_INSTALL.search(ln):
                self.findings.append(("D1 lockfile made optional", here, "%s: when the lockfile does not match, it installs what is newest" % shown))

    def python(self, p, is_req):
        text = read(p)
        names = py_deps(text) if is_req else py_deps("\n".join(re.findall(r"dependencies\s*=\s*\[(.*?)\]", text, re.S)))
        if not names:
            return False
        d = os.path.dirname(p)
        self.apps.setdefault(d, set()).update(names)
        dev = sorted(names & PY_DEV)
        if dev and os.path.basename(p) == "requirements.txt":
            self.questions.append(("D8 dev tools with the runtime ones", self.rel(p), "%s: does production install this file?" % ", ".join(dev)))
        if is_req and not any(os.path.isfile(os.path.join(d, l)) for l in PY_LOCKS):
            loose = [ln.strip() for ln in text.splitlines() if ln.strip() and not ln.strip().startswith(("#", "-")) and "==" not in ln]
            if loose:
                self.findings.append(("D4 unpinned requirement", self.rel(p), "%d line(s) without ==, e.g. %s" % (len(loose), loose[0][:40])))
        dep_text = text if is_req else "\n".join(re.findall(r"dependencies\s*=\s*\[(.*?)\]", text, re.S))
        for ln in dep_text.splitlines():
            if re.search(r"(^\s*git\+|@\s*(git\+|https?://)|^\s*https?://)", ln.strip().strip("\"',")) and not ln.strip().startswith("#"):
                self.findings.append(("D3 non-registry source", self.rel(p), ln.strip()[:70]))
        return True

    def app(self, proj, files):
        """A checks for one project: its own files and dependencies, never a sibling's."""
        deps, label = self.apps.get(proj, set()), self.rel(proj)
        seen, fonts, chat = {}, [], []
        for p in files:
            r = self.rel(p)
            if not (p.endswith(SOURCE_EXT) or ENV_FILE.search(r)):
                continue
            text = read(p)
            if not text:
                continue
            if NOT_SHIPPED.search(r) and not ENV_FILE.search(r):
                continue
            if ENV_FILE.search(r):
                kind = "env"
            elif USE_CLIENT.search(text):
                kind = "client"
            else:
                kind = "server" if SERVER_FILE.search(r) or SERVER_ONLY.search(text) else "client"
            for m in CLIENT_SECRET.finditer(text):
                v = m.group(1)
                if not PUBLIC_BY_DESIGN.search(v) and (v not in seen or A1_RANK[kind] < A1_RANK[seen[v][0]]):
                    seen[v] = (kind, r)
            if "fonts.googleapis.com" in text or "fonts.gstatic.com" in text:
                fonts.append(r)
            if CHAT_HINT.search(text):
                chat.append(r)
        for v, (kind, r) in sorted(seen.items()):
            if kind == "client":
                self.findings.append(("A1 secret in the client bundle", r, "%s: read by code outside a server-only file; the prefix inlines it into the browser bundle" % v))
            elif kind == "server":
                self.questions.append(("A1 public prefix on a secret", r, "%s is read server-side only today; drop the prefix so a future client import cannot ship it" % v))
            else:
                self.questions.append(("A1 public prefix on a secret", r, "%s is defined but no code reads it; remove it or drop the prefix" % v))
        if fonts:
            self.findings.append(("A2 remote Google Fonts", fonts[0], "%d shipped file(s) load fonts from Google at runtime (each visit sends the IP); self-host them" % len(fonts)))
        if proj in self.ui:
            if any(PRIVACY.search(self.rel(p)) for p in files):
                self.oks.append("A3 privacy page: %s has a privacy route or file" % label)
            else:
                self.findings.append(("A3 no privacy page", label, "an app with a UI and no privacy route or file"))
        for n in sorted(self.pk.get("senders", set()) & deps):
            self.questions.append(("A4 sends SMS/email", label, "%s: is every sending endpoint rate limited, and is opt-in recorded before sending?" % n))
        billed = sorted(self.pk.get("billed", set()) & deps)
        hosts = sorted({v for f, v in self.pk["hosts"].items() if os.path.isfile(os.path.join(proj, f))})
        if billed or hosts:
            self.questions.append(("A5 usage-billed services", label, "%s: is there a spend cap or billing alert on each account?" % ", ".join(billed + hosts)))
        for n in sorted(self.pk.get("biometric", set()) & deps):
            self.questions.append(("A6 biometrics", label, "%s: is explicit consent collected before processing faces?" % n))
        if chat and billed:
            self.questions.append(("A7 chatbot", chat[0], "can the bot state policies (refunds, prices, terms) that are not in its sources?"))


def main():
    root = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
    if not os.path.isdir(root):
        print("x deps-scan: no such directory: %s" % root)
        return 2
    try:
        pk = packages(sys.argv[2])
    except (IndexError, OSError) as e:
        print("-- deps-scan: not run: cannot read the deps-review package lists (%s)" % e)
        return 2
    files = list(walk(root))
    by_name = {}
    for p in files:
        by_name.setdefault(os.path.basename(p), []).append(p)
    s = Scan(root, pk)

    s.lock_dirs = {os.path.dirname(p) for l in NPM_LOCKS_READ + (PNPM_LOCK,) + NPM_LOCKS_UNREAD for p in by_name.get(l, [])}
    for p in files:
        if not BUILD_FILE.search(s.rel(p)):
            continue
        text = re.sub(r"(?m)(^|\s)#.*$", "", read(p))
        s.build_file(p, text)
        use = LOCK_USE.search(text)
        if use:
            s.lock_uses.append((s.rel(p), use.group(1)))
    for pj in by_name.get("package.json", []):
        s.npm(pj)
    for name in by_name:
        is_req = bool(re.match(r"requirements.*\.txt$", name))
        if is_req or name == "pyproject.toml":
            for p in by_name[name]:
                s.python(p, is_req)
    crates = {p: locks.toml(read(p)) for p in by_name.get("Cargo.toml", [])}
    roots = {locks.cargo_root(p, crates) for p in crates}
    for d in sorted(d for d in roots if not os.path.isfile(os.path.join(d, "Cargo.lock"))):
        s.findings.append(("D1 no lockfile", s.rel(os.path.join(d, "Cargo.toml")), "no Cargo.lock next to it"))
    for p in by_name.get("go.mod", []):
        # a module with nothing to require has no go.sum
        if re.search(r"^\s*require\b", read(p), re.M) and not os.path.isfile(os.path.join(os.path.dirname(p), "go.sum")):
            s.findings.append(("D1 no lockfile", s.rel(p), "no go.sum next to it"))
    others = by_name.get("go.mod", []) + list(crates)
    s.gaps.append("D5 known advisories: needs an advisory scanner and the network (the skill runs it)")
    s.gaps.append("D6 known compromised versions: needs canary (the skill runs it when installed)")

    # each source file belongs to its nearest project; a workspace member's app checks stay its own
    projects = sorted(s.apps, key=len, reverse=True) or [root]
    owned = {p: [] for p in projects}
    for f in files:
        home = next((p for p in projects if f.startswith(p + os.sep) or os.path.dirname(f) == p), None)
        if home:
            owned[home].append(f)
    for p in sorted(projects):
        s.app(p, owned[p])
    if s.apps and not s.ui:
        s.oks.append("A3 privacy page: n/a, no project here depends on a UI framework")

    if not s.apps and not others and not any(f.endswith(SOURCE_EXT) for f in files):
        print("-- deps-scan (%s): no manifests and no source files; nothing to scan" % root)
        return 2
    print("-- deps-scan (%s, %d project(s))" % (root, len(s.apps) + len(others)))
    for kind, w, txt in s.findings:
        print("  x %-38s %s: %s" % (kind, w, txt))
    for kind, w, txt in s.questions:
        print("  ? %-38s %s: %s" % (kind, w, txt))
    for g in dict.fromkeys(s.gaps):
        print("   -- not assessed: %s" % g)
    for o in s.oks:
        print("   ok %s" % o)
    if s.findings:
        print("x deps-scan: %d finding(s), %d question(s) for the owner" % (len(s.findings), len(s.questions)))
        return 1
    if s.unread:
        print("-- deps-scan: incomplete: %d lockfile(s) not read (%s); no findings in the rest (%d question(s), %d not assessed)"
              % (len(s.unread), ", ".join(s.unread[:4]), len(s.questions), len(dict.fromkeys(s.gaps))))
        return 0
    print("ok deps-scan: no findings among what was assessed (%d question(s), %d not assessed)" % (len(s.questions), len(dict.fromkeys(s.gaps))))
    return 0


if __name__ == "__main__":
    sys.exit(main())
