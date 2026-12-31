<!-- zrzur-publication -->
<p align="center">
  <a href="https://zrzur.com"><img src="https://zrzur.com/brand/favicon.svg" alt="Zrzur" width="96"></a>
</p>

<h1 align="center">Zrzur Self-hosted</h1>

<p align="center">Your own chat server for friends. One command, your machine.</p>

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

Group chat for friends and communities, on a machine that belongs to you: servers with text and voice channels, roles, screen sharing, files, polls, events and bots, in the browser and as a desktop app. Accounts, messages and files stay with you.

```bash
curl -fsSL https://raw.githubusercontent.com/zrzur/self-hosted/main/install.sh | bash
```

It needs Docker and Git. It asks who should reach your server, makes every password and key, starts everything and tells you the address to open. The first account can become the owner. Run it again at any time: it checks, repairs and loses nothing.

<!-- One picture of a server in use goes here: docs/images/server.png -->

## What you should know first

- **Try it on your own computer first.** That needs no domain and no other account, only the command above and the answer 1.
- **For friends on the internet** you need a domain, an x86-64 server with about 2 GB of memory, and today also a free Cloudflare account for the sign-up captcha: the server refuses to start on a public address without it. Your domain does not have to be at Cloudflare.
- **No Raspberry Pi yet.** Everything Zrzur builds on exists for ARM, but Zrzur's own images are built for x86-64 only.
- **It is not the smallest.** Zrzur is made of 14 services with a real database and takes about 450 MB at rest. Servers made as one program with SQLite say they need around 100 MB.
- **Phones** use the browser. The desktop app connects to your server when you start it with your address (`zrzur --api https://chat.example.com/api`); there is no field for it on the sign-in page yet.
- Zrzur is a young project made by volunteers. There is no company behind it that repairs your server at night, so make backups.

## Numbers

Measured on one computer (Docker Desktop, 10 cores, server 27.0.2, app 27.0.3), five minutes after the start, with one account and nobody connected. How, and every service: [docs/requirements.md](./docs/requirements.md).

| | Before | Now, small size | Now, full size |
| --- | --- | --- | --- |
| Memory of all programs at rest | 485 MB | 445 MB | 463 MB |
| Ports to open for voice | 102 | 2 | 2 |
| Steps from nothing to the sign-up page, own computer | did not start | 1 command, 1 question | the same |

At rest the difference is small. The small size is there to keep the database of a busy server from taking half of the memory; that growth has not been measured yet. New installations use it and it has the same features; `./zrzur size full` removes the limits.

## Everyday commands

Run them in the folder of your server (`~/zrzur`).

| Command | What it does |
| --- | --- |
| `./zrzur status` | Address, version, what runs, memory, last backup |
| `./zrzur doctor` | Looks for problems and says how to fix each one |
| `./zrzur update` | Makes a backup, then gets the newest version |
| `./zrzur rollback` | Back to the version and the data before the update |
| `./zrzur backup` | Saves everything into one file |
| `./zrzur restore FILE` | Puts it back, here or on a new machine |
| `./zrzur logs api` | What a service says |
| `./zrzur invite` | A code for one new account while sign-up is closed |
| `./zrzur stop`, `start` | Stops and starts everything |
| `./zrzur uninstall` | Removes the containers and keeps your data |

`./zrzur help` lists the rest.

## Backups

`./zrzur backup` writes one file into `backups/` with the database, the uploaded files, the configuration and the keys. Whoever has it can read everything, so keep it private, and keep a copy on another machine. On a new machine, `./zrzur restore FILE` is all it takes. Every night at four, keeping two weeks:

```cron
0 4 * * * cd ~/zrzur && ./zrzur backup --keep 14
```

## Moving from Discord

1. In Discord, open **Server Settings › Server Templates**, make a template and copy its link.
2. In Zrzur, make a server and choose to copy your channels and roles from Discord. Paste the link.
3. Create a code for each friend with `./zrzur invite` and send it with your address.

Channels, categories and roles come over. Messages, members and bots do not: Discord's templates do not contain them.

## More

- [docs/self-hosting.md](./docs/self-hosting.md): the full guide with domain, ports, captcha, email, your own reverse proxy, your own network, relay, updates, security and troubleshooting
- [docs/requirements.md](./docs/requirements.md): memory, processors, systems and what each service is for
- Bots made with [sdk-js](https://github.com/zrzur/sdk-js) take your API address as an option.
- The images (`ghcr.io/zrzur/*`) are public and built from the public source of [backend](https://github.com/zrzur/backend) and [web](https://github.com/zrzur/web). CI starts this whole stack on every change, signs up, makes a server and sends a message.

## What is where

| Folder or file | What it is |
| --- | --- |
| [`install.sh`](./install.sh) | What the one command runs: gets this repository and starts `./zrzur install` |
| [`zrzur`](./zrzur) | Every command for your server |
| [`compose.yml`](./compose.yml) | The whole stack |
| [`compose.small.yml`](./compose.small.yml), [`compose.volumes.yml`](./compose.volumes.yml), [`compose.relay.yml`](./compose.relay.yml) | The small size, storage for Windows and macOS, and the relay; `./zrzur` adds them |
| [`compose.local.yml`](./compose.local.yml) | The data services only |
| [`Caddyfile`](./Caddyfile) | Reverse proxy |
| [`generate_config.sh`](./generate_config.sh) | Creates the configuration and the keys (`./zrzur install` runs it) |
| [`secrets.env.example`](./secrets.env.example) | The names of the secrets, with no values |
| [`docs/`](./docs) | The [full self-hosting guide](./docs/self-hosting.md), licences, changes and releases |
| [`migrations/`](./migrations) | Steps for updating an old database |
| [`production/`](./production) | The stack of the official zrzur.com servers ([README](./production/README.md)) |
| [`scripts/`](./scripts) | Checks of the proxy rules, of a running server and of published files |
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
