"""deps-scan: what a repo's dependencies and app surface can cost, measured offline.

Run by scripts/lib/deps-scan.sh as `python3 -I deps_scan.py <dir>`. Never installs, builds or
calls the network. Each check prints x (finding), ? (question the owner answers) or
-- (not assessable here, with the reason). An absent measurement is never a clean verdict.
Exit 0 no findings, 1 findings, 2 nothing to scan.
"""
import json
import os
import re
import shutil
import sys

SKIP_DIRS = {".git", "node_modules", "vendor", "dist", "build", ".next", ".nuxt", ".svelte-kit",
             ".astro", "target", ".venv", "venv", "__pycache__", ".turbo", ".vercel", "coverage", "out"}
SOURCE_EXT = (".js", ".jsx", ".ts", ".tsx", ".mjs", ".cjs", ".vue", ".svelte", ".astro", ".html", ".css", ".py")
NPM_LOCKS_READ = ("package-lock.json", "npm-shrinkwrap.json")
NPM_LOCKS_UNREAD = ("yarn.lock", "pnpm-lock.yaml", "bun.lockb", "bun.lock")
PY_LOCKS = ("uv.lock", "poetry.lock", "Pipfile.lock", "pdm.lock")
UI_DEPS = {"react", "next", "vue", "nuxt", "svelte", "@sveltejs/kit", "astro", "solid-js", "@angular/core", "expo", "react-native"}

CLIENT_PREFIX = r"(?:NEXT_PUBLIC_|VITE_|EXPO_PUBLIC_|REACT_APP_|PUBLIC_|NUXT_PUBLIC_|GATSBY_)"
SECRET_WORD = r"(?:SECRET|PRIVATE|API_?KEY|TOKEN|PASSWORD|PASSWD|SERVICE_ROLE|ACCESS_KEY)"
PUBLIC_BY_DESIGN = re.compile(r"(ANON_?KEY|PUBLISHABLE|PUBLIC_?KEY|SITE_?KEY|_URL$|_ID$|MEASUREMENT|DSN$)", re.I)
CLIENT_SECRET_RX = re.compile(r"\b(" + CLIENT_PREFIX + r"[A-Z0-9_]*" + SECRET_WORD + r"[A-Z0-9_]*)\b")

SENDERS = {"twilio", "@vonage/server-sdk", "vonage", "messagebird", "plivo", "@aws-sdk/client-sns",
           "resend", "@sendgrid/mail", "nodemailer", "postmark", "mailgun.js", "@mailchimp/mailchimp_transactional",
           "sendgrid", "boto3"}
METERED = {"openai", "@anthropic-ai/sdk", "anthropic", "@google/generative-ai", "@google/genai", "google-generativeai",
           "replicate", "ai", "@ai-sdk/openai", "@ai-sdk/anthropic", "@ai-sdk/google", "cohere-ai", "cohere",
           "groq-sdk", "groq", "@mistralai/mistralai", "mistralai", "elevenlabs", "@elevenlabs/elevenlabs-js",
           "@google-cloud/vision", "@google-cloud/translate", "@googlemaps/google-maps-services-js", "mapbox-gl",
           "algoliasearch", "@pinecone-database/pinecone"}
HOSTING_FILES = {"vercel.json": "Vercel", "netlify.toml": "Netlify", "wrangler.toml": "Cloudflare",
                 "wrangler.jsonc": "Cloudflare", "firebase.json": "Firebase", "fly.toml": "Fly.io", "render.yaml": "Render"}
BIOMETRIC = {"face-api.js", "@vladmandic/face-api", "@mediapipe/tasks-vision", "@mediapipe/face_detection",
             "@aws-sdk/client-rekognition", "face_recognition", "deepface", "@tensorflow-models/face-landmarks-detection"}
SERVER_FILE = re.compile(r"(^|/)(api|server|convex|functions|supabase/functions)/|\.server\.|server\.(ts|js)$|\.py$")
CHAT_HINT = re.compile(r"\b(useChat|chatbot|ChatWidget|assistant\s+message|role:\s*[\"']assistant[\"'])", re.I)


def walk(root):
    for d, dirs, files in os.walk(root):
        dirs[:] = [x for x in dirs if x not in SKIP_DIRS and not x.startswith(".") or x in (".github",)]
        for f in files:
            yield os.path.join(d, f)


def rel(root, p):
    return os.path.relpath(p, root)


def read(p, limit=2_000_000):
    try:
        if os.path.getsize(p) > limit:
            return ""
        with open(p, encoding="utf-8", errors="replace") as fh:
            return fh.read()
    except OSError:
        return ""


def npm_deps(pkg):
    out = {}
    for k in ("dependencies", "devDependencies", "optionalDependencies", "peerDependencies"):
        v = pkg.get(k) or {}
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


def main():
    root = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
    if not os.path.isdir(root):
        print("x deps-scan: no such directory: %s" % root)
        return 2
    files = list(walk(root))
    by_name = {}
    for p in files:
        by_name.setdefault(os.path.basename(p), []).append(p)

    findings, questions, gaps, oks = [], [], [], []
    manifests = 0
    all_deps = {}          # name -> set of manifest paths
    ui = False

    # npm
    for pj in by_name.get("package.json", []):
        pkg_dir = os.path.dirname(pj)
        try:
            pkg = json.loads(read(pj) or "{}")
        except ValueError:
            gaps.append("%s does not parse as JSON" % rel(root, pj))
            continue
        deps = npm_deps(pkg)
        if not deps:
            continue
        manifests += 1
        for n in deps:
            all_deps.setdefault(n, set()).add(rel(root, pj))
        ui = ui or bool(UI_DEPS & set(deps))
        pj_foreign = []
        for n, spec in sorted(deps.items()):
            s = spec.strip()
            if re.match(r"(git\+|git:|github:|gitlab:|bitbucket:|https?:)", s):
                pj_foreign.append(("D3 non-registry source", rel(root, pj), "%s -> %s" % (n, s[:70])))
            elif s in ("*", "latest", "x", ""):
                findings.append(("D4 floating version", rel(root, pj), "%s: \"%s\" resolves to whatever is newest" % (n, s)))
        lock = next((os.path.join(pkg_dir, l) for l in NPM_LOCKS_READ if os.path.isfile(os.path.join(pkg_dir, l))), None)
        unread = [l for l in NPM_LOCKS_UNREAD if os.path.isfile(os.path.join(pkg_dir, l))]
        ws_lock = None
        if not lock and not unread:
            d = pkg_dir
            while d != root and d.startswith(root):
                d = os.path.dirname(d)
                hit = [l for l in NPM_LOCKS_READ + NPM_LOCKS_UNREAD if os.path.isfile(os.path.join(d, l))]
                if hit:
                    ws_lock = os.path.join(d, hit[0]); break
        if ws_lock:
            findings.extend(pj_foreign)
            continue
        if not lock:
            findings.extend(pj_foreign)
        if not lock and not unread:
            findings.append(("D1 no lockfile", rel(root, pj), "installs resolve fresh versions on every machine and CI run"))
            continue
        if unread and not lock:
            gaps.append("D2 install scripts, D3 resolved sources: %s is not read (only package-lock.json)" % rel(root, os.path.join(pkg_dir, unread[0])))
            continue
        try:
            lk = json.loads(read(lock, 50_000_000) or "{}")
        except ValueError:
            gaps.append("%s does not parse" % rel(root, lock)); continue
        pkgs = lk.get("packages")
        if not isinstance(pkgs, dict):
            gaps.append("D2/D3: %s is lockfileVersion 1 (no per-package install-script flag)" % rel(root, lock)); continue
        scripts, foreign = [], []
        for path, meta in pkgs.items():
            if not path or not isinstance(meta, dict) or meta.get("link"):
                continue
            name = meta.get("name") or path.split("node_modules/")[-1]
            ver = meta.get("version", "?")
            if meta.get("hasInstallScript"):
                scripts.append("%s@%s" % (name, ver))
            res = meta.get("resolved", "")
            if res and not res.startswith("https://registry.npmjs.org/") and not res.startswith("file:"):
                foreign.append("%s@%s <- %s" % (name, ver, res[:70]))
        if scripts:
            questions.append(("D2 install scripts", rel(root, lock), "%d package(s) run code at install (%s): does the build need them, or does `npm ci --ignore-scripts` work?" % (len(scripts), ", ".join(sorted(set(scripts))[:12]))))
        else:
            oks.append("D2 install scripts: none in %s" % rel(root, lock))
        for f in foreign[:10]:
            findings.append(("D3 resolved outside the npm registry", rel(root, lock), f + " (integrity pinned by the lockfile; who controls that URL?)"))

    # python
    for name in ("pyproject.toml",) + tuple(n for n in by_name if re.match(r"requirements.*\.txt$", n)):
        for p in by_name.get(name, []):
            text = read(p)
            names = py_deps(text) if name != "pyproject.toml" else py_deps("\n".join(re.findall(r"dependencies\s*=\s*\[(.*?)\]", text, re.S)))
            if not names:
                continue
            manifests += 1
            for n in names:
                all_deps.setdefault(n, set()).add(rel(root, p))
            d = os.path.dirname(p)
            if not any(os.path.isfile(os.path.join(d, l)) for l in PY_LOCKS) and name != "pyproject.toml":
                loose = [ln.strip() for ln in text.splitlines() if ln.strip() and not ln.strip().startswith(("#", "-")) and "==" not in ln]
                if loose:
                    findings.append(("D4 unpinned requirement", rel(root, p), "%d line(s) without ==, e.g. %s" % (len(loose), loose[0][:40])))
            for ln in text.splitlines():
                if re.search(r"(git\+|https?://)", ln) and not ln.strip().startswith("#") and "index-url" not in ln:
                    findings.append(("D3 non-registry source", rel(root, p), ln.strip()[:70]))
    for p in by_name.get("go.mod", []) + by_name.get("Cargo.toml", []):
        manifests += 1
        lock = "go.sum" if p.endswith("go.mod") else "Cargo.lock"
        if not os.path.isfile(os.path.join(os.path.dirname(p), lock)) and "[workspace]" not in read(p):
            findings.append(("D1 no lockfile", rel(root, p), "no %s next to it" % lock))

    # measurers present on this machine
    tools = [t for t in ("osv-scanner", "npm", "pip-audit", "govulncheck", "cargo-audit") if shutil.which(t)]
    gaps.append("D5 known advisories: not measured offline; run %s (each with its own coverage)" %
                (", ".join(tools) if tools else "an advisory scanner (osv-scanner, npm audit, pip-audit, govulncheck): none installed"))
    if shutil.which("canary"):
        questions.append(("D6 known compromised versions", ".", "run `canary scan %s` to match lockfiles against recorded attacks" % root))
    else:
        gaps.append("D6 known compromised versions: canary not installed")

    # app surface: what a mistake costs in money or fines
    src = [p for p in files if p.endswith(SOURCE_EXT) or re.search(r"(^|/)\.env[^/]*$", p)]
    defined, read_client, read_server, fonts, chat = {}, {}, {}, [], []
    for p in src:
        text = read(p)
        if not text:
            continue
        is_env = bool(re.search(r"(^|/)\.env[^/]*$", p))
        server = bool(SERVER_FILE.search(rel(root, p))) or re.search(r"""^\s*import\s+['"]server-only['"]""", text, re.M)
        for m in CLIENT_SECRET_RX.finditer(text):
            v = m.group(1)
            if PUBLIC_BY_DESIGN.search(v):
                continue
            bucket = defined if is_env else (read_server if server else read_client)
            bucket.setdefault(v, rel(root, p))
        if "fonts.googleapis.com" in text or "fonts.gstatic.com" in text:
            fonts.append(rel(root, p))
        if CHAT_HINT.search(text):
            chat.append(rel(root, p))
    for v, w in sorted(read_client.items()):
        findings.append(("A1 secret in the client bundle", w, "%s: read by code outside a server-only file; the prefix inlines it into the browser bundle" % v))
    for v, w in sorted(read_server.items()):
        if v not in read_client:
            questions.append(("A1 public prefix on a secret", w, "%s is read server-side only today; drop the prefix so a future client import cannot ship it" % v))
    for v, w in sorted(defined.items()):
        if v not in read_client and v not in read_server:
            questions.append(("A1 public prefix on a secret", w, "%s is defined but no code reads it; remove it or drop the prefix" % v))
    if fonts:
        findings.append(("A2 remote Google Fonts", fonts[0], "%d file(s) load fonts from Google at runtime (each visit sends the IP); self-host them" % len(fonts)))
    if ui:
        if any(re.search(r"(privac|aviso-de-privacidad|aviso_privacidad)", p, re.I) for p in files):
            oks.append("A3 privacy page: a privacy route or file exists")
        else:
            findings.append(("A3 no privacy page", ".", "an app with a UI and no privacy route or file"))

    names = set(all_deps)
    def where(n):
        return sorted(all_deps[n])[0]
    for n in sorted(SENDERS & names):
        questions.append(("A4 sends SMS/email", where(n), "%s: is every sending endpoint rate limited, and is opt-in recorded before sending?" % n))
    hosts = sorted({v for k, v in HOSTING_FILES.items() if k in by_name})
    billed = sorted(METERED & names)
    if billed or hosts:
        questions.append(("A5 usage-billed services", where(billed[0]) if billed else ".",
                          "%s: is there a spend cap or billing alert on each account?" % ", ".join(billed + hosts)))
    for n in sorted(BIOMETRIC & names):
        questions.append(("A6 biometrics", where(n), "%s: is explicit consent collected before processing faces?" % n))
    if chat and billed:
        questions.append(("A7 chatbot", chat[0], "can the bot state policies (refunds, prices, terms) that are not in its sources?"))

    if manifests == 0 and not src:
        print("-- deps-scan (%s): no manifests and no source files; nothing to scan" % root)
        return 2
    print("-- deps-scan (%s, %d manifest(s))" % (root, manifests))
    for kind, w, txt in findings:
        print("  x %-38s %s: %s" % (kind, w, txt))
    for kind, w, txt in questions:
        print("  ? %-38s %s: %s" % (kind, w, txt))
    for g in gaps:
        print("   -- not assessed: %s" % g)
    for o in oks:
        print("   ok %s" % o)
    if findings:
        print("x deps-scan: %d finding(s), %d question(s) for the owner" % (len(findings), len(questions)))
        return 1
    print("ok deps-scan: no findings among what was assessed (%d question(s), %d not assessed)" % (len(questions), len(gaps)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
