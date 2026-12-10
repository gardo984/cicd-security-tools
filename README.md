# cicd-security-tools

Security tooling used in CI/CD pipelines, packaged so it can be run locally with
docker compose as well as inside a pipeline stage.

```
cicd-security-tools/
├── dependency-check/   # OWASP Dependency-Check: SCA of project dependencies
└── zaproxy/            # OWASP ZAP: dynamic application security testing (pending)
```

## Tools

| Tool | Purpose | Docs |
|---|---|---|
| [dependency-check](./dependency-check/README.md) | Software composition analysis — scans a project directory for vulnerable dependencies against an NVD/CVD feed | [dependency-check/README.md](./dependency-check/README.md) |
| [zaproxy](./zaproxy) | Dynamic application security testing (DAST) against a running app | README pending |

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

Placeholder for the OWASP ZAP setup; directory created, documentation and compose
files to come.

## Adding a tool

One directory per tool at the repo root, with its own `README.md`,
`.env.example` and `docker-compose.yml`, plus a link from the table above.
