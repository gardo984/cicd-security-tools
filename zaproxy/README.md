# OWASP ZAP (API scan)

One-shot DAST run with `zap-api-scan.py` against the OpenAPI (or SOAP/graphql)
definition of an external API.

## Usage

```bash
cp .env.example .env                      # optional, defaults match the mock below
export ZAP_TARGET=http://<api-host>:8030/openapi.json
docker compose run --rm zap-api           # report -> ./config/report.html
```

Any argument replaces the scan, e.g. `docker compose run --rm zap-api sh`.

## No app to scan?

`api-test` is a plain nginx serving `/health/` and `/openapi.json` on `:8030`:

```bash
docker compose up -d api-test             # unset ZAP_TARGET to use it
docker compose run --rm zap-api
docker compose stop api-test
```

## Files

| File | Purpose |
|---|---|
| `docker-compose.yml` | `zap-api` (host networking, one-shot) + `api-test` (mock target) |
| `docker/zap-api/entrypoint.sh` | command `start` (default) builds the `zap-api-scan.py` call from `ZAP_*` |
| `docker/zap-api/context.context` | sample XML context (everything in scope, no auth) |
| `docker/api-test/` | mock `/openapi.json` + `/health/` served by nginx on `:8030` |
| `.env.example` | `ZAP_*`, `CONFIG_DIR`, `API_TEST_*` |
| `config/` | host side of `/zap/wrk`: `report.html`, `zap.out` (git-ignored) |
| `images/` | report screenshot used in this README |

## Report screenshot

`docker compose run --rm zap-api` — report written to `./config/report.html`:

![zaproxy report](images/zaproxy.png)

## Notes

- `network_mode: host` (`--network=host`): the target is external, so anything
  reachable from the docker host is reachable from the container.
- `-n` needs the **XML** context format, not the YAML `env:` config.
- `-I` ships by default (warnings don't fail the run); `ZAP_STRICT=1` drops it.
- Report path is `-r report.html` inside `/zap/wrk`, i.e. `./config/report.html`.
