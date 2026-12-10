#!/bin/sh
# dc-cli entrypoint. No arguments (default): run the OWASP Dependency-Check
# scan over /workspace and write the report to /report, mirroring the
# "Security Checks" stage of project_jenkins/vars/deployPythonApp.groovy.
set -eu

DC_BIN="/usr/share/dependency-check/bin/dependency-check.sh"
SCAN_DIR="/workspace"
REPORT_DIR="/report"

# Any argument: run it as-is (e.g. `docker compose run --rm dc-cli sh`).
if [ "$#" -gt 0 ]; then
  exec "$@"
fi

# The Python analyzer is experimental in dependency-check: without
# --enableExperimental the .py files are silently ignored. Detect the usual
# shape of an installed environment — the directory is (or ends in)
# site-packages, or carries *.dist-info / *.egg-info metadata next to the
# sources — and enable it by default.
is_site_packages() {
  dir="${1%/}"

  [ "${dir##*/}" = "site-packages" ] && return 0

  for entry in "$dir"/*.dist-info "$dir"/*.egg-info; do
    [ -e "$entry" ] && return 0
  done

  return 1
}

# Optional settings come from the environment; when unset the flag is left
# out entirely (dependency-check rejects empty option values). Extra flags
# (--failOnCVSS, --noupdate, …) go through DC_EXTRA_ARGS.
set -- --scan "$SCAN_DIR" --out "$REPORT_DIR" --format "${DC_FORMAT:-HTML}"

if is_site_packages "$SCAN_DIR"; then
  echo "dc-cli: $SCAN_DIR looks like a Python site-packages directory, adding --enableExperimental" >&2
  set -- "$@" --enableExperimental
fi

if [ -n "${DC_NVD_DATAFEED:-}" ]; then
  set -- "$@" --nvdDatafeed "$DC_NVD_DATAFEED"
fi

if [ -n "${DC_EXTRA_ARGS:-}" ]; then
  # Word-split on purpose: DC_EXTRA_ARGS holds several CLI flags.
  # shellcheck disable=SC2086
  set -- "$@" $DC_EXTRA_ARGS
fi

printf "\n### Scanning dir /workspace ###\n\n"
ls -ltra /workspace
printf "\n### ---------------- ###\n\n"

# Echo the exact invocation so it can be reproduced by hand; arguments that
# carry spaces, globs or quotes are printed single-quoted.
print_command() {
  printf 'dc-cli:'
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
  printf '\n\n'
}

print_command "$DC_BIN" "$@"

exec "$DC_BIN" "$@"
