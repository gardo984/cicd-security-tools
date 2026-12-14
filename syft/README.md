# Syft (SBOM generation)

One-shot [syft](https://github.com/anchore/syft) runs, no server: generate a
Software Bill of Materials from a container image in the local docker daemon or
from a project directory. Each run writes an SBOM to `./report` (CycloneDX JSON
by default).

## Usage

```bash
cp .env.example .env                       # optional
mkdir -p report target                     # keep them owned by your user

# 1. image scan: image must exist in the local docker daemon
export SYFT_IMAGE=alpine:3.20              # e.g. malazo/app-library:latest
docker compose run --rm syft               # -> ./report/syft-sbom.cdx.json

# 2. directory scan: scans ${SYFT_SCAN_DIR} (default ./target)
export SYFT_SCAN_DIR=$PWD/../my-project
docker compose run --rm syft-fs        # -> ./report/syft-fs-sbom.cdx.json
```

Any argument replaces the command, e.g. `docker compose run --rm syft scan
dir:/target -o spdx-json=/out/sbom.spdx.json`.

## Files

| File | Purpose |
|---|---|
| `docker-compose.yml` | services `syft` (image scan) and `syft-fs` (directory scan) |
| `.env.example` | `SYFT_VERSION`, `SYFT_IMAGE`, `SYFT_FORMAT`, `SYFT_REPORT_NAME`, `SYFT_SCAN_DIR`, `SYFT_FS_REPORT_NAME`, `REPORT_DIR` |
| `report/` | host side of `/out`: one SBOM per scan (git-ignored) |
| `target/` | default host side of `/target` for `syft-fs` (git-ignored) |

## Services

| Service | Runs | Needs |
|---|---|---|
| `syft` | `syft scan docker:$SYFT_IMAGE` | `SYFT_IMAGE` + docker daemon (image must exist locally) |
| `syft-fs` | `syft scan dir:/target` | `./target` or `SYFT_SCAN_DIR` |

The anchore/syft image is distroless (no shell, only `/syft`), so there is no
entrypoint script: each service passes the source and `-o
<format>=/out/<file>` as plain args. Any extra args can be appended to the
command, e.g. `docker compose run --rm syft scan docker:alpine:3.20 -o
cyclonedx-json=/out/sbom.json --exclude '**/test/**'`.

## Notes

- `/var/run/docker.sock` is mounted read-only and only used by the `syft` service.
  Access to the socket is root-equivalent on the host.
- `SYFT_FORMAT` accepts any syft output format: `cyclonedx-json` (default),
  `spdx-json`, `syft-json`, `github-json`, `cyclonedx-xml`, `spdx-tag-value`…
  For a format that is not in the env, run the service with your own args:
  `docker compose run --rm syft scan docker:alpine:3.20 -o spdx-json=/out/x.json`.
- syft has no `--fail-on` / `--exit-code` flag, so a scan exits 0 when it
  writes the SBOM.
- `syft-fs` reads the mounted directory directly, so it needs neither the
  docker daemon nor a vulnerability DB.
- `report/` and `target/` are git-ignored, so create them first if you want them
  owned by your user instead of root (docker creates missing bind-mount sources
  as root).
