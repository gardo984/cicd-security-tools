#!/bin/sh
# zaproxy entrypoint. Command "start" (default): run zap-api-scan.py against
# the API described by the ZAP_* environment and write the report to /zap/wrk
# (mounted from ./config). Any other command is run as-is, e.g.
# `docker compose run --rm zap-api sh`.
set -eu

SCAN_BIN="zap-api-scan.py"

CMD="${1:-start}"
if [ "$#" -gt 0 ]; then
  shift
fi

# Echo the exact invocation so it can be reproduced by hand; arguments that
# carry spaces, globs or quotes are printed single-quoted.
print_command() {
  printf 'zap-api:'
  for arg in "$@"; do
    case "$arg" in
      '' | *[!A-Za-z0-9_./:=@%+,-]*)
        printf " '%s'" "$arg"
        ;;
      *)
        printf ' %s' "$arg"
        ;;
    esac
  done
  printf '\n'
}

case "$CMD" in
  start)
    # -t target API definition, -f its format
    # -n context file, -r report file (both resolved inside /zap/wrk)
    # anything passed after "start" is appended, so it can override the above
    set -- -t "${ZAP_TARGET:-http://localhost:8030/openapi.json}" \
           -f "${ZAP_FORMAT:-openapi}" \
           -n "${ZAP_CONTEXT:-/zap/context.context}" \
           -r "${ZAP_REPORT_NAME:-report.html}" \
           "$@"

    # -I: warnings do not fail the run (ZAP_STRICT=1 drops it)
    if [ "${ZAP_STRICT:-0}" != "1" ]; then
      set -- "$@" -I
    fi

    if [ -n "${ZAP_EXTRA_ARGS:-}" ]; then
      # Word-split on purpose: ZAP_EXTRA_ARGS holds several CLI flags.
      # shellcheck disable=SC2086
      set -- "$@" $ZAP_EXTRA_ARGS
    fi

    print_command "$SCAN_BIN" "$@"
    exec "$SCAN_BIN" "$@"
    ;;
  *)
    # Anything else: run it as-is (shell, zap.sh, curl, …).
    exec "$CMD" "$@"
    ;;
esac
