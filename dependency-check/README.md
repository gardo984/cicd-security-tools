# OWASP Dependency-Check (local mirror + CLI)

Local docker-compose setup for OWASP Dependency-Check: `dc-cli` scans a project
directory and reports against an NVD/CVD feed served by a local `dc-db` mirror.

```
dc-cli ──► dc-db (nginx) ──► nvd_cache/nvdcve-*.json.gz
  │
  └──► /report (report/)  +  /workspace (workspace/)
```

## Glossary

| Section | What it covers |
|---|---|
| [Services](#services) | what `dc-db` and `dc-cli` are, network and data volume |
| [Configuration](#configuration) | every `.env` variable, `nvd.internal` / `JENKINS_HOST` notes |
| [Usage](#usage) | `export WORKSPACE=…` + `docker compose run --rm dc-cli`, Python note |
| [Auto-detected flags](#auto-detected-flags) | when `--enableExperimental` is added automatically |
| [Report screenshot](#report-screenshot) | what the generated HTML report looks like |
| [Mirror contents](#mirror-contents) | files the CLI expects under `nvd_cache/` |
| [Pending](#pending) | known gaps / placeholders |

## Services

| Service | Image | Purpose |
|---|---|---|
| `dc-db` | `nginx:alpine` | Serves the NVD/CVD feed mirror at `http://dc-db/nvd_cache/…` (placeholder for the files to be provided later) |
| `dc-cli` | `docker.io/owasp/dependency-check` | Runs `dependency-check.sh` against `/workspace` and writes `/report` |

Network: `dc-net` (bridge). Data volume: `dc-data` → `/usr/share/dependency-check/data`
(keeps the H2 database between runs so the feed is not re-imported every time).

## Configuration

Everything is driven from `.env` (see `.env.example`):

| Variable | Default | Used for |
|---|---|---|
| `WORKSPACE` | `./workspace` | project directory, mounted at `/workspace` |
| `REPORT_DIR` | `./report` | report output, mounted at `/report` |
| `DC_FORMAT` | `HTML` | `--format` |
| `DC_NVD_DATAFEED` | `http://dc-db/nvd_cache/nvdcve-{0}.json.gz` | `--nvdDatafeed` |
| `DC_EXTRA_ARGS` | *(empty)* | any extra CLI flags |
| `DC_VERSION` | `latest` | `dc-cli` image tag |
| `DC_DB_IMAGE` | `nginx:alpine` | `dc-db` image |
| `DC_DB_PORT` | `8080` | published port of the mirror |
| `JENKINS_HOST` | `host-gateway` | target of the `nvd.internal` host alias |

Notes:

- The feed is consumed over `dc-net` by service name (`dc-db`), so `DC_DB_PORT`
  is only needed to browse the mirror from the host.
- `extra_hosts` maps `nvd.internal` to `JENKINS_HOST` (the docker host), for
  environments where the mirror is referenced by that name instead of `dc-db`.
  `JENKINS_HOST` is optional and defaults to `host-gateway`.
- Setting `JENKINS_HOST` only moves the alias; it does **not** change
  `DC_NVD_DATAFEED`, which keeps pointing at `dc-db` by default. To read the
  feed through `nvd.internal`, set both, and keep the port that actually serves
  the mirror:

  ```bash
  JENKINS_HOST=<host-ip>
  # mirror served on the host's port 80
  DC_NVD_DATAFEED=http://nvd.internal/nvd_cache/nvdcve-{0}.json.gz
  # mirror served by dc-db through its published port (DC_DB_PORT, default 8080)
  DC_NVD_DATAFEED=http://nvd.internal:8080/nvd_cache/nvdcve-{0}.json.gz
  ```

## Usage

```bash
cp .env.example .env          # already done, adjust if needed

# 1. point WORKSPACE at the project to scan
export WORKSPACE=<project-directory>

# 2. run the scan once; the report is written to ./report
docker compose run --rm dc-cli
```

`dc-db` is pulled up automatically as a dependency of `dc-cli` (it waits for
the mirror to become healthy), so it does not have to be started by hand. It is
left running afterwards; stop it with `docker compose stop dc-db` when you are
done. The first run also needs the feed files in `./nvd_cache`
(`nvdcve-YYYY.json.gz` + `.meta`, see below).

For **Python projects**, point `WORKSPACE` at the `site-packages` of the
virtualenv instead of the project root — that is what the Python analyzer reads,
and it also triggers the automatic `--enableExperimental` (see
[Auto-detected flags](#auto-detected-flags)):

```bash
export WORKSPACE=<project-directory>/.venv/lib/python3.12/site-packages
```

Other useful invocations:

```bash
# any argument skips the scan and runs that command instead
docker compose run --rm dc-cli sh

# publish the mirror only (e.g. to inspect it)
docker compose up -d dc-db
curl -I http://localhost:8080/nvd_cache/

# stop everything when finished
docker compose stop dc-db
```

`WORKSPACE` may also live in `.env` (default `./workspace`); exporting it per
project is just more convenient.

## Auto-detected flags

`docker/dc-cli/entrypoint.sh` adds `--enableExperimental` when `/workspace`
looks like a Python environment: the directory is (or ends in) `site-packages`,
or it contains `*.dist-info` / `*.egg-info` metadata next to the sources. The
Python analyzer is experimental in dependency-check — without the flag the
`.py` files are silently skipped. A notice is printed on stderr:

```
dc-cli: /workspace looks like a Python site-packages directory, adding --enableExperimental
```

**Reminder for Python:** point `WORKSPACE` at the `site-packages` of the
virtualenv (`<project>/.venv/lib/python3.x/site-packages`). Scanning the project
root works but sees no installed dependencies, so nearly nothing is reported.

## Report screenshot

`docker compose run --rm dc-cli` — report written to `./report` (HTML by
default, `DC_FORMAT` to change it):

![dependency-check report](images/dependency-check.png)

## Mirror contents

The feed served by `dc-db` from `nvd_cache/`. The CLI requests, relative to
`DC_NVD_DATAFEED`'s directory, the `nvd-data-mirror` layout (confirmed from the
access log against v13.0.0):

```
cache.properties
nvdcve-modified.meta
nvdcve-modified.json.gz
nvdcve-<year>.meta
nvdcve-<year>.json.gz
```

If these are missing the scan aborts with:
`Unable to download & parse the data feed .meta file for modified`.

Note: `--nvdDatafeed` is accepted by the image but not listed in `--help`
on v12/v13, so it cannot be verified by grepping the help output.

## Pending

- `nginx/default.conf` and `./nvd_cache` are placeholders: replace with the real
  nginx config / CVD data when provided.
- If the feed needs to be refreshed from upstream, a `--updateonly` job is the
  natural place (not added yet).
