# shellcheck shell=bash
# shellcheck disable=SC2154  # REPO_DIR, TMP come from the runner
# ── eval ledger: one row per case and arm, tokens from the trace, no paths, idempotent ──
if ! command -v python3 >/dev/null 2>&1; then
  echo "· python3 not found -- eval ledger checks skipped (non-fatal)"
else
  EL="$TMP/eval-ledger"
  mkdir -p "$EL/run"
  # the result line in the shape Claude Code 2.1.346 writes: "type" last, not first
  printf '%s\n' '{"type":"system","subtype":"init","session_id":"s1","model":"claude-test-1"}' \
    'not json' \
    '{"duration_api_ms":7815,"stop_reason":"end_turn","session_id":"s1","usage":{"input_tokens":10,"cache_creation_input_tokens":500,"cache_read_input_tokens":2000,"output_tokens":300,"output_tokens_details":{"thinking_tokens":40},"service_tier":"standard"},"is_error":false,"num_turns":3,"subtype":"success","type":"result"}' \
    > "$EL/trace.jsonl"
  # tool output with a byte that is not UTF-8 must not crash add
  printf '{"type":"user","content":"\377"}\n' >> "$EL/trace.jsonl"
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
  # tidy: a sealed folder goes, a link inside is removed without touching (or chmod-ing) its target
  mkdir -p "$EL/kept/sealed/x" "$EL/outside"
  chmod 500 "$EL/outside"
  ln -s "$EL/outside" "$EL/kept/link"
  chmod 000 "$EL/kept/sealed"
  tidy_out="$(python3 -I -c 'import sys; sys.path.insert(0, sys.argv[1]); import eval_ledger as e
e.tidy(sys.argv[2]); print(e.kept_run_dirs({"cases": [{"arms": {"with": [{"tracePath": sys.argv[3]}]}}]}))' \
    "$REPO_DIR/scripts/lib" "$EL/kept" "$EL/linked/out/trace.jsonl" 2>&1)"
  mode="$(python3 -I -c 'import os, sys; print(oct(os.stat(sys.argv[1]).st_mode & 0o777)[2:])' "$EL/outside")"
  if [ ! -e "$EL/kept" ] && [ -d "$EL/outside" ] && [ "$mode" = 500 ] && [ "$tidy_out" = "[]" ]; then
    ok "eval ledger: tidy removes a sealed run folder and leaves a linked target as it was"
  else nope "eval ledger: tidy left kept=$([ -e "$EL/kept" ] && echo yes) outside mode=$mode, printed $tidy_out"; fi
  chmod 700 "$EL/outside"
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
