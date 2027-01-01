# Self-hosting guide

From an empty machine to your own running Zrzur. The short version is one command:

```bash
curl -fsSL https://raw.githubusercontent.com/zrzur/self-hosted/main/install.sh | bash
```

It puts this repository into `~/zrzur` and runs `./zrzur install` there. You can also do both yourself:

```bash
git clone https://github.com/zrzur/self-hosted.git ~/zrzur
cd ~/zrzur
./zrzur install
```

- [What you need](#what-you-need)
- [Only this computer](#only-this-computer)
- [On the internet, with a domain](#on-the-internet-with-a-domain)
- [On your own network](#on-your-own-network)
- [The owner, and who can sign up](#the-owner-and-who-can-sign-up)
- [Email](#email)
- [Optional settings](#optional-settings)
- [Behind another reverse proxy](#behind-another-reverse-proxy)
- [Voice and the relay](#voice-and-the-relay)
- [Updating](#updating)
- [Backups and restore](#backups-and-restore)
- [An installation made with generate_config.sh](#an-installation-made-with-generate_configsh)
- [Without ./zrzur](#without-zrzur)
- [Security checklist](#security-checklist)
- [Troubleshooting](#troubleshooting)

## What you need

- Linux with [Docker Engine](https://docs.docker.com/engine/install/) and the Compose plugin 2.24.4 or newer, or Windows and macOS with [Docker Desktop](https://docs.docker.com/desktop/). On Windows, run the commands in Git Bash or in WSL.
- Git, curl and OpenSSL. Most systems have them.
- An x86-64 processor (Intel or AMD) with AVX, 1 GB of memory at least and 2 GB to be comfortable, and 10 GB of disk plus the files people upload. More in [requirements.md](./requirements.md).
- For friends on the internet: a domain name. A free Cloudflare account for the sign-up captcha only if everybody may create an account.

`./zrzur install` checks all of this first and says what is missing.

## Only this computer

Answer **1**, or run `./zrzur install --local`. No domain, no captcha, no certificate. It takes free ports by itself and prints the address, for example `http://localhost:8080`. Nobody else can reach it, voice included. Good for trying Zrzur, and you can move the same server to a domain later with `./zrzur install --domain chat.example.com`: accounts, messages and files stay.

## On the internet, with a domain

**1. The domain.** Where you bought it, add a DNS record: type `A`, the name (for example `chat`), the public address of your server. With IPv6, add an `AAAA` record too.

**2. The ports.** Open them in the firewall of your provider, and forward them if the machine is behind a router at home:

| Port | Protocol | Used for |
| --- | --- | --- |
| 80 | TCP | The certificate, and the redirect to HTTPS |
| 443 | TCP | The app, the API, live events and files |
| 7881 | TCP | Voice and video, when UDP does not get through |
| 7882 | UDP | Voice and video |
| 3478 | UDP | Only with the [relay](#voice-and-the-relay) |

The databases have no ports outside Docker. Docker opens its ports past `ufw`, so `ufw` neither blocks nor needs them; the firewall that matters is the one of your provider or router.

**3. The captcha, only for open sign-up.** A new server starts closed: people need a code from you (`./zrzur invite`), so no captcha is needed and you can go on with step 4. With `./zrzur signup open` everybody can create an account, and then Zrzur does not start on a public address without a captcha. It is free, and your domain does not have to be at Cloudflare:

1. In the Cloudflare dashboard, open **Turnstile** and choose **Add widget**.
2. Any name; your domain as the hostname; mode **Managed**.
3. Keep the two keys it shows for the next step.

**4. Install.** Answer **3**, or run `./zrzur install --domain chat.example.com`. It checks that the domain points to this machine, makes every key itself and starts. Caddy gets the certificate from Let's Encrypt and renews it.

To check the domain it asks Cloudflare's `1.1.1.1` two things: which public address this machine has, and which address the domain has.

Without questions, for scripts:

```bash
./zrzur install --domain chat.example.com --yes
```

## On your own network

For a LAN or a VPN, without the internet. Answer **2**, or run `./zrzur install --network zrzur.test`. The name must end in `.test`: that is the only kind of name, besides `localhost`, for which the server runs with open sign-up and no captcha.

Two things are less comfortable than with a domain:

- Every device must know the name. Add it in your router (often "local DNS" or "host names"), or put a line such as `192.168.1.20 zrzur.test` into the hosts file of each computer. Phones have no hosts file, so they need the router.
- There is no public certificate for such a name, so your server signs its own and browsers warn once. To stop the warning, add its root certificate to the devices: `docker compose cp caddy:/data/caddy/pki/authorities/local/root.crt .` The browser needs HTTPS for the microphone, so plain HTTP is no way around it.

With a domain you own, the first way is simpler, even at home.

## The owner, and who can sign up

Open the address and create your account. On a server that others can reach, sign-up is closed from the start: the installer shows a code for your own account, and `./zrzur invite` makes one for each friend. `./zrzur signup open` lets in everybody who has the address, and `./zrzur signup closed` ends that.

The owner has the admin page at `/admin`. That account needs two-factor sign-in, so switch on the authenticator app in **Settings › Account**. The installer waits for it and makes the first account the owner; later, `./zrzur owner` does the same, or `./zrzur owner NAME` for another account.

You need no owner to chat. Whoever makes a server inside Zrzur runs it.

The [desktop app](https://github.com/zrzur/native) (27.1.0 and newer) asks for your server on its sign-in page: press **Change** and type the address, for example `chat.example.com`. It can also be started with the address: `zrzur --api https://chat.example.com/api`, or with the variable `ZRZUR_API`. Phones use the browser.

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
./zrzur start
```

Any setting of `Revolt.toml` can be set this way: `REVOLT__` followed by the section and key in capitals, joined by `__`.

## Optional settings

All settings, with their defaults and a comment on each, are in [`crates/core/config/Revolt.toml`](https://github.com/zrzur/backend/blob/main/crates/core/config/Revolt.toml) of the backend. Set only what you change, in your `Revolt.toml` (or as `REVOLT__…` in `secrets.env` for anything secret). After a change in `secrets.env`, `./zrzur start` is enough; after a change in `Revolt.toml`, run `docker compose restart`.

What is finished is on in a new installation, as on zrzur.com: webhooks, forwarding, polls, events, reminders, encrypted direct messages and calls, spam folders. Plugins, voice clips and recorded rooms are off because they are not finished. The settings most self-hosters change:

| Setting | What it does |
| --- | --- |
| `[api.registration] invite_only` | Only people with a code can sign up; `./zrzur signup` sets it |
| `[api.security] tenor_key` | Tenor API key for the GIF picker: set it as `REVOLT__API__SECURITY__TENOR_KEY` in `secrets.env`, then `./zrzur gifs on` |
| `[features]` | One line for each function: `false` switches it off |
| `[features.limits.*]` | Upload sizes, video resolution and other limits per kind of user |

Your own changes to the containers belong in `compose.override.yml`, which nothing here overwrites. A new address (`./zrzur install --domain ...`) writes `Revolt.toml` again and keeps the old one as `Revolt.toml.old`; copy your own settings back from there.

## Behind another reverse proxy

When ports 80 and 443 already belong to nginx, Traefik, a tunnel or another Caddy: `./zrzur install --domain chat.example.com --behind-proxy`. Zrzur then listens on `127.0.0.1:8880` without TLS (or `--port N`), and trusts `X-Forwarded-For` only from private addresses. Your proxy does HTTPS, sends the whole domain there, keeps the `Host` header and passes WebSockets on, for `/ws` and `/livekit`. In nginx:

```nginx
location / {
    proxy_pass http://127.0.0.1:8880;
    proxy_http_version 1.1;
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-For $remote_addr;
    proxy_set_header Upgrade $http_upgrade;
    proxy_set_header Connection "upgrade";
    proxy_read_timeout 1h;
    client_max_body_size 100m;
}
```

Voice still goes straight to the machine: TCP 7881 and UDP 7882.

## Voice and the relay

Voice uses one UDP port, 7882. When UDP does not get through, the call goes over TCP 7881. Installations from before `./zrzur` keep their range, UDP 50000-50100.

`./zrzur relay on` adds a relay (TURN, part of LiveKit) on UDP 3478, a port that some office and school networks allow when they block others. Open it in the firewall too. It does not help where only port 443 is allowed: that needs a second address for the relay, which this setup does not do. `./zrzur relay off` removes it.

## Updating

```bash
./zrzur update
```

It makes a backup, gets the new version of this folder and of the images, starts it and waits until it answers. The database changes itself when the API starts. What is new: [CHANGELOG](../CHANGELOG.md) and the [releases](https://github.com/zrzur/backend/releases).

If something is wrong with the new version, `./zrzur rollback` brings back the version and the data from before the update. What was written in between is lost, so do not wait for days.

`./zrzur update 27.0.0` goes to one version and stays there. When the app has another number than the server, name both: `./zrzur update 27.0.2 27.0.3`. `./zrzur update stable` follows the newest again.

## Backups and restore

```bash
./zrzur backup             # one file in backups/
./zrzur backup --keep 14   # and delete all but the newest 14
./zrzur restore backups/zrzur-20261231-040000.tar
```

The file holds the database, the uploaded files, the configuration and the keys. Without the keys nobody could sign in and no file could be read, so they belong together. It also means that the file opens everything: keep it private and keep a copy on another machine. Zrzur keeps running during a backup.

`restore` checks the file first, saves what is there now into another backup, and then replaces it. On a new machine, get this repository and run `./zrzur restore FILE`; no install is needed before. If the new machine has another address, change the DNS record, or run `./zrzur install --domain NEW` afterwards.

Every night at four (`crontab -e`):

```cron
0 4 * * * cd ~/zrzur && ./zrzur backup --keep 14
```

Not in the backup: the certificates, which Caddy gets again, and what only lives for minutes, such as who is online.

## An installation made with generate_config.sh

It keeps working as it is; `git pull` and `docker compose up -d` update it as before, and its voice ports stay the same. These commands work on it right away: `status`, `doctor`, `logs`, `backup`, `restore`, `update`, `rollback`, `owner`, `invite`, `signup`, `start`, `stop`.

`./zrzur install --domain YOUR-DOMAIN` takes it over completely, with the small size, the relay and the other switches. Accounts, messages and keys stay. Sign-up is closed then, unless you had set `invite_only` yourself.

## Without ./zrzur

`./zrzur` only writes files and runs `docker compose`; everything can be done by hand.

```bash
ZRZUR_BEHIND_PROXY=n ZRZUR_VIDEO=y ./generate_config.sh chat.example.com
docker compose up -d
```

| File | What it holds |
| --- | --- |
| `secrets.env` | Every password and key, made for this installation. Readable only by you. |
| `Revolt.toml` | The settings of the backend, and the key that seals e-mail addresses. The services read it, so on a machine that others use, keep the whole folder private: `chmod 700 ~/zrzur`. |
| `livekit.yml` | The voice server |
| `.env` | Which compose files, ports and versions are used |
| `.env.web`, `stoat.json` | Your address for the proxy and the apps |
| `compose.generated.yml` | Ports, written by `./zrzur` |
| `compose.override.yml` | Yours |

None of them is in Git.

## Security checklist

- `secrets.env` is readable only by you, is never committed, and is backed up somewhere safe.
- Only ports 80, 443 and 7881 (TCP) and 7882 (UDP) are open, and 3478 (UDP) with the relay.
- Sign-up is closed, or you know that it is open. `./zrzur doctor` says which.
- The Turnstile widget is your own, for your domain.
- Email is set up before sign-up is open to the public.
- The server's operating system and Docker get security updates.
- Report security problems in Zrzur's code as described in [SECURITY.md](../.github/SECURITY.md). Problems with your instance are yours to handle.

## Troubleshooting

Start with `./zrzur doctor`: it looks at the machine, the configuration, every service, DNS, the certificate and the voice port, and says what to do. `./zrzur logs api` (or `events`, `autumn`, `caddy`, ...) shows what a service says. Before you paste a log in public, look through it for addresses and names.

| Message or symptom | Cause and fix |
| --- | --- |
| `refusing to start: … still hold(s) an example value` | A setting still has the example value from the source code. Run `./zrzur install` (it fills in every generated value), or set your own value as the message says. |
| `refusing to start: api.security.captcha.turnstile_secret … must be set` | Sign-up is open and the Turnstile keys are missing in `secrets.env`. Close it (`./zrzur signup closed`), or see [the captcha](#on-the-internet-with-a-domain). |
| `database.mongodb` or `database.redis` named in a refusal | The connection URL has no password. Use the `REVOLT__DATABASE__…` lines `generate_config.sh` writes. |
| MongoDB authentication fails after an earlier install | MongoDB creates its user only on an empty `data/db`. If `data/db` was created without a password, back it up and either start from an empty folder or create the user from `secrets.env` yourself. |
| The site has no certificate | DNS does not point at the server yet, or port 80/443 is closed. `./zrzur doctor` says which. |
| Voice connects but nobody hears anything | UDP 7882 (older installations: 50000-50100) and TCP 7881 are blocked by a firewall. |
| MongoDB stops at once, `Illegal instruction` | The processor has no AVX. On a virtual server, set the CPU type to "host". |
| `all predefined address pools have been fully subnetted` | Docker has no free network left. `ZRZUR_SUBNET=10.213.80.0/24 ./zrzur install --domain ...` gives Zrzur its own. |
| `pull access denied` for an image | Check the tag: `stable`, `beta`, a release such as `26.4.0`, or `sha-<commit>`. |

Questions are welcome on the [official server](https://zrzur.cc/zrzur). Bugs go to the issues of the repository they belong to.
