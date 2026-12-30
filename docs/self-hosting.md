# Self-hosting guide

This guide takes you from an empty server to your own running Zrzur, with sign-up, messages, files, voice and the web app. Every step here is also run by this repository's CI (the `stack` job in [`.github/workflows/ci.yml`](../.github/workflows/ci.yml)) on every change, from the same public images you will use.

- [What you need](#what-you-need)
- [1. Point your domain at the server](#1-point-your-domain-at-the-server)
- [2. Open the ports](#2-open-the-ports)
- [3. Create a captcha (Cloudflare Turnstile)](#3-create-a-captcha-cloudflare-turnstile)
- [4. Generate the configuration](#4-generate-the-configuration)
- [5. Start Zrzur](#5-start-zrzur)
- [6. Check that it works](#6-check-that-it-works)
- [Email](#email)
- [Optional settings](#optional-settings)
- [Behind another reverse proxy](#behind-another-reverse-proxy)
- [Updating](#updating)
- [Backups and restore](#backups-and-restore)
- [Security checklist](#security-checklist)
- [Troubleshooting](#troubleshooting)

## What you need

- A Linux server with Docker Engine and the Docker Compose plugin (`docker compose version` prints 2.x or newer), Git, Bash and OpenSSL.
- At least 2 CPU cores, 4 GB of memory and 20 GB of disk. Files people upload need more disk over time.
- A domain name, for example `chat.example.com`.
- A free Cloudflare account for the sign-up captcha (Turnstile). Your domain does not need to be on Cloudflare.

The images are public: `ghcr.io/zrzur/api`, `events`, `autumn`, `january`, `gifbox`, `crond`, `pushd`, `voice-ingress` and `web`. They are built by the CI of [zrzur/backend](https://github.com/zrzur/backend) and [zrzur/web](https://github.com/zrzur/web) from the public source, and nothing private is in them.

## 1. Point your domain at the server

Create a DNS `A` record (and `AAAA` for IPv6) for your domain with the server's public address. Caddy, the built-in reverse proxy, gets the TLS certificate from Let's Encrypt by itself once the name resolves to the server.

## 2. Open the ports

| Port | Protocol | Used for |
| --- | --- | --- |
| 80 | TCP | HTTP, certificate checks and the redirect to HTTPS |
| 443 | TCP | The app, the API, the WebSocket and files |
| 7881 | TCP | Voice and video (LiveKit, fallback over TCP) |
| 50000–50100 | UDP | Voice and video (LiveKit media) |

The databases (MongoDB, Valkey, RabbitMQ, MinIO) publish no ports. They are reachable only on the internal Docker network.

## 3. Create a captcha (Cloudflare Turnstile)

Zrzur protects sign-up with Cloudflare Turnstile and does not start without it.

1. In the Cloudflare dashboard, open **Turnstile** and **Add widget**.
2. Add your domain as the hostname. Mode: **Managed**.
3. Keep the **site key** (public) and the **secret key** (private) for the next step.

## 4. Generate the configuration

```bash
git clone https://github.com/zrzur/self-hosted.git
cd self-hosted
./generate_config.sh chat.example.com
```

The script asks for the Turnstile keys (the secret is typed hidden), whether Zrzur sits behind another reverse proxy, and whether to allow camera and screen sharing. Then it writes:

| File | What it holds |
| --- | --- |
| `secrets.env` | Every password and key, generated for this install: MongoDB, Valkey and RabbitMQ passwords, MinIO login, file encryption key, VAPID key pair for push, LiveKit key and secret, link preview keys and your Turnstile keys. Readable only by you (`chmod 600`). |
| `Revolt.toml` | The backend settings: your addresses, voice and video limits |
| `livekit.yml` | The voice server |
| `.env.web` | Your address for the proxy and the web app |
| `stoat.json` | The client discovery file served at `/.well-known/stoat` |

None of these files are committed (see `.gitignore`). **Back up `secrets.env` now**: without its file encryption key the uploaded files cannot be read, and without its database passwords you cannot reach your data.

To run the script without questions (in scripts or CI), set the answers first: `ZRZUR_BEHIND_PROXY=n ZRZUR_VIDEO=y`, and put the two Turnstile keys in `secrets.env` before the run:

```bash
(umask 077; : > secrets.env)
printf "REVOLT__API__SECURITY__CAPTCHA__TURNSTILE_SITEKEY='your-site-key'\n" >> secrets.env
printf "REVOLT__API__SECURITY__CAPTCHA__TURNSTILE_SECRET='your-secret-key'\n" >> secrets.env
ZRZUR_BEHIND_PROXY=n ZRZUR_VIDEO=y ./generate_config.sh chat.example.com < /dev/null
```

## 5. Start Zrzur

```bash
docker compose pull
docker compose up -d
docker compose ps
```

The first start takes a minute: MongoDB, Valkey and RabbitMQ start first, the services wait until they are healthy, and Caddy gets the certificate.

By default the images are the latest release (`stable`). To pin a release, add the tags to the `.env` file next to `compose.yml`, after running the script (it rewrites `.env` each run):

```bash
echo "ZRZUR_BACKEND_TAG=27.0.0" >> .env
echo "ZRZUR_WEB_TAG=27.0.0" >> .env
```

## 6. Check that it works

```bash
curl -fsS https://chat.example.com/api/         # JSON with your addresses
curl -fsS https://chat.example.com/.well-known/stoat
```

Open `https://chat.example.com`, create an account and sign in. Without email settings, new accounts are ready at once (no confirmation mail). Set up [Email](#email) before you open sign-up to other people.

The [desktop app](https://github.com/zrzur/native) can be pointed at your address (start it with `zrzur --api https://chat.example.com/api`, or set `ZRZUR_API`; the sign-in page then names your server), and bots built with [sdk-js](https://github.com/zrzur/sdk-js) take `https://chat.example.com/api` as their API address.

## Email

Email confirms new accounts and resets passwords. Add your mail server to `Revolt.toml`:

```toml
[api.smtp]
host = "smtp.example.com"
username = "noreply@example.com"
from_address = "Zrzur <noreply@example.com>"
port = 587
use_tls = true
```

Put the password in `secrets.env`, not in `Revolt.toml`:

```bash
printf "REVOLT__API__SMTP__PASSWORD='your-smtp-password'\n" >> secrets.env
docker compose up -d
```

Any setting of `Revolt.toml` can be set this way: `REVOLT__` followed by the section and key in capitals, joined by `__`.

## Optional settings

All settings, with their defaults and a comment on each, are in [`crates/core/config/Revolt.toml`](https://github.com/zrzur/backend/blob/main/crates/core/config/Revolt.toml) of the backend. Set only what you change, in your `Revolt.toml` (or as `REVOLT__…` in `secrets.env` for anything secret). Restart with `docker compose up -d`. The settings most self-hosters change:

| Setting | What it does |
| --- | --- |
| `[api.registration] invite_only = true` | Only people with an invite can sign up |
| `[api.security] tenor_key` | Tenor API key: turns on the GIF picker (set it as `REVOLT__API__SECURITY__TENOR_KEY`) |
| `[features] webhooks_enabled = true` | Allows webhooks |
| `[features.limits.*]` | Upload sizes, video resolution and other limits per kind of user |

`generate_config.sh` rewrites `Revolt.toml` when run with `--overwrite`. It keeps `secrets.env` and saves the old file as `Revolt.toml.old`, so copy your own settings back from there.

## Behind another reverse proxy

Answer **y** to the reverse proxy question. Caddy then listens on `127.0.0.1:8880` without TLS, and trusts `X-Forwarded-For` only from private addresses. Point your proxy at it, forward WebSocket upgrades for `/ws` and `/livekit`, and terminate TLS there. Change the port in `compose.override.yml` if needed. Voice media (UDP 50000–50100, TCP 7881) still goes straight to the server.

## Updating

```bash
git pull
docker compose pull
docker compose up -d
```

Read the [CHANGELOG](../CHANGELOG.md) and the [backend release notes](https://github.com/zrzur/backend/releases) first. Database migrations run by themselves when the API starts, so take a [backup](#backups-and-restore) before every update. To go back, set the previous release in `ZRZUR_BACKEND_TAG` / `ZRZUR_WEB_TAG` and restore the backup taken before the update.

## Backups and restore

What to keep:

- `secrets.env`. Without it the files cannot be decrypted. Store it apart from the data backups.
- The database:

  ```bash
  set -a; . ./secrets.env; set +a
  docker compose exec -T database mongodump --archive --gzip \
    -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin \
    > "zrzur-$(date +%F).archive.gz"
  ```

- Uploaded files: the `data/minio` folder.

Restore into a running stack:

```bash
set -a; . ./secrets.env; set +a
docker compose exec -T database mongorestore --archive --gzip --drop \
  -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin \
  < zrzur-2026-12-04.archive.gz
```

## Security checklist

- `secrets.env` is readable only by you, is never committed, and is backed up somewhere safe.
- Only ports 80, 443, 7881/TCP and 50000–50100/UDP are open.
- The Turnstile widget is your own, for your domain.
- Email is set up before sign-up is open to the public, or `invite_only = true`.
- The server's operating system and Docker get security updates.
- Report security problems in Zrzur's code as described in [SECURITY.md](../.github/SECURITY.md). Problems with your instance are yours to handle.

## Troubleshooting

See what a service says: `docker compose logs --tail=100 api` (or `events`, `autumn`, `caddy`, …). The API prints its whole configuration, secrets included, when it starts, so do not paste its log in public.

| Message or symptom | Cause and fix |
| --- | --- |
| `refusing to start: … still hold(s) an example value` | A setting still has the example value from the source code. Run `./generate_config.sh` (it fills in every generated value), or set your own value as the message says. |
| `refusing to start: api.security.captcha.turnstile_secret … must be set` | The Turnstile keys are missing in `secrets.env`. See [step 3](#3-create-a-captcha-cloudflare-turnstile). |
| `database.mongodb` or `database.redis` named in a refusal | The connection URL has no password. Use the `REVOLT__DATABASE__…` lines `generate_config.sh` writes. |
| MongoDB authentication fails after an earlier install | MongoDB creates its user only on an empty `data/db`. If `data/db` was created without a password, back it up and either start from an empty folder or create the user from `secrets.env` yourself. |
| The site has no certificate | DNS does not point at the server yet, or port 80/443 is closed. `docker compose logs caddy` says which. |
| Voice connects but nobody hears anything | UDP 50000–50100 or TCP 7881 is blocked by a firewall. |
| `pull access denied` for an image | Check the tag: `stable`, `beta`, a release such as `26.4.0`, or `sha-<commit>`. |

Questions are welcome on the [official server](https://zrzur.cc/zrzur). Bugs go to the issues of the repository they belong to.
