# shellcheck shell=bash
# shellcheck disable=SC2154  # REPO_DIR, TMP come from the runner
# ── eval ledger: one row per case and arm, tokens from the trace, no paths, idempotent ──
if ! command -v python3 >/dev/null 2>&1; then
  echo "· python3 not found -- eval ledger checks skipped (non-fatal)"
else
  EL="$TMP/eval-ledger"
  mkdir -p "$EL/run"
  printf '%s\n' '{"type":"system","subtype":"init","model":"claude-test-1"}' \
    '{"type":"result","usage":{"input_tokens":10,"output_tokens":300,"cache_read_input_tokens":2000,"cache_creation_input_tokens":500,"output_tokens_details":{"thinking_tokens":40}}}' \
    > "$EL/trace.jsonl"
  # a run cut at the turn cap: no result line, one message streamed over two lines
  printf '%s\n' '{"type":"assistant","message":{"id":"m1","usage":{"input_tokens":2,"output_tokens":1,"cache_read_input_tokens":100,"cache_creation_input_tokens":50}}}' \
    '{"type":"assistant","message":{"id":"m1","usage":{"input_tokens":2,"output_tokens":1,"cache_read_input_tokens":100,"cache_creation_input_tokens":50}}}' \
    '{"type":"assistant","message":{"id":"m2","usage":{"input_tokens":1,"output_tokens":1,"cache_read_input_tokens":300,"cache_creation_input_tokens":0}}}' \
    > "$EL/capped.jsonl"
  cat > "$EL/run/aggregate-result.json" <<JSON
{"claudeVersion":"9.9.9","startedAt":"2026-12-13T00:00:00.000Z","suite":{"modelOverride":"sonnet"},
 "cases":[{"name":"demo-case","aggregates":{"delta":0.5},"arms":{
  "with":[{"score":1,"passed":true,"turns":4,"durationSeconds":20,"costUsd":0.1,"judgeCostUsd":0.01,"error":null,"tracePath":"$EL/trace.jsonl"},
          {"score":0.5,"passed":false,"turns":6,"durationSeconds":30,"costUsd":0.3,"judgeCostUsd":0.01,"error":"exit 1","tracePath":"$EL/gone.jsonl"}],
  "without":[{"score":0.25,"passed":false,"turns":5,"durationSeconds":25,"costUsd":0.2,"judgeCostUsd":0.01,"error":null,"tracePath":"$EL/capped.jsonl"}]}}]}
JSON
  LEDGER_PY="$REPO_DIR/scripts/lib/eval_ledger.py"
  out="$(EVAL_LEDGER="$EL/ledger.tsv" python3 -I "$LEDGER_PY" add --judge haiku "$EL/run" 2>&1)"
  again="$(EVAL_LEDGER="$EL/ledger.tsv" python3 -I "$LEDGER_PY" add --clean "$EL/run" 2>&1)"
  row="$(awk -F'\t' '$7=="demo-case" && $8=="with"' "$EL/ledger.tsv")"
  case "$out|$again" in
    *"2 row(s) added"*"0 row(s) added"*) ok "eval ledger: one row per arm, a second add of the same run adds none" ;;
    *) nope "eval ledger: add/re-add printed: $out | $again" ;;
  esac
  # with arm: score mean 0.75, 1 error, turns 5/6, out tokens from the one trace that survived
  expect="$(printf 'claude-test-1\thaiku\tdemo-case\twith\t2\t0.75\t0.5\t0.5\t1\t5\t6\t25\t30\t0.2\t0.3\t0.01\t10\t300\t2000\t500\t40')"
  case "$row" in
    *"$expect") ok "eval ledger: means, maxes, errors and trace tokens land in their columns" ;;
    *) nope "eval ledger: row was: $row" ;;
  esac
  capped="$(awk -F'\t' '$7=="demo-case" && $8=="without"' "$EL/ledger.tsv")"
  case "$capped" in
    *"$(printf '\t3\t-\t400\t50\t-')") ok "eval ledger: a capped run counts each message once, output tokens unknown" ;;
    *) nope "eval ledger: capped row was: $capped" ;;
  esac
  if [ -f "$EL/trace.jsonl" ]; then ok "eval ledger: --clean leaves folders that are not the eval's /tmp/e-XXXXXX"
  else nope "eval ledger: --clean removed a trace outside the eval's run folders"; fi
  if grep -q "$EL" "$EL/ledger.tsv"; then nope "eval ledger: a trace path leaked into the ledger"
  else ok "eval ledger: no paths written"; fi
  cmp="$(EVAL_LEDGER="$EL/ledger.tsv" python3 -I "$LEDGER_PY" compare 'demo-*' 2>&1)"
  case "$cmp" in
    "case	arm"*) ok "eval ledger: compare runs on a single-run ledger" ;;
    *) nope "eval ledger: compare printed: $cmp" ;;
  esac
  hdr="$(head -1 "$REPO_DIR/evals/ledger.tsv" 2>/dev/null)"
  case "$hdr" in
    "run_id	source	sha	"*) ok "eval ledger: evals/ledger.tsv carries the current header" ;;
    *) nope "eval ledger: evals/ledger.tsv missing or with another header" ;;
  esac
fi
