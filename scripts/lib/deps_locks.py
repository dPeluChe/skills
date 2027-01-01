"""Lockfile readers for deps_scan: pnpm-lock.yaml, and which lockfile covers a package or a crate."""
import fnmatch
import json
import os
import re

from fsutil import read

PNPM_KEY = re.compile(r"^  (\S.*?):\s*(?:\{\})?$")
SECTION = re.compile(r"^(\w+):")
REGISTRY = "https://registry.npmjs.org/"


def pnpm_lock(text):
    """(version, [(package key, resolved url or repo)] outside the npm registry, {packages that build}, {optional ones that may})

    pnpm marks an optional package it never opened as building, so the last set is a maybe."""
    m = re.search(r"^lockfileVersion:\s*['\"]?([\d.]+)", text, re.M)
    version = m.group(1) if m else ""
    section, key, foreign, builds, optional = "", "", [], set(), set()
    for line in text.splitlines():
        top = SECTION.match(line)
        if top:
            section, key = top.group(1), ""
            continue
        if section != "packages":
            continue
        k = PNPM_KEY.match(line)
        if k:
            key = k.group(1).strip("'\"").lstrip("/")
            continue
        if not key:
            continue
        if re.match(r"^    requiresBuild:\s*true", line):
            builds.add(pnpm_name(key))
        elif re.match(r"^    optional:\s*true", line):
            optional.add(pnpm_name(key))
        where = re.match(r"^    resolution:.*\b(?:tarball|repo):\s*['\"]?([^\s,'\"}]+)", line)
        if where and not where.group(1).startswith((REGISTRY, "file:")):
            foreign.append((key, where.group(1)))
    return version, foreign, builds - optional, builds & optional


def pnpm_name(key):
    """@scope/name from a lockfile key: `@a/b@1.0.0(peer@2)`, and `a/1.0.0` before lockfile 6."""
    key = re.sub(r"\(.*", "", key)
    at = key.find("@", 1)
    if at > 0:
        return key[:at]
    return key.rsplit("/", 1)[0] if re.search(r"/\d", key) else key


def pnpm_allowed(pkg, workspace):
    """Packages the repo lets run code at install, or None when it declares no list."""
    conf = pkg.get("pnpm") if isinstance(pkg.get("pnpm"), dict) else {}
    declared, names = False, set()
    if isinstance(conf.get("onlyBuiltDependencies"), list):
        declared = True
        names.update(str(n) for n in conf["onlyBuiltDependencies"])
    if isinstance(conf.get("allowBuilds"), dict):
        declared = True
        names.update(n for n, on in conf["allowBuilds"].items() if on is True)
    key = ""
    for line in workspace.splitlines():
        top = SECTION.match(line)
        if top:
            key = top.group(1)
            declared = declared or key in ("onlyBuiltDependencies", "allowBuilds")
            continue
        body = re.sub(r"\s+#.*", "", line).strip()
        if key == "onlyBuiltDependencies" and body.startswith("- "):
            names.add(body[2:].strip("'\" "))
        elif key == "allowBuilds" and re.search(r":\s*true$", body):
            names.add(body.rsplit(":", 1)[0].strip("'\" "))
    return names if declared else None


def npm_covers(lock, rel):
    """Whether the lockfile of a folder is also the one of the package at rel under it: a workspace member or a link.

    lock is the folder, rel the path with `/`. A lockfile that says who it covers decides; for the rest, `workspaces`."""
    def text(name):
        return read(os.path.join(lock, name), 50_000_000)

    def parsed(name):
        try:
            return json.loads(text(name) or "{}")
        except ValueError:
            return {}
    for name in ("package-lock.json", "npm-shrinkwrap.json"):
        packages = parsed(name).get("packages")
        if isinstance(packages, dict):
            return rel in packages
    pnpm = text("pnpm-lock.yaml")
    if pnpm:
        part = re.search(r"^importers:\s*$(.*?)(?=^\S|\Z)", pnpm, re.M | re.S)
        return bool(part and re.search(r"(?m)^  ['\"]?(?:\./)?%s['\"]?:" % re.escape(rel), part.group(1)))
    spaces = parsed("package.json").get("workspaces")
    spaces = spaces.get("packages") if isinstance(spaces, dict) else spaces
    spaces = [str(s) for s in spaces] if isinstance(spaces, list) else []
    return any(_matches(rel, s) for s in spaces if not s.startswith("!")) and \
        not any(_matches(rel, s[1:]) for s in spaces if s.startswith("!"))


def toml(text):
    """Text without comments: one that holds a bracket or a quote would end a list early."""
    return re.sub(r"(?m)^\s*#.*$|\s#[^\"'\n]*$", "", text)


def _table(text, name):
    m = re.search(r"^\[%s\][ \t]*(?:#.*)?$(.*?)(?=^\[|\Z)" % re.escape(name), text, re.M | re.S)
    return m.group(1) if m else None


def _strings(table, key):
    m = re.search(r"^\s*%s\s*=\s*\[(.*?)\]" % key, table or "", re.M | re.S)
    return [a or b for a, b in re.findall(r"\"([^\"]+)\"|'([^']+)'", m.group(1) if m else "")]


def _matches(rel, pattern):
    """One glob segment per folder, as Cargo reads it: crates/* does not reach crates/a/b."""
    want, have = os.path.normpath(pattern).split(os.sep), rel.split(os.sep)
    if "**" in want:
        return fnmatch.fnmatch(rel, pattern.replace("**/", "*"))
    return len(want) == len(have) and all(fnmatch.fnmatchcase(h, w) for h, w in zip(have, want))


def cargo_root(manifest, manifests):
    """Folder whose Cargo.lock covers this crate: a workspace root it belongs to, or its own folder."""
    d = os.path.dirname(manifest)
    text = manifests[manifest]
    if _table(text, "workspace") is not None:
        return d
    named = re.search(r"^\s*workspace\s*=\s*[\"']([^\"']+)", _table(text, "package") or "", re.M)
    if named:
        return os.path.normpath(os.path.join(d, named.group(1)))
    up = os.path.dirname(d)
    while up and up != os.path.dirname(up):
        conf = _table(manifests.get(os.path.join(up, "Cargo.toml"), ""), "workspace")
        if conf is not None:
            return up if _is_member(d, up, conf, manifests) else d
        up = os.path.dirname(up)
    return d


def _is_member(d, root, conf, manifests):
    rel = os.path.relpath(d, root)
    members = _strings(conf, "members")
    under = lambda p: (rel + os.sep).startswith(os.path.normpath(p) + os.sep)  # noqa: E731
    # Cargo: exclude wins over a glob, and a member named by its path wins over exclude
    if any(under(p) for p in _strings(conf, "exclude")) and not any(under(p) for p in members):
        return False
    if any(_matches(rel, p) for p in members):
        return True
    # a path dependency inside the root is a member without being listed
    for other, text in manifests.items():
        if other.startswith(root + os.sep):
            for p in re.findall(r"\bpath\s*=\s*[\"']([^\"']+)", text):
                if os.path.normpath(os.path.join(os.path.dirname(other), p)) == d:
                    return True
    return False

