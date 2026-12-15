# shellcheck shell=bash
# shellcheck disable=SC2154  # globals come from install.sh
# seo-scan: search and AI-search hygiene of a built site for the seo-review skill; logic in
# seo_scan.py, run with python3 -I so the scanned repo's own .py files are never imported.

run_seo_scan() { # $@ = [--json] [repo or build dir]
  command -v python3 >/dev/null 2>&1 || { echo "-- seo-scan: not run: needs python3"; return 2; }
  python3 -I "$SCRIPT_DIR/lib/seo_scan.py" "$@"
}

run_seo_live() { # $@ = url and options (seo_live.py --help)
  command -v python3 >/dev/null 2>&1 || { echo "-- seo-live: not run: needs python3"; return 2; }
  python3 -I "$SCRIPT_DIR/lib/seo_live.py" "$@"
}
