# Grype (SBOM vulnerability scan)

One-shot [grype](https://github.com/anchore/grype) runs, no server: scan a
Software Bill of Materials (SBOM) produced by the [syft](../syft/README.md)
stack — or any CycloneDX / SPDX SBOM — for known vulnerabilities in its
packages. Each scan writes a report to `./report` (JSON by default).

## Usage

```bash
cp .env.example .env                       # optional
mkdir -p sbom report cache                 # keep them owned by your user

# 1. SBOM from the syft stack (image or directory scan)
cp ../syft/report/syft-sbom.cdx.json sbom/ # default GRYPE_SBOM name
docker compose run --rm grype              # -> ./report/grype-report.json

# 2. another SBOM / another report format
GRYPE_SBOM=my-app.cdx.json GRYPE_FORMAT=table GRYPE_REPORT_NAME=grype-report.txt \
  docker compose run --rm grype
```

Any argument replaces the command, e.g. `docker compose run --rm grype
sbom:/sbom/syft-sbom.cdx.json -o json=/out/x.json --fail-on high`, or
`docker compose run --rm grype version`.

## Files

| File | Purpose |
|---|---|
| `docker-compose.yml` | `grype` service (one-shot; sbom, cache and report mounts) |
| `.env.example` | `GRYPE_VERSION`, `GRYPE_SBOM`, `GRYPE_FORMAT`, `GRYPE_REPORT_NAME`, `GRYPE_DB_CACHE_DIR`, `GRYPE_SBOM_DIR`, `REPORT_DIR`, `GRYPE_CACHE_DIR` |
| `report/` | host side of `/out`: one report per scan (git-ignored) |
| `sbom/` | host side of `/sbom` (read-only): the SBOM to scan (git-ignored) |
| `cache/` | host side of `/root/.cache`: vulnerability DB (git-ignored) |

## Scan

| Command | Runs | Needs |
|---|---|---|
| `sbom-scan` (default) | `grype sbom:/sbom/$GRYPE_SBOM` | an SBOM in `./sbom` (or `GRYPE_SBOM_DIR`) |

The default command is equivalent to `grype sbom:/sbom/<file> -o
<format>=/out/<name>`. grype reads the SBOM from the read-only `/sbom` mount,
looks packages up in its vulnerability DB (cached in `/root/.cache/grype`) and
writes the report to `/out`, i.e. `./report` on the host. See `grype --help`
for the formats (`json`, `table`, `cyclonedx`, `sarif`, `template` …).

## Notes

- The anchore/grype image is distroless (no shell, only `/grype`), so there is
  no entrypoint script: the SBOM path and `-o <format>=/out/<file>` are plain
  compose args. To change flags that are not in `.env` (e.g. `--fail-on high`,
  `--only-fixed`, `--distro alpine:3.20`), pass the full command after the
  service name.
- grype exits **0 even when it finds vulnerabilities** unless `--fail-on
  <severity>` is passed (e.g. `docker compose run --rm grype
  sbom:/sbom/syft-sbom.cdx.json -o json=/out/grype-report.json --fail-on high`),
  which makes findings at/above that severity fail the run — useful in CI.
- The first run downloads the vulnerability DB into `./cache/grype` (hundreds
  of MB; written as root). Point `GRYPE_CACHE_DIR` elsewhere (e.g.
  `$HOME/.cache/grype`) if you prefer, or delete `./cache` to refresh it.
- An SBOM from an end-of-life distro still scans, but grype warns that the
  vulnerability data for it may be incomplete (e.g. alpine 3.20).
- `report/`, `sbom/` and `cache/` are git-ignored, so create them first if you
  want them owned by your user instead of root (docker creates missing
  bind-mount sources as root).
