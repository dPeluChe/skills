# shellcheck shell=bash
# shellcheck disable=SC2154  # SCRIPT_DIR comes from install.sh
# screen-map: routes and edges for the screen-map skill; logic in screen_map.py,
# run with python3 -I so the scanned repo's own .py files are never imported.

run_screen_map() { # $@ = flags and optional repo path (screen_map.py --help is the flags)
  command -v python3 >/dev/null 2>&1 || { echo "-- screen-map: not run: needs python3"; return 2; }
  python3 -I "$SCRIPT_DIR/lib/screen_map.py" "$@"
}
