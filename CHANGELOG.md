# Changelog

All notable changes to Zrzur Self-hosted are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versions follow the Zrzur product scheme `YY.M.N` described in the [README](./README.md#releases-and-changelog); release notes are also on [GitHub Releases](https://github.com/zrzur/self-hosted/releases).

This repository holds the compose files and settings; the features themselves ship in [backend](https://github.com/zrzur/backend/blob/main/CHANGELOG.md) and [web](https://github.com/zrzur/web/blob/main/CHANGELOG.md).

## [Unreleased]

### Changed

- The repository's front page is shorter and its README says what is where: documents are in `docs/`, how to contribute and the security policy in `.github/`. Nothing you run has moved.

## [27.0.0] - 2026-12-19

### Changed

- Settings for the 27.0.0 images: the examples that pin a release name 27.0.0.
- The desktop app is now the native Zrzur app (github.com/zrzur/native): the README and the self-hosting guide link to it and show how to point it at your server (`--api` or `ZRZUR_API`).
- Production: zrzur.cc also forwards app places (`/server/...`, `/channel/...`, `/e/...`) to the web app, so every link Zrzur hands out can use the short domain; invites, `/b/` and `/p/` are unchanged. `scripts/check-edge.sh` checks the new rule.

## [26.5.0] - 2026-12-12

### Added

- Production: Zrzur Hooks is served at hooks.zrzur.com.
- CI: a failed stack run shows the start of the API log; the local stack test uses the example-secrets allowance.

### Changed

- Settings for the 26.5.0 images. The API now needs its own keys for encryption at rest: `generate_config.sh` makes them once (`REVOLT__CRYPTO__INDEX_KEY`, `REVOLT__CRYPTO__PEPPER`, `ZRZUR_CRYPTO_SEAL_KEY` in `secrets.env`, the sealing key written into `Revolt.toml`'s `[crypto]`) and never replaces them; it refuses to run when only some are there. **Back up `secrets.env`**: without these keys nobody can sign in. On an existing install, run `./generate_config.sh --overwrite <domain>` once to add them. Several new features stay off until you turn them on in `Revolt.toml`; see the [backend's 26.5.0 notes](https://github.com/zrzur/backend/blob/main/CHANGELOG.md).
- The README follows the layout of the other Zrzur repositories, and this changelog covers every release since 26.0.0.

### Security

- Caddy sends HSTS (`HSTS_MAX_AGE`, one year by default), `nosniff` and a referrer rule on every route, and never serves a dotfile such as `.env` or `.git` (`/.well-known/` stays). In production, the website and admin file servers hide dotfiles too.

## [26.4.0] - 2026-12-09

### Added

- A full self-hosting guide, [docs/self-hosting.md](docs/self-hosting.md): DNS, ports, captcha, email, updates, backups, security and troubleshooting.
- CI starts the whole stack from the public images and signs up, signs in, makes a server and sends a message, on every change.
- `generate_config.sh` takes its answers from `ZRZUR_BEHIND_PROXY` and `ZRZUR_VIDEO`, so it runs without questions.

### Fixed

- Link previews work in the quick start: the API reaches January inside the stack (`january = "http://january:14705"`), browsers keep the public `/january` path (`january_public`).
- `livekit.yml`, which holds the LiveKit secret, is readable by its owner only.
- The quick-start stack now starts with release images: `generate_config.sh` generates passwords for MongoDB, Valkey and RabbitMQ, which the server refuses to run without, and LiveKit gets the Valkey password.

### Changed

- The application images on ghcr.io/zrzur are public. The stack uses the latest release (`stable`) by default.

### Security

- Hardening of the quick-start web server and of the setup script, which now creates the files that hold secrets readable by their owner only.

## [26.3.3] - 2026-11-29

### Changed

- Voice servers are named by their city's airport code, for example `fra.voice.zrzur.com`. ([#14](https://github.com/zrzur/self-hosted/pull/14))
- Production configuration: the staff desk and its inbox rooms, and the Discover review desk. ([#13](https://github.com/zrzur/self-hosted/pull/13))

## [26.3.0] - 2026-11-25

### Changed

- Compose and settings for the 26.3.0 images. ([#11](https://github.com/zrzur/self-hosted/pull/11), [#12](https://github.com/zrzur/self-hosted/pull/12))
- Updated security policy, contributing guide and code of conduct. ([#6](https://github.com/zrzur/self-hosted/pull/6))
- Updated GitHub Actions. ([#5](https://github.com/zrzur/self-hosted/pull/5))

## [26.1.0-beta.3] - 2026-11-16

### Changed

- Product version 26.1.0-beta.3.

## [26.1.0-beta.2] - 2026-11-15

### Added

- Production configuration for the GIF key (`enter-gifbox.py`), the Steam Web API key, and the Twitch, GitHub and Battle.net keys for linked accounts.
- Channel webhooks are on in the production configuration.

### Changed

- LiveKit v1.13.10.
- Licence: AGPL-3.0-only, as upstream grants. Dependabot updates are grouped.
- zrzur.com: `/source` is the site's own page; GitHub Actions are pinned.

## [26.1.0-beta.1] - 2026-11-14

### Added

- developers.zrzur.com: the documentation site as a service and a host, and the API answers its origin.
- `zrzur.cc/b/<bot id>`: short links for bots.
- `ws.zrzur.com` as the short name of the gateway.

### Changed

- `app.zrzur.com/developers/docs` goes to the documentation site.
- `zrzur.cc` goes to the website; `www.zrzur.cc` answers.
- The web app is not indexed by search engines, except its front door.

### Fixed

- Link previews work in the quick start: the API reaches January inside the stack (`january = "http://january:14705"`), browsers keep the public `/january` path (`january_public`).
- `livekit.yml`, which holds the LiveKit secret, is readable by its owner only.
- The media proxy reaches January at `/proxy` again.
- The zrzur.com page policy allows Cloudflare Turnstile for the report form.
- The website answers a real 404 status with the prerendered page in the address's language.

### Security

- Security headers on every site, and a page policy for zrzur.com.
- Turnstile keys and the embed key are required; only the media proxy of January is public.

## [26.0.0] - 2026-11-08

First Zrzur release, derived from [stoatchat/self-hosted](https://github.com/stoatchat/self-hosted) (see [NOTICE](./NOTICE)).

### Added

- Compose stack, Caddy configuration and `generate_config.sh` for Zrzur.
- Production stack for the official servers: open sign-up with optional hCaptcha keys, a generated media proxy key, `events.zrzur.com` for the gateway, and the admin console on localhost only.
- Website caching: pages always checked, stable files for an hour, hashed files for a year.

[Unreleased]: https://github.com/zrzur/self-hosted/compare/v27.0.0...HEAD
[27.0.0]: https://github.com/zrzur/self-hosted/releases/tag/v27.0.0
[26.5.0]: https://github.com/zrzur/self-hosted/releases/tag/v26.5.0
[26.4.0]: https://github.com/zrzur/self-hosted/releases/tag/v26.4.0
[26.3.3]: https://github.com/zrzur/self-hosted/releases/tag/v26.3.3
[26.3.0]: https://github.com/zrzur/self-hosted/releases/tag/v26.3.0
[26.1.0-beta.3]: https://github.com/zrzur/self-hosted/releases/tag/v26.1.0-beta.3
[26.1.0-beta.2]: https://github.com/zrzur/self-hosted/releases/tag/v26.1.0-beta.2
[26.1.0-beta.1]: https://github.com/zrzur/self-hosted/releases/tag/v26.1.0-beta.1
[26.0.0]: https://github.com/zrzur/self-hosted/releases/tag/v26.0.0
