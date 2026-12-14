# Trivy (image, config, fs and repo scans)

One-shot [trivy](https://trivy.dev) runs, no server: scan a container image from
the local docker daemon, the IaC (infrastructure as code) misconfigurations of a
directory (Terraform, Dockerfiles, k8s manifests…), its dependencies and secrets
(SCA), or a git repository. Each scan writes an HTML report to `./report`.

## Usage

```bash
cp .env.example .env                       # optional
mkdir -p report cache target               # keep them owned by your user

# 1. image scan: image must exist in the local docker daemon
export TRIVY_IMAGE=alpine:3.20
docker compose run --rm trivy              # -> ./report/trivy-report.html

# 2. config scan (IaC: Terraform, Dockerfiles, k8s…): scans ${TRIVY_SCAN_DIR}
#    (default ./target)
export TRIVY_SCAN_DIR=$PWD/../my-infra
docker compose run --rm trivy config-scan  # -> ./report/trivy-config-report.html

# 3. fs scan (SCA): dependencies/lockfiles and secrets of the same directory
docker compose run --rm trivy fs-scan      # -> ./report/trivy-fs-report.html

# 4. repo scan (SCA): clones the repository into the cache dir
export TRIVY_REPO=https://github.com/aquasecurity/trivy-ci-test
docker compose run --rm trivy repo-scan    # -> ./report/trivy-repo-report.html
```

Any argument replaces the command, e.g. `docker compose run --rm trivy sh` or
`docker compose run --rm trivy trivy fs /target`.

## Files

| File | Purpose |
|---|---|
| `docker-compose.yml` | `trivy` service (one-shot; docker.sock, cache, report and target mounts) |
| `docker/trivy/entrypoint.sh` | commands `image-scan` (default), `config-scan`, `fs-scan`, `repo-scan` |
| `.env.example` | `TRIVY_IMAGE`, `TRIVY_REPO`, `TRIVY_SCAN_DIR`, the `*_REPORT_NAME` vars, `TRIVY_REPORT_TEMPLATE`, `TRIVY_STRICT`, `TRIVY_EXTRA_ARGS`, `REPORT_DIR`, `TRIVY_CACHE_DIR` |
| `report/` | host side of `/out`: one HTML per scan (git-ignored) |
| `cache/` | host side of `/root/.cache`: vulnerability DB, cloned repos (git-ignored) |
| `target/` | default host side of `/target` for `config-scan` / `fs-scan` (git-ignored) |
| `images/` | report screenshots used in this README |

## Commands

| Command | Runs | Needs |
|---|---|---|
| `image-scan` (default) | `trivy image $TRIVY_IMAGE` | `TRIVY_IMAGE` + docker daemon (image must exist locally) |
| `config-scan` | `trivy config /target` | `./target` or `TRIVY_SCAN_DIR` |
| `fs-scan` | `trivy fs /target` | `./target` or `TRIVY_SCAN_DIR` |
| `repo-scan` | `trivy repo $TRIVY_REPO` | `TRIVY_REPO` (git URL) |

`fs-scan` and `repo-scan` are the **SCA** options: they analyse the project's
dependencies (lockfiles, language packages) for vulnerable versions, plus secret
scanning. `config-scan` is **IaC** (infrastructure as code) misconfiguration —
Terraform, Dockerfiles, k8s manifests… — not SCA, and `image-scan` is the same
SCA idea applied to the packages inside a built image.

All four use the same defaults: `--format template --template @contrib/html.tpl`,
report to `/out/<name>`, `--exit-code 1` when `TRIVY_STRICT=1`, then
`TRIVY_EXTRA_ARGS`.

## Report screenshots

`docker compose run --rm trivy` — image scan, `./report/trivy-report.html`:

![trivy image scan report](images/trivy-scan-image.png)

`docker compose run --rm trivy config-scan` — config scan, `./report/trivy-config-report.html`:

![trivy config scan report](images/trivy-scan-config.png)

`docker compose run --rm trivy fs-scan` (SCA) — `./report/trivy-fs-report.html`:

![trivy fs scan report](images/trivy-scan-fs.png)

`docker compose run --rm trivy repo-scan` (SCA) — `./report/trivy-repo-report.html`:

![trivy repo scan report](images/trivy-scan-repo.png)

## Notes

- `/var/run/docker.sock` is mounted read-only and only used by `image-scan`.
  Access to the socket is root-equivalent on the host.
- `TRIVY_STRICT=1` appends `--exit-code 1` to every command, so findings fail the
  run. `TRIVY_EXTRA_ARGS` is appended last (e.g. `--severity HIGH,CRITICAL`,
  `--scanners vuln,secret`, or a `--template` that overrides the default).
- `repo-scan` clones into `/root/.cache`, so it needs network access and no
  extra mount; `image-scan` is the only command that uses the docker socket.
- **Monorepos:** `--skip-dirs` only *excludes* — no `!` negation, and it matches
  directories only (files need `--skip-files`). To scan a single component,
  either exclude the others via `TRIVY_EXTRA_ARGS` (e.g. `--skip-dirs
  app-backoffice --skip-dirs app-online-store` with `repo-scan`) or point
  `TRIVY_SCAN_DIR` at it and use `fs-scan` / `config-scan`.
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
