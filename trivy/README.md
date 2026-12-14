# Trivy (image scan)

One-shot `trivy image` run against an image in the local docker daemon, with the
HTML report written to `./report`.

## Usage

```bash
cp .env.example .env                       # optional
export TRIVY_IMAGE=alpine:3.20             # image must exist locally
docker compose run --rm trivy              # report -> ./report/trivy-report.html
```

`report/` and `cache/` are git-ignored, so create them first (`mkdir -p report 
cache`) if you want them owned by your user instead of root (docker creates
missing bind-mount sources as root).

Any argument replaces the scan, e.g. `docker compose run --rm trivy sh` or
`docker compose run --rm trivy trivy fs /out`.

## Files

| File | Purpose |
|---|---|
| `docker-compose.yml` | `trivy` service (one-shot, docker.sock + cache + report mounts) |
| `docker/trivy/entrypoint.sh` | command `image-scan` (default) builds the `trivy image` call from `TRIVY_*` |
| `.env.example` | `TRIVY_IMAGE`, `TRIVY_REPORT_NAME`, `TRIVY_REPORT_TEMPLATE`, `TRIVY_STRICT`, `TRIVY_EXTRA_ARGS`, `REPORT_DIR`, `TRIVY_CACHE_DIR` |
| `report/` | host side of `/out`: `trivy-report.html` (git-ignored) |
| `cache/` | host side of `/root/.cache`: vulnerability DB (git-ignored) |

## Notes

- `/var/run/docker.sock` is mounted read-only: trivy asks the local daemon for
  the image, so `TRIVY_IMAGE` must be an image the daemon knows (`docker images`).
  Access to the socket is root-equivalent on the host.
- `TRIVY_STRICT=1` appends `--exit-code 1`, so findings fail the run.
- The default template is the image's own `@contrib/html.tpl`; a `--template`
  in `TRIVY_EXTRA_ARGS` overrides it.
- The cache is a bind dir (`./cache`) rather than `$HOME/Library/Caches`, so the
  stack behaves the same on Linux and macOS. It is written as root and the trivy
  DB alone is ~2 GB; point `TRIVY_CACHE_DIR` elsewhere (e.g. `$HOME/.cache/trivy`)
  or prune it from a container:

  ```bash
  docker compose run --rm trivy trivy clean --all     # DB + scan cache
  docker compose run --rm trivy trivy clean --scan-cache
  ```
