<!-- zrzur-publication -->
<p align="center">
  <a href="https://zrzur.com"><img src="https://zrzur.com/brand/favicon.svg" alt="Zrzur" width="96"></a>
</p>

<h1 align="center">Zrzur Self-hosted</h1>

<p align="center">Run your own Zrzur server with Docker Compose.</p>

<p align="center">
  <a href="https://github.com/zrzur/self-hosted/releases/latest"><img src="https://img.shields.io/github/v/release/zrzur/self-hosted?label=release" alt="Latest release"></a>
  <a href="./LICENSE"><img src="https://img.shields.io/github/license/zrzur/self-hosted" alt="License: AGPL-3.0"></a>
  <a href="https://github.com/zrzur/self-hosted/actions/workflows/ci.yml"><img src="https://github.com/zrzur/self-hosted/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <a href="https://github.com/zrzur/self-hosted/actions/workflows/source-check.yml"><img src="https://github.com/zrzur/self-hosted/actions/workflows/source-check.yml/badge.svg?branch=main" alt="Source integrity"></a>
</p>

<p align="center">
  <a href="https://zrzur.com">Website</a> ·
  <a href="https://app.zrzur.com">Open the app</a> ·
  <a href="https://developers.zrzur.com">Developers</a> ·
  <a href="https://github.com/zrzur/self-hosted/releases">Every release</a> ·
  <a href="https://zrzur.cc/zrzur">Official server</a> ·
  <a href="https://github.com/zrzur">All projects</a>
</p>

## What is this

Everything needed to run your own [Zrzur](https://zrzur.com) instance with Docker Compose: the services of the [backend](https://github.com/zrzur/backend), the [web app](https://github.com/zrzur/web), storage, the reverse proxy and LiveKit for voice. The [desktop app](https://github.com/zrzur/native) can be pointed at your API address (`zrzur --api https://chat.example.com/api` or the `ZRZUR_API` variable), and bots built with [sdk-js](https://github.com/zrzur/sdk-js) take your API address as an option.

## Features

- One `compose.yml` for the whole stack: API, events, files, link previews, GIFs, push, cleanup, voice and the web app
- MongoDB, Valkey (Redis), RabbitMQ and MinIO as data services
- Caddy as the reverse proxy, with TLS for your domain
- LiveKit for voice and video
- `generate_config.sh` creates the configuration and every key for your domain
- `compose.local.yml` for the data services only, for local development
- `production/` holds the files of the official zrzur.com servers, as a reference

## Getting started

Needs Git, Bash and Docker.

```bash
git clone https://github.com/zrzur/self-hosted.git
cd self-hosted
./generate_config.sh your.domain
docker compose config --quiet
docker compose up -d
```

**Full guide:** [docs/self-hosting.md](./docs/self-hosting.md) covers DNS, ports, the captcha, email, updates, backups, security and troubleshooting.

The application images (`ghcr.io/zrzur/*`) are public and built from the public source of [zrzur/backend](https://github.com/zrzur/backend) and [zrzur/web](https://github.com/zrzur/web). By default the stack runs the latest release (`stable`); pin one with `ZRZUR_BACKEND_TAG` and `ZRZUR_WEB_TAG`. CI starts this whole stack on every change and signs up, signs in, makes a server and sends a message.

The data services alone, for local development:

```bash
docker compose -f compose.yml -f compose.local.yml up -d
```

### Before anyone else can reach the server

- `./generate_config.sh` creates every password and key in `secrets.env`: MongoDB, Valkey and RabbitMQ passwords, the MinIO login, the file encryption key, the VAPID key pair, the LiveKit key and secret and the link preview keys. **Keep that file private and back it up.**
- Sign-up needs your own Cloudflare Turnstile keys; the script asks for them.
- The databases publish no ports and stay on the internal Docker network.
- Set your real domain and TLS yourself. The localhost values are for local testing only.

## Configuration

`./generate_config.sh your.domain` writes the configuration next to `compose.yml`:

| File | What it holds |
| --- | --- |
| `Revolt.toml` | The backend's settings: hosts, database, storage, mail, voice and features. The full list of settings and their defaults is in [`crates/core/config/Revolt.toml`](https://github.com/zrzur/backend/blob/main/crates/core/config/Revolt.toml) of the backend. |
| `livekit.yml` | The LiveKit voice server |
| `.env.web` | The host name for the proxy and the web app's addresses |
| `secrets.env` | The generated keys. Start from [`secrets.env.example`](./secrets.env.example) to bring your own. |

Run it again with `--overwrite` to replace the configuration: it keeps the keys in `secrets.env`, renames the old files to `*.old`, and refuses when `secrets.env` is missing, so stored files stay readable. Pin the image versions with `ZRZUR_BACKEND_TAG` and `ZRZUR_WEB_TAG`.

## What is where

| Folder or file | What it is |
| --- | --- |
| [`compose.yml`](./compose.yml) | The whole stack |
| [`compose.local.yml`](./compose.local.yml) | The data services only |
| [`Caddyfile`](./Caddyfile) | Reverse proxy |
| [`generate_config.sh`](./generate_config.sh) | Creates the configuration and the keys |
| [`secrets.env.example`](./secrets.env.example) | The names of the secrets, with no values |
| [`docs/`](./docs) | The [full self-hosting guide](./docs/self-hosting.md), licences, changes and releases |
| [`migrations/`](./migrations) | Steps for updating an old database |
| [`production/`](./production) | The stack of the official zrzur.com servers ([README](./production/README.md)) |
| [`scripts/`](./scripts) | Checks of the proxy rules and of published files |
| [`.github/`](./.github) | Checks that run on GitHub, how to contribute, and how to report a security problem |
| [`RELEASE.json`](./RELEASE.json) | The version of this source |
| [`PUBLIC_SOURCE_MANIFEST.json`](./PUBLIC_SOURCE_MANIFEST.json) | The list of reviewed files; `scripts/publication_guard.py` checks it |
| [`CHANGELOG.md`](./CHANGELOG.md) | What changed in every version |
| [`LICENSE`](./LICENSE), [`NOTICE`](./NOTICE) | The licence, and where the code comes from |

## What belongs in Git

Only templates and reviewed source. Keep the real server configuration, credentials, databases, backups and logs outside the checkout. Do not run inherited upstream application images as a Zrzur server. More: [PUBLICATION_POLICY.md](./docs/PUBLICATION_POLICY.md).

## Releases and changelog

- What changed: [CHANGELOG.md](./CHANGELOG.md). Release notes: [GitHub Releases](https://github.com/zrzur/self-hosted/releases).
- Zrzur products share one version in the form **YY.M.N**: the year (`26` is 2026), the release line within that year, and the release in that line. For example `26.4.0`. Pre-releases add `-beta.N`. Tags are `v` plus the version, such as `v26.4.0`.
- The current version is in [`RELEASE.json`](./RELEASE.json). [ZRZUR_RELEASE.md](./docs/ZRZUR_RELEASE.md) lists the components of the release and its known limits.
- `main` is the released version; `beta` is what comes next.

## Contributing

Read [CONTRIBUTING.md](./.github/CONTRIBUTING.md) first. Open pull requests into `beta`, keep changes focused and keep the attribution. This project follows the [Code of Conduct](https://github.com/zrzur/.github/blob/main/CODE_OF_CONDUCT.md).

## Security

Do not open a public issue for a security problem. Follow [SECURITY.md](./.github/SECURITY.md). Problems in an instance run by someone else go to whoever runs it.

## License

Zrzur is an independent chat platform based on the open-source Stoat software (formerly Revolt), licensed under the AGPL, version 3 only (the upstream code grants no later versions). Zrzur is not affiliated with Stoat, stoat.chat or Revolt Platforms Ltd. Please do not report Zrzur issues to the Stoat team.

- Licence: AGPL-3.0-only, see [LICENSE](./LICENSE).
- Upstream: [stoatchat/self-hosted](https://github.com/stoatchat/self-hosted).
- Notices and changes: [NOTICE](./NOTICE), [MODIFICATIONS.md](./docs/MODIFICATIONS.md), [THIRD-PARTY-LICENSES.md](./docs/THIRD-PARTY-LICENSES.md).

## Links

- Website: https://zrzur.com
- Web app: https://app.zrzur.com
- Developers: https://developers.zrzur.com
- Official server: https://zrzur.cc/zrzur
- Other repositories: [backend](https://github.com/zrzur/backend) · [web](https://github.com/zrzur/web) · [desktop](https://github.com/zrzur/native) · [mobile](https://github.com/zrzur/mobile) · [voice](https://github.com/zrzur/voice) · [sdk-js](https://github.com/zrzur/sdk-js) · [website](https://github.com/zrzur/website)
