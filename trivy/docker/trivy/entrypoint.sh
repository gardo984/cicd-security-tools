#!/bin/sh
# trivy entrypoint. Two commands:
#   image-scan (default) - scan TRIVY_IMAGE from the local docker daemon
#   config-scan          - `trivy config` over the directory mounted at /target
#                          (host ./target, TRIVY_SCAN_DIR to change it)
# Both write an HTML report to /out (mounted from ./report). Any other command
# is run as-is, e.g. `docker compose run --rm trivy sh`.
set -eu

TRIVY_BIN="trivy"
OUT_DIR="/out"
SCAN_DIR="/target"
REPORT_TEMPLATE_DEFAULT="@contrib/html.tpl"

CMD="${1:-image-scan}"
if [ "$#" -gt 0 ]; then
  shift
fi

# Echo the exact invocation so it can be reproduced by hand; arguments that
# carry spaces, globs or quotes are printed single-quoted.
print_command() {
  printf 'trivy:'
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
  image-scan)
    : "${TRIVY_IMAGE:?TRIVY_IMAGE is required (image to scan, e.g. alpine:3.20)}"

    # --format template + @contrib/html.tpl: the HTML template shipped inside
    # the image, resolved from /. TRIVY_EXTRA_ARGS is appended last, so a
    # --template there overrides the default.
    set -- image \
           --format template \
           --template "${TRIVY_REPORT_TEMPLATE:-$REPORT_TEMPLATE_DEFAULT}" \
           -o "$OUT_DIR/${TRIVY_REPORT_NAME:-trivy-report.html}" \
           "$TRIVY_IMAGE" \
           "$@"

    # --exit-code 1: findings make the run fail (CI friendly)
    if [ "${TRIVY_STRICT:-0}" = "1" ]; then
      set -- "$@" --exit-code 1
    fi

    if [ -n "${TRIVY_EXTRA_ARGS:-}" ]; then
      # Word-split on purpose: TRIVY_EXTRA_ARGS holds several CLI flags.
      # shellcheck disable=SC2086
      set -- "$@" $TRIVY_EXTRA_ARGS
    fi

    print_command "$TRIVY_BIN" "$@"
    exec "$TRIVY_BIN" "$@"
    ;;
  config-scan)
    # Misconfiguration/IaC scan of the mounted directory: no docker daemon and
    # no vulnerability DB needed, so TRIVY_IMAGE is not required.
    set -- config \
           --format template \
           --template "${TRIVY_REPORT_TEMPLATE:-$REPORT_TEMPLATE_DEFAULT}" \
           -o "$OUT_DIR/${TRIVY_CONFIG_REPORT_NAME:-trivy-config-report.html}" \
           "$SCAN_DIR" \
           "$@"

    # --exit-code 1: findings make the run fail (CI friendly)
    if [ "${TRIVY_STRICT:-0}" = "1" ]; then
      set -- "$@" --exit-code 1
    fi

    if [ -n "${TRIVY_EXTRA_ARGS:-}" ]; then
      # Word-split on purpose: TRIVY_EXTRA_ARGS holds several CLI flags.
      # shellcheck disable=SC2086
      set -- "$@" $TRIVY_EXTRA_ARGS
    fi

    print_command "$TRIVY_BIN" "$@"
    exec "$TRIVY_BIN" "$@"
    ;;
  *)
    # Anything else: run it as-is (shell, trivy fs/repo/config, …).
    exec "$CMD" "$@"
    ;;
esac
