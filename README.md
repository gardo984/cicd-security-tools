# cicd-security-tools

Security tooling used in CI/CD pipelines, packaged so it can be run locally with
docker compose as well as inside a pipeline stage.

```
cicd-security-tools/
├── dependency-check/   # OWASP Dependency-Check: SCA of project dependencies
└── zaproxy/            # OWASP ZAP: dynamic application security testing
```

## Tools

| Tool | Purpose | Docs |
|---|---|---|
| [dependency-check](./dependency-check/README.md) | Software composition analysis — scans a project directory for vulnerable dependencies against an NVD/CVD feed | [dependency-check/README.md](./dependency-check/README.md) |
| [zaproxy](./zaproxy/README.md) | Dynamic application security testing (DAST) — one-shot `zap-api-scan.py` run against an API definition | [zaproxy/README.md](./zaproxy/README.md) |

## dependency-check

Self-contained: `dc-cli` (the scanner) plus a `dc-db` nginx mirror that serves
the NVD/CVD feed, both on a private `dc-net` bridge network.

```bash
cd dependency-check
cp .env.example .env                      # first time only
export WORKSPACE=<project-directory>      # Python: .../.venv/lib/python3.x/site-packages
docker compose run --rm dc-cli            # report lands in ./report
```

Locally generated state stays out of git (`dependency-check/.env`,
`nvd_cache/`, `workspace/`, `report/`). See
[dependency-check/README.md](./dependency-check/README.md) for the variable
reference, the Python `--enableExperimental` note and the expected feed layout.

## zaproxy

One-shot API scan with `zap-api-scan.py`, using host networking so an external
(or host-bound) target is reachable, and an XML context file for scope/auth:

```bash
cd zaproxy
export ZAP_TARGET=http://<api-host>:8030/openapi.json
docker compose run --rm zap-api           # report -> ./config/report.html
```

Without an application to test, `docker compose up -d api-test` serves a mock
`/openapi.json` + `/health/` on port 8030.

See [zaproxy/README.md](./zaproxy/README.md) for the variable list and notes
(context must be XML, `ZAP_STRICT=1` to fail on warnings).

## Adding a tool

One directory per tool at the repo root, with its own `README.md`,
`.env.example` and `docker-compose.yml`, plus a link from the table above.
