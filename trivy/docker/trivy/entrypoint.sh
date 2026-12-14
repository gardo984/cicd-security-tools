#!/bin/sh
# trivy entrypoint. Commands:
#   image-scan (default) - trivy image  $TRIVY_IMAGE        (local docker daemon)
#   config-scan          - trivy config /target             (IaC misconfigurations)
#   fs-scan              - trivy fs     /target             (filesystem)
#   repo-scan            - trivy repo   $TRIVY_REPO         (git repository)
# /target is the host dir from TRIVY_SCAN_DIR (default ./target). Every scan
# writes an HTML report to /out (mounted from ./report). Any other command is
# run as-is, e.g. `docker compose run --rm trivy sh`.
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

# run_scan <report file name> <trivy args…>
# Appends the HTML report flags, --exit-code and TRIVY_EXTRA_ARGS (in that
# order, so the environment wins), prints the command and execs it.
run_scan() {
  report_name="$1"
  shift

  set -- "$@" \
         --format template \
         --template "${TRIVY_REPORT_TEMPLATE:-$REPORT_TEMPLATE_DEFAULT}" \
         -o "$OUT_DIR/$report_name"

  # --exit-code 1: findings make the run fail (CI friendly)
  if [ "${TRIVY_STRICT:-0}" = "1" ]; then
    set -- "$@" --exit-code 1
  fi

  if [ -n "${TRIVY_EXTRA_ARGS:-}" ]; then
    # Word-split on purpose: TRIVY_EXTRA_ARGS holds several CLI flags. Globbing
    # is off so patterns such as --skip-dirs '**/*' reach trivy verbatim.
    set -f
    # shellcheck disable=SC2086
    set -- "$@" $TRIVY_EXTRA_ARGS
    set +f
  fi

  print_command "$TRIVY_BIN" "$@"
  exec "$TRIVY_BIN" "$@"
}

case "$CMD" in
  image-scan)
    : "${TRIVY_IMAGE:?TRIVY_IMAGE is required (image to scan, e.g. alpine:3.20)}"
    run_scan "${TRIVY_REPORT_NAME:-trivy-report.html}" image "$TRIVY_IMAGE" "$@"
    ;;
  config-scan)
    # Misconfiguration/IaC scan of the mounted directory: no docker daemon and
    # no vulnerability DB needed, so TRIVY_IMAGE is not required.
    run_scan "${TRIVY_CONFIG_REPORT_NAME:-trivy-config-report.html}" config "$SCAN_DIR" "$@"
    ;;
  fs-scan)
    # Filesystem scan (lockfiles, language packages, secrets) of the same dir.
    run_scan "${TRIVY_FS_REPORT_NAME:-trivy-fs-report.html}" fs "$SCAN_DIR" "$@"
    ;;
  repo-scan)
    : "${TRIVY_REPO:?TRIVY_REPO is required (repository URL to scan)}"
    # Cloned into the cache dir (/root/.cache), so no extra mount is needed.
    run_scan "${TRIVY_REPO_REPORT_NAME:-trivy-repo-report.html}" repo "$TRIVY_REPO" "$@"
    ;;
  *)
    # Anything else: run it as-is (shell, trivy …).
    exec "$CMD" "$@"
    ;;
esac
