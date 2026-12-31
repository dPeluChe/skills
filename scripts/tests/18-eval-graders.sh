# shellcheck shell=bash
# shellcheck disable=SC2154  # REPO_DIR comes from the runner
# ── eval guards: violations fail them, harmless calls pass, read-only cases carry all three ──
if ! command -v python3 >/dev/null 2>&1; then
  echo "· python3 not found -- eval guard checks skipped (non-fatal)"
else
  while IFS= read -r line; do
    case "$line" in
      ok\ *) ok "eval guards: ${line#ok }" ;;
      nope\ *) nope "eval guards: ${line#nope }" ;;
    esac
  done < <(python3 -I "$REPO_DIR/scripts/tests/eval_graders.py" "$REPO_DIR" || echo "nope eval_graders.py failed"
           python3 -I "$REPO_DIR/scripts/tests/eval_publish.py" "$REPO_DIR" || echo "nope eval_publish.py failed"
           python3 -I "$REPO_DIR/scripts/tests/eval_grader_parity.py" "$REPO_DIR" || echo "nope eval_grader_parity.py failed")
fi
