# shellcheck shell=bash
# shellcheck disable=SC2154  # globals come from install.sh
# text-scan: tells of generated prose for the humanize skill; the logic lives in text_scan.py,
# run with python3 -I so a stray re.py or statistics.py in the user's repo is never imported.
# Exit 0/1/2; 1 follows humanize's precision rule (skills/humanize/SKILL.md).

_need_val() { [[ $# -ge 2 && "$2" != -?* ]] || { echo "x text-scan: $1 needs a value" >&2; return 2; }; }

run_text_scan() { # $1 = file or "-", optional --lang en|es
  local file="" lang="auto" vis=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --lang) _need_val "$@" || return 2; lang="$2"; shift 2 ;;
      --visibility) _need_val "$@" || return 2; vis="$2"; shift 2 ;;
      -?*) echo "x text-scan: unknown flag: $1" >&2; return 2 ;;
      *) file="$1"; shift ;;
    esac
  done
  [[ -z "$file" ]] && { echo "x text-scan: usage: flowkit text-scan <file|-> [--lang en|es] [--visibility high|medium|low]" >&2; return 2; }
  [[ "$lang" =~ ^(en|es|auto)$ ]] || { echo "x text-scan: --lang takes en, es or auto, not '$lang'" >&2; return 2; }
  [[ -z "$vis" || "$vis" =~ ^(high|medium|low)$ ]] || { echo "x text-scan: --visibility takes high, medium or low, not '$vis'" >&2; return 2; }
  [[ "$file" == "-" || -f "$file" ]] || { echo "x text-scan: no such file: $file" >&2; return 2; }
  command -v python3 >/dev/null 2>&1 || { echo "-- text-scan: not run: needs python3"; return 2; }
  local refs="$REPO_DIR/skills/humanize/references"
  python3 -I "$SCRIPT_DIR/lib/text_scan.py" "$file" "$refs/vocabulary.md" "$refs/spanish.md" "$lang" "$vis"
}
