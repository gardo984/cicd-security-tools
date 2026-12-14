# Trivy (image + config scan)

One-shot [trivy](https://trivy.dev) runs, no server: scan a container image from
the local docker daemon, or the misconfigurations of a directory (Terraform,
Dockerfiles, k8s manifests…). Both write an HTML report to `./report`.

## Usage

```bash
cp .env.example .env                       # optional
mkdir -p report cache target               # keep them owned by your user

# 1. image scan: image must exist in the local docker daemon
export TRIVY_IMAGE=alpine:3.20
docker compose run --rm trivy              # -> ./report/trivy-report.html

# 2. config scan: scans ${TRIVY_SCAN_DIR} (default ./target)
export TRIVY_SCAN_DIR=$PWD/../my-infra
docker compose run --rm trivy config-scan  # -> ./report/trivy-config-report.html
```

Any argument replaces the command, e.g. `docker compose run --rm trivy sh` or
`docker compose run --rm trivy trivy fs /target`.

## Files

| File | Purpose |
|---|---|
| `docker-compose.yml` | `trivy` service (one-shot; docker.sock, cache, report and target mounts) |
| `docker/trivy/entrypoint.sh` | commands `image-scan` (default) and `config-scan` |
| `.env.example` | `TRIVY_IMAGE`, `TRIVY_REPORT_NAME`, `TRIVY_REPORT_TEMPLATE`, `TRIVY_SCAN_DIR`, `TRIVY_CONFIG_REPORT_NAME`, `TRIVY_STRICT`, `TRIVY_EXTRA_ARGS`, `REPORT_DIR`, `TRIVY_CACHE_DIR` |
| `report/` | host side of `/out`: `trivy-report.html`, `trivy-config-report.html` (git-ignored) |
| `cache/` | host side of `/root/.cache`: vulnerability DB (git-ignored) |
| `target/` | default host side of `/target` for `config-scan` (git-ignored) |
| `images/` | report screenshots used in this README |

## Commands

| Command | Runs | Needs |
|---|---|---|
| `image-scan` (default) | `trivy image --format template --template @contrib/html.tpl -o /out/… $TRIVY_IMAGE` | `TRIVY_IMAGE` + docker daemon (image must exist locally) |
| `config-scan` | `trivy config --format template --template @contrib/html.tpl -o /out/… /target` | `./target` (or `TRIVY_SCAN_DIR`) |

## Report screenshots

`docker compose run --rm trivy` — image scan, `./report/trivy-report.html`:

![trivy image scan report](images/trivy-scan-image.png)

`docker compose run --rm trivy config-scan` — config scan, `./report/trivy-config-report.html`:

![trivy config scan report](images/trivy-scan-config.png)

## Notes

- `/var/run/docker.sock` is mounted read-only and only used by `image-scan`.
  Access to the socket is root-equivalent on the host.
- `TRIVY_STRICT=1` appends `--exit-code 1` to both commands, so findings fail the
  run. `TRIVY_EXTRA_ARGS` is appended last (e.g. `--severity HIGH,CRITICAL`,
  `--scanners vuln,secret`, or a `--template` that overrides the default).
- `report/`, `cache/` and `target/` are git-ignored, so create them first if you
  want them owned by your user instead of root (docker creates missing
  bind-mount sources as root).
- The trivy DB alone is ~2 GB once `java-db` is pulled in; point
  `TRIVY_CACHE_DIR` elsewhere (e.g. `$HOME/.cache/trivy`) or prune it from a
  container:

  ```bash
  docker compose run --rm trivy trivy clean --all     # DB + scan cache
  docker compose run --rm trivy trivy clean --scan-cache
  ```
