# Advisories by ecosystem: what ships, what only builds, and what to do without a scanner

An advisory list mixes what reaches users with what only runs on a build machine. Classify every
flagged package before rating it, and report both numbers.

| Scope | Means | Evidence |
|---|---|---|
| runtime | in the code that is deployed or published | the chain from a `dependencies` entry |
| dev/build | only tests, linters, bundlers, packagers | every chain starts at a dev dependency |
| unclassified | no chain could be read | say so; it is never counted as dev |

A bundler, a packager (`electron-builder`) or a base image tool listed under `dependencies` is
build-only in practice: say it, with the chain. A dev dependency that writes what is
shipped (a code generator, a minifier) still deserves a row when it is the thing compromised.

## Node

One command per lockfile present, all read-only:

| Lockfile | All advisories | Runtime only | Why a package is there |
|---|---|---|---|
| `package-lock.json` | `npm audit --json` | `npm audit --omit=dev --json` | `npm explain <package>` |
| `pnpm-lock.yaml` | `pnpm audit --json` | `pnpm audit --prod --json` | `pnpm why <package>` |
| `bun.lock` | `bun audit --json` | `bun audit --production --json` (older bun: no such flag) | `bun pm why <package>` |
| `yarn.lock` | `yarn npm audit --all --recursive` (v1: `yarn audit`) | `yarn npm audit --environment production` | `yarn why <package>` |

After `bun audit`, run `bun pm why <package>` for each flagged package and follow the chain to
the direct dependency. A command that exits non-zero because it found advisories did run.

**When `osv-scanner`, `canary` and `gitleaks` are missing**, the package manager's audit is
partial coverage of D5. Write it as that, not as "advisories: clean":

| Check | Tool | Read | Result |
|---|---|---|---|
| D5 advisories | `npm audit --omit=dev` | package-lock.json, runtime | 0 flagged; partial: dev dependencies not read |
| D6 compromised versions | none | nothing | not assessed: canary not installed |
| Secrets in history | none | nothing | not assessed: gitleaks not installed |

## Advisories of the package's own repository

For the direct runtime dependencies, and for every package pinned by `overrides`, `resolutions` or
`pnpm.overrides`: Dependabot does not raise those, so nobody hears of a security release.

```bash
npm view <package> repository.url        # which repository it is; for a crate, `cargo info <crate>`
gh api "repos/<owner>/<repo>/security-advisories?state=published&per_page=30" \
  --jq '.[] | .ghsa_id as $id | .severity as $s | .vulnerabilities[] | [$id, $s, .package.name, .vulnerable_version_range, .patched_versions] | @tsv'
npm view <package> time --json           # versions published after the installed one: read their release notes
```

- Look at `package.name`: a monorepo publishes the advisories of all its packages in one list.
- Compare with the version in the lockfile, not with the range of `package.json`.
- Each row that applies says **"only in the package's repository"** when the audit did not give it.
- An empty list means that this repository published none. A 404, no token or a host that is not GitHub is
  "not assessed". Write how many packages were read out of how many.

## Go

`govulncheck ./...` is the measurement: it also says whether the vulnerable function is called.
Use the one that is installed. Never add it with `go get`, nor set `GOFLAGS=-mod=mod`: both can write `go.mod` and `go.sum`.
If `git status` is different after the run, undo nothing and say it.
Without it, or without a network, these say how the modules look and nothing about advisories:

```bash
go mod verify                 # the module cache matches go.sum
go list -m -json all          # Replace (a fork or a local path), pseudo-versions, Indirect
go list -m -u all             # needs the network: [v1.9.0] after a version is the newest one
awk '{print $1}' go.sum | sort | uniq -c | sort -rn | head   # modules resolved at many versions
```

| Module | Used | Newest | Behind | Direct | Note |
|---|---|---|---|---|---|
| `<module>` | `<version>` | `<version>` or "not read: no network" | major / minor / patch | yes / no | replace, pseudo-version, archived |

Being behind is not a finding on its own. D5 stays **not assessed (govulncheck not installed)**,
however fresh the versions look.

## Images and workflows (D7)

A Dockerfile, a workflow or a setup script can bring in a tool no lockfile names. Read them for
`curl | sh`, `wget`, `git clone`, `ADD https://`, `go install x@latest`, `npx <tool>` and actions
pinned to a tag. Each one needs a version or commit and a checksum; a base image needs a digest.

The commands that the product itself gives to its users are one more place: a setup screen, a README or a generated
config with `npx -y <package>` and no version runs whatever is published that day, often with the
user's token in its `env`. Search the source for `npx`, `uvx` and `bunx`, not only the scripts.

`flowkit deps-scan` marks three of them in a Dockerfile or a workflow: a download piped to a shell, a
download with no checksum, and an install that falls back to a loose one (`npm ci || npm install`),
which makes the lockfile optional exactly when it does not match. The rest is by hand.
