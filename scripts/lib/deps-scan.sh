# shellcheck shell=bash
# shellcheck disable=SC2154  # globals come from install.sh
# deps-scan: offline measure of dependency and app-cost risk for the deps-review skill; logic in
# deps_scan.py, run with python3 -I so the scanned repo's own .py files are never imported.

run_deps_scan() { # $1 = repo dir
  command -v python3 >/dev/null 2>&1 || { echo "-- deps-scan: not run: needs python3"; return 2; }
  python3 -I "$SCRIPT_DIR/lib/deps_scan.py" "${1:-.}" "$REPO_DIR/skills/deps-review/references/costs.md"
}
