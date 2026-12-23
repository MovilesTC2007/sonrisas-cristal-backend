## Developer setup

This is the from-scratch guide: get the repo running on your machine,
access every service, run the tests, and fix the errors you'll most likely
hit. The [README](README.md) covers the "what is this and why"; this
covers the "how do I run it."

### 1. Prerequisites

| | Windows | macOS | Linux |
|---|---|---|---|
| Docker | [Docker Desktop](https://www.docker.com/products/docker-desktop/) with WSL2 backend | Docker Desktop | Docker Engine + the `docker compose` plugin (`docker compose version` should print v2.x) |
| Shell for the setup scripts | Git Bash (ships with [Git for Windows](https://git-scm.com/downloads/win)) or WSL2 - **not** PowerShell/cmd | Terminal (zsh/bash) | Terminal (bash/zsh) |
| `openssl` | Comes with Git Bash | Preinstalled | Preinstalled |

The setup scripts in `scripts/` are POSIX shell (`.sh`), and this repo's
`.gitattributes` forces them to LF line endings, so they run unmodified in
Git Bash or WSL2 - just not in a native PowerShell/cmd prompt. If you're on
Windows and don't already use WSL2 for Docker, this is a good excuse to set
it up; it's also what Docker Desktop recommends.

Verify everything's in place:

```bash
docker --version
docker compose version
openssl version
```

### 2. Clone and configure

```bash
git clone <this-repo-url>
cd sonrisas-cristal-backend
cp .env.example .env
```

Open `.env` and fill in real values. The defaults in `.env.example` work
for local dev as-is.

### 3. Password pepper secret

Postgres and the API read this as a Docker secret file, not an environment
variable (secret files don't show up in `docker inspect`; env vars do):

```bash
# Linux / macOS / Git Bash / WSL2
mkdir -p secrets
openssl rand -base64 32 | tr -d '\n' > secrets/password_pepper
```

```powershell
New-Item -ItemType Directory -Force -Path secrets | Out-Null
[Convert]::ToBase64String((New-Object System.Security.Cryptography.RNGCryptoServiceProvider).GetBytes(32)) |
  Set-Content -NoNewline secrets/password_pepper
```

### 4. Local TLS certificate

`nginx-tls` won't start without a cert at `nginx/certs/local_cert.pem` /
`local_key.pem`. These are generated **on the host**, not inside the
container - the container runs read-only as a non-root user, so it can
only ever read this file, never write it:

```bash
./scripts/generate-dev-cert.sh
```

One-time step; it skips regenerating if the files already exist (pass
`--force` to make a new one). It writes a self-signed cert for
`localhost`/`127.0.0.1` into `nginx/certs/` (already `.gitignore`d), world
readable so the containers' unprivileged users can read it - fine for a
throwaway local-only cert. The dev `cloudflared` trusts this exact file.

### 5. Run it

**Local dev** - API with hot reload from your local `api/` folder, DB and
API ports published to the host, self-signed TLS trusted end-to-end:

```bash
docker compose -f compose.yml -f compose.dev.yml up --build -d
```

Always pass **both** `-f` flags together. `compose.dev.yml` is an override
file, not a standalone one.
It also starts a temporary Cloudflare Tunnel, forced to HTTP/2 so it works on
networks that block outbound QUIC/UDP.

**Deployed service** - never uses `compose.dev.yml`. No bind-mounted code, no
published DB/API ports, and Nginx only on `127.0.0.1:8443`:

```bash
docker compose up --build -d --remove-orphans
```

Publish it with Tailscale Funnel (once; it keeps the setting):

```bash
sudo tailscale funnel --bg --https=443 https+insecure://127.0.0.1:8443
```

**Security scan** (OWASP ZAP against the running API, takes a few
minutes):

```bash
docker compose --profile security run --rm zap
```

Tear down:

```bash
docker compose down # stop and remove containers
docker compose down -v # also wipe the db/prometheus/grafana volumes
```

### 6. Accessing the services

| Service | URL | Notes |
|---|---|---|
| API docs (Swagger) | `https://localhost:8443/docs` | Self-signed cert - your browser will warn "not private"; click through (Advanced → Proceed). `curl` needs `-k`. |
| API docs, dev only | `http://localhost:${API_PORT}/docs` (default `8000`) | Only published with `compose.dev.yml`; talks straight to FastAPI, bypasses Nginx. |
| Cloudflare Tunnel | printed in its logs (command below) as `https://<random-words>.trycloudflare.com` | Only runs with `compose.dev.yml`. The URL is new every time the container restarts (it's a free "quick tunnel", not a named one) - always re-check the logs, don't bookmark it. |
| Grafana | `http://localhost:${GRAFANA_PORT}` (default `3000`) | Login is whatever you set `GRAFANA_ADMIN_USER`/`GRAFANA_ADMIN_PASSWORD` to in `.env`. |
| Prometheus | `http://localhost:${PROMETHEUS_PORT}` (default `9090`) | Raw metrics/targets UI. |
| Postgres | `localhost:${POSTGRES_PORT}` (default `5432`) | Only published with `compose.dev.yml`. |

To get the current tunnel URL:

```bash
docker compose -f compose.yml -f compose.dev.yml logs cloudflared | grep trycloudflare.com
```

### 7. Running tests and lint

The test/lint workflows run on the host (CI does this with `uv`, not
inside Docker), so you'll want [`uv`](https://docs.astral.sh/uv/) installed
locally - or run the same commands inside the already-running `api`
container:

```bash
# On the host with uv installed
cd api
uv sync --locked
uv run pytest -q
uvx ruff check .

# Or against the running dev container
docker compose exec api uv run pytest -q
```

The test suite (`api/tests/`) is 69 cases against the Oso authorization
policy directly - no database needed. There's no integration test that
spins up Postgres + the API together and hits real HTTP endpoints yet; see
the README's CI/CD section for the full list of known gaps.

### 8. Troubleshooting

**`open .../docker-compose.dev.yml: no such file or directory`**
The file is `compose.dev.yml`, not `docker-compose.dev.yml`.

**`service "api" has neither an image nor a build context specified`**
You ran `compose.dev.yml` by itself. It's an override file. Always pass both:
`-f compose.yml -f compose.dev.yml`.

**`services.nginx-tls.volumes[0]: target /etc/nginx/certs already mounted as tmpfs`**
Something is declaring both a `tmpfs` mount and a bind-mounted `volumes`
entry at `/etc/nginx/certs` across the merged compose files. Check you
haven't added a `tmpfs: /etc/nginx/certs:...` line to `compose.yml` - the
cert directory is supposed to be a real `:ro` bind mount, not tmpfs.

**`chmod: /etc/nginx/certs/local_cert.pem: Operation not permitted`**
Means something inside the container is still trying to write to
`/etc/nginx/certs`. With the setup in this repo, nothing should - certs are
generated on the host by `scripts/generate-dev-cert.sh` and mounted
read-only. If you see this, you're likely on an older checkout; pull
latest.

**`req: Can't open "/etc/nginx/certs/local_key.pem" for writing, Permission denied`**
Same root cause as above, from the older in-container cert generation
flow. Regenerate the cert with `scripts/generate-dev-cert.sh` on the host
instead.

**cloudflared: `quick tunnel provisioning failed with status 429`**
Rate-limited by `trycloudflare.com` from creating too many quick tunnels in
a short window (e.g. restarting the container repeatedly while debugging).
Wait a minute or two and try again - it's not a config problem.
