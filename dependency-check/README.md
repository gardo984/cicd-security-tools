# OWASP Dependency-Check (local mirror + CLI)

Local docker-compose reproduction of the `Security Checks` stage of
`project_jenkins/vars/deployPythonApp.groovy`.

```
dc-cli ──► dc-db (nginx) ──► nvd_cache/nvdcve-*.json.gz
  │
  └──► /report (report/)  +  /workspace (workspace/)
```

## Services

| Service | Image | Purpose |
|---|---|---|
| `dc-db` | `nginx:alpine` | Serves the NVD/CVD feed mirror at `http://dc-db/nvd_cache/…` (placeholder for the files to be provided later) |
| `dc-cli` | `docker.io/owasp/dependency-check` | Runs `dependency-check.sh` against `/workspace` and writes `/report` |

Network: `dc-net` (bridge). Data volume: `dc-data` → `/usr/share/dependency-check/data`
(keeps the H2 database between runs so the feed is not re-imported every time).

## Jenkins → compose mapping (`stage('Security Checks')`)

The pipeline's docker agent:

```groovy
docker {
    image "docker.io/owasp/dependency-check:latest"
    args """
        -u root \
        -v ${WORKSPACE}:/workspace:rw \
        -v /tmp/report:/report:rw \
        --add-host=nvd.internal:${JENKINS_HOST} \
        --entrypoint=''
    """
}
```

becomes:

| Jenkins | compose |
|---|---|
| `-u root` | `user: root` |
| `--entrypoint=''` + `sh "…"` | `entrypoint: ["/opt/entrypoint.sh"]` (`docker/dc-cli/entrypoint.sh`) |
| `-v ${WORKSPACE}:/workspace:rw` | `${WORKSPACE:-./workspace}:/workspace:rw` |
| `-v /tmp/report:/report:rw` | `${REPORT_DIR:-./report}:/report:rw` |
| `--add-host=nvd.internal:${JENKINS_HOST}` | `extra_hosts: ["nvd.internal:${JENKINS_HOST:-host-gateway}"]` |
| `sh "…/dependency-check.sh ${DEPENDENCY_ARGS}"` | entrypoint builds `--scan /workspace --out /report --format $DC_FORMAT …` from the `DC_*` env (extra args come from `DC_EXTRA_ARGS`) |
| `--nvdDatafeed http://nvd.internal/nvd_cache/nvdcve-{0}.json.gz` | `DC_NVD_DATAFEED=http://dc-db/nvd_cache/nvdcve-{0}.json.gz` |

`JENKINS_HOST` is `hostname -I | awk '{print $1}'` in the pipeline, i.e. the
docker host — hence the `host-gateway` default. The feed itself is consumed by
service name (`dc-db`), so publishing `DC_DB_PORT` is only needed to browse it.

## Usage

```bash
cp .env.example .env          # already done, adjust if needed

# 1. feed mirror (placeholder nginx serving ./nvd_cache)
docker compose up -d dc-db

# 2. put the sources to scan in the "${WORKSPACE}" dir (./workspace)
#    and the feed files in ./nvd_cache (nvdcve-YYYY.json.gz)

# 3. run the scan once (writes ./report)
docker compose run --rm dc-cli
# or
docker compose up dc-cli

# any argument skips the scan and runs that command instead
docker compose run --rm dc-cli sh

# check the mirror
curl -I http://localhost:8080/nvd_cache/
```

Typical flags via `.env`:

```bash
DC_FORMAT=HTML
DC_EXTRA_ARGS="--failOnCVSS 7 --exclude **/tests/**"
WORKSPACE=./workspace/app-library   # same subdir the pipeline scans
```

There is no `DC_PROJECT`: the Jenkins pipeline does not pass `--project`, so the
compose file does not either. Add it to `DC_EXTRA_ARGS` (`--project backend-zoo`)
if you want a project name in the report.

## Auto-detected flags

`docker/dc-cli/entrypoint.sh` adds `--enableExperimental` when `/workspace`
looks like a Python environment: the directory is (or ends in) `site-packages`,
or it contains `*.dist-info` / `*.egg-info` metadata next to the sources. The
Python analyzer is experimental in dependency-check — without the flag the
`.py` files are silently skipped. A notice is printed on stderr:

```
dc-cli: /workspace looks like a Python site-packages directory, adding --enableExperimental
```

## Mirror contents (`dc-db` / `nvd_cache/`)

The CLI requests, relative to `DC_NVD_DATAFEED`'s directory, the
`nvd-data-mirror` layout (confirmed from the access log against v13.0.0):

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
