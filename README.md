# cicd-security-tools

Security tooling used in CI/CD pipelines, packaged so it can be run locally with
docker compose as well as inside a pipeline stage.

```
cicd-security-tools/
├── dependency-check/   # OWASP Dependency-Check: SCA of project dependencies
├── zaproxy/            # OWASP ZAP: dynamic application security testing
├── syft/               # Anchore Syft: SBOM generation (image, directory)
├── trivy/              # Aqua Trivy: image, config (IaC), fs and repo scans
└── vault/              # HashiCorp Vault: install, CLI and API reference docs
```

## Tools

| Tool | Purpose | Docs |
|---|---|---|
| [dependency-check](./dependency-check/README.md) | Software composition analysis — scans a project directory for vulnerable dependencies against an NVD/CVD feed | [dependency-check/README.md](./dependency-check/README.md) |
| [zaproxy](./zaproxy/README.md) | Dynamic application security testing (DAST) — one-shot `zap-api-scan.py` run against an API definition | [zaproxy/README.md](./zaproxy/README.md) |
| [syft](./syft/README.md) | SBOM generation — one-shot `syft` scans of an image or a directory, CycloneDX JSON output | [syft/README.md](./syft/README.md) |
| [trivy](./trivy/README.md) | Image, config (IaC), fs and repo scanning — one-shot `trivy` runs with an HTML report | [trivy/README.md](./trivy/README.md) |
| [vault](./vault/README.md) | Secrets management — install on Rocky Linux, CLI and API reference (compose stack pending) | [vault/README.md](./vault/README.md) |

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

## syft

One-shot SBOM generation: `syft` scans an image from the local docker daemon,
`syft-fs` scans a directory — CycloneDX JSON to `./report`:

```bash
cd syft
export SYFT_IMAGE=malazo/app-library:latest
docker compose run --rm syft              # -> ./report/syft-sbom.cdx.json

export SYFT_SCAN_DIR=$PWD/../my-project   # default ./target
docker compose run --rm syft-fs           # -> ./report/syft-fs-sbom.cdx.json
```

The anchore/syft image is distroless (no shell), so there is no entrypoint
script: the source and `-o <format>=/out/<file>` are compose args. See
[syft/README.md](./syft/README.md) for the variables and notes.

## trivy

One-shot trivy scans: image (local docker daemon, via `/var/run/docker.sock`),
config (IaC), fs and repo (both SCA over dependencies) — HTML report to
`./report`:

```bash
cd trivy
export TRIVY_IMAGE=alpine:3.20            # must exist in docker images
docker compose run --rm trivy             # -> ./report/trivy-report.html

# misconfigurations of a directory (IaC: Terraform, Dockerfiles, k8s…)
export TRIVY_SCAN_DIR=$PWD/target         # default ./target
docker compose run --rm trivy config-scan  # -> ./report/trivy-config-report.html
# SCA: dependencies/lockfiles and secrets of the same directory
docker compose run --rm trivy fs-scan      # -> ./report/trivy-fs-report.html

# SCA over a git repository
export TRIVY_REPO=https://github.com/aquasecurity/trivy-ci-test
docker compose run --rm trivy repo-scan    # -> ./report/trivy-repo-report.html
```

See [trivy/README.md](./trivy/README.md) for the variables, `TRIVY_STRICT=1`
(fail on findings) and the cache notes.

## vault

Installation and usage reference for HashiCorp Vault on Rocky Linux (the
containerized compose stack is still pending): `yum` install from the HashiCorp
repo, self-signed TLS certificate, systemd service, `~/.bashrc` environment,
init/unseal, CLI commands, the API entry points and an end-to-end quick start.

```bash
# on the server (as root/admin token)
export VAULT_ADDR=https://127.0.0.1:8200
export VAULT_SKIP_VERIFY=true
vault status
vault operator init -key-shares=5 -key-threshold=3
vault operator unseal <key-1>             # x3
vault login
```

See [vault/README.md](./vault/README.md) for the installation steps, the
`Quick start` exercise (policy, `userpass` user, identity entity, kv-v2 entries
from the CLI and the API) and the Swagger/OpenAPI references.

## Adding a tool
One directory per tool at the repo root, with its own `README.md`,
`.env.example` and `docker-compose.yml`, plus a link from the table above.
