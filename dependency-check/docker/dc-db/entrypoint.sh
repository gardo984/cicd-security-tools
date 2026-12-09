#!/bin/sh
# dc-db entrypoint. Command "start" (default): pull the NVD/CVD feed,
# then serve it with nginx and follow the access log.
set -eu

ACCESS_LOG="/var/log/nginx/nvd-access.log"
CMD="${1:-start}"

case "$CMD" in
  start)
    /opt/update-nvd.sh

    # -F follows across rotations and waits until nginx creates the file.
    tail -F "$ACCESS_LOG" &
    # nginx stays PID 1 so SIGTERM from `docker stop` is handled gracefully.
    exec nginx -g 'daemon off;'
    ;;
  *)
    # Anything else: run it as-is (e.g. `docker compose run dc-db sh`).
    exec "$@"
    ;;
esac
