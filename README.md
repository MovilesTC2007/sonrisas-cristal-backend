# Sonrisas de Cristal — Backend

[![tests](https://github.com/MovilesTC2007/sonrisas-cristal-backend/actions/workflows/tests.yml/badge.svg)](https://github.com/MovilesTC2007/sonrisas-cristal-backend/actions/workflows/tests.yml)
[![linter](https://github.com/MovilesTC2007/sonrisas-cristal-backend/actions/workflows/linter.yml/badge.svg)](https://github.com/MovilesTC2007/sonrisas-cristal-backend/actions/workflows/linter.yml)
[![security](https://github.com/MovilesTC2007/sonrisas-cristal-backend/actions/workflows/security.yml/badge.svg)](https://github.com/MovilesTC2007/sonrisas-cristal-backend/actions/workflows/security.yml)
[![db](https://github.com/MovilesTC2007/sonrisas-cristal-backend/actions/workflows/db.yml/badge.svg)](https://github.com/MovilesTC2007/sonrisas-cristal-backend/actions/workflows/db.yml)

API backend for Sonrisas de Cristal, daycare organization. It powers the
[Sonrisas Asistencias (Android)](https://github.com/MovilesTC2007/sonrisas-asistencia-android):
authentication, invitations/onboarding, shift scheduling, attendance,
leave/vacation requests, and personnel history.

## Table of contents

- [Architecture](#architecture)
- [Technical decisions](#technical-decisions)
- [Screenshots](#screenshots)
- [CI/CD](#cicd)
- [Tech stack](#tech-stack)

## About

This project began as a coursework assignment — TC2007B. And
evolved into a security-focused engineering exercise: a substantial part
of the work here is reviewing and remediating access-control and
infrastructure issues rather than adding new features. 

Built for Fundación Estancias Infantiles Sonrisas de Cristal A.C.

## Architecture

```mermaid
flowchart TD
    android[Android app]
    browser[Browser / curl / requests/*.http]

    subgraph internet[" "]
        android
        browser
    end

    cf[Cloudflare Tunnel]
    nginx[Nginx<br/>TLS termination, security headers, rate limiting]
    api[FastAPI<br/>ABAC via Oso/Polar]
    db[(PostgreSQL)]
    pgexp[postgres-exporter]
    prom[Prometheus]
    graf[Grafana]
    zap[OWASP ZAP<br/>opt-in, --profile security]

    android -->|HTTPS| cf
    browser -->|HTTPS, dev only| nginx
    cf --> nginx
    nginx -->|proxy_pass, two rate-limit zones| api
    api -->|connection pool| db
    pgexp --> db
    prom -->|scrapes /metrics| api
    prom -->|scrapes| pgexp
    graf -->|queries| prom
    zap -.->|active scan, manual run| api
```

Nothing except Nginx is reachable from outside the Docker network:
`db` and `api` don't publish ports in the production Compose file, only in
the local-development override. Every service communicates by Docker
Compose service name over an internal bridge network.

## Technical decisions

**Access control is ABAC, not a pile of `if role == "director"` checks.**
There are three roles — director, encargado (daycare supervisor), and
staff — and the rules governing who can see or edit what live in one
place, `api/policy.polar`, evaluated by [Oso](https://www.osohq.com/).
Every endpoint loads the real resource from the database first and then
asks the policy whether the request is allowed, instead of trusting
anything the client claims about ownership. This is the area that received
the most review — see the BOLA findings in the hardening doc for what used
to go wrong here.

**JWTs, but logout actually works.** Sessions are JWTs signed with a key
that's validated for length at startup, so the API never silently runs
with a weak key. Logging out writes the token's `jti` to a small
`revoked_token` table instead of an in-memory blacklist, so revocation
survives an API restart and works across multiple workers. Passwords are
hashed with bcrypt plus an HMAC pepper mounted as a Docker secret file
rather than an environment variable — secret files don't show up in
`docker inspect`, environment variables do.

Known limitation: access tokens are only valid for 30 minutes
(`ACCESS_TOKEN_EXPIRE_MINUTES`) and there's no refresh token yet, so
clients currently have to re-authenticate on expiry rather than renewing
silently. A short-lived access / longer-lived refresh pair is the planned
fix.

**The API doesn't connect to Postgres as the superuser.** A dedicated
`API_DB_USER` role, created by `04-api-role.sql`, has only
`SELECT/INSERT/UPDATE/DELETE` on the application's own tables. If a SQL
injection bug ever surfaces, this is the difference between "some rows
leaked" and "the database is gone."

**Rate limiting happens twice, by design.** Nginx defines two `limit_req`
zones — a loose one for general traffic and a strict one specifically on
`/auth/login` and `/invitations/redeem`. FastAPI's `slowapi` enforces the
same limits independently on those routes. The redundancy is intentional:
if Nginx is ever misconfigured, bypassed, or the API is reached directly
on a development port, a second layer still protects login.

Both layers count per client address. Requests arrive through a tunnel, so
Nginx reads the address from `X-Forwarded-For`, but only when the request
comes from `cloudflared` or the host (Tailscale Funnel). The API only accepts
it from Nginx. Both look the other service up by name, so no address is
configured anywhere, and they can start or be recreated in any order.

**Containers run as non-root, read-only, with capabilities dropped.**
Every service in `compose.yml` sets `cap_drop: ALL` and re-adds only the
specific capability it needs (e.g. Nginx needs `NET_BIND_SERVICE` to bind
port 443). The API container doesn't even own its own source files — they
remain root-owned so a compromised process can't rewrite its own code even
if `read_only` were ever disabled by mistake.

**Prometheus and Grafana provide real visibility**, not just logs. The API
exposes `/metrics`, Postgres is scraped through `postgres-exporter`, and
Grafana sits on top of Prometheus. See the screenshot below.

**Public access goes through a Cloudflare Tunnel**, not an open port on
whatever host this runs on. `cloudflared` opens an outbound connection to
Cloudflare and receives a URL in return — no inbound firewall rule is
required.

## Screenshots

The images are hosted as GitHub attachments, not in the repository.

**Swagger / API docs** (`/docs`)

![Swagger UI con la documentación interactiva de la API](https://github.com/user-attachments/assets/760d9f55-d53f-4278-bade-e6c7da6cca44)

**Grafana dashboard**

![Dashboard de Grafana con métricas de la API y PostgreSQL](https://github.com/user-attachments/assets/b466928b-a5e5-4112-9f53-c501973377c9)

## CI/CD

Four GitHub Actions workflows run on every push and pull request:
`linter.yml` (ruff), `tests.yml` (the pytest policy suite — 69 cases
against Oso directly, no database required), `db.yml` (brings up just the
`db` container and confirms it reports healthy), and `security.yml`
(`pip-audit` against locked production dependencies, plus a Gitleaks scan
of the full git history).

Known gaps, documented rather than hidden:

- All workflows run on a **self-hosted runner** and trigger on
  `pull_request` with no restriction on where the PR originates. On
  GitHub-hosted runners that's standard practice; on a self-hosted runner
  it means a pull request from an untrusted source could execute arbitrary
  code on that machine. The practical risk is low for a small academic
  repository, but it's not a pattern to carry into anything that matters.
- `linter.yml` and `tests.yml` install `uv` via `curl | sh`, unpinned. This
  works reliably but isn't ideal supply-chain hygiene — there's no hash
  verification of what that script downloads and executes.
- The test suite covers the authorization policy only. There is no
  integration test that spins up Postgres and the API together and
  exercises real HTTP endpoints — rate limiting, the invitation flow, and
  database role separation were all verified by hand against a running
  stack, not by an automated test that would catch a future regression.

## Tech stack

Docker Compose · FastAPI · PostgreSQL · [Oso/Polar](https://www.osohq.com/)
for authorization · Nginx · Cloudflare Tunnel · Prometheus + Grafana ·
OWASP ZAP for scanning · [`uv`](https://docs.astral.sh/uv/) for Python
dependency management.

---

Setup instructions, running the stack locally, and troubleshooting live in
**[DEVELOPMENT.md](DEVELOPMENT.md)**.
