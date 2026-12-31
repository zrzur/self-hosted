# What Zrzur needs

## Machine

| | At least | Comfortable |
| --- | --- | --- |
| Memory | 1 GB for a few friends, with swap | 2 GB |
| Processor | x86-64 with AVX, 1 core | 2 cores |
| Disk | 10 GB | 20 GB, plus the files people upload |

The first start downloads about 1.4 GB of images, which take about 5 GB on the disk. MongoDB needs AVX; some cheap virtual servers hide it, and `./zrzur install` checks that on Linux.

The memory limits above are estimates from the measured numbers below. A machine of that size has not been tested, and neither has a group of real people over days.

## Memory, measured

`docker stats` at rest: release 27.0.0, one account, one message, nobody connected, 4 to 10 minutes after the start. One computer, Docker Desktop on Windows, 10 cores, 12 GB for Docker. Values in MB. Expect other numbers on other machines: several services keep some memory for every core, so a small server usually shows less.

@TABLE@

What the small size changes: MongoDB's cache is limited to 256 MB (it takes half of the machine's memory otherwise, once there is enough data), RabbitMQ runs with one scheduler and without its metrics page, the file storage and the API give memory back sooner, the web app runs without `npm` next to it, and the GIF service, which does nothing without a key, does not start. Nothing else is missing.

`./zrzur size full` is for a big community on a big machine.

Repeat it on yours: `docker stats --no-stream`, or the sum in `./zrzur status`.

## What each service is for

| Service | For | Can it be left out? |
| --- | --- | --- |
| `database` (MongoDB) | Accounts, servers, messages | No |
| `redis` (Valkey) | Who is online, live events, limits; also used by the voice server | No |
| `rabbit` (RabbitMQ) | Read states, push, voice events. The API does not start without it. | No |
| `minio` (S3 storage), `createbuckets` | Uploaded files | No |
| `api`, `events` | The server itself, and live events | No |
| `autumn` | Uploads and pictures | No |
| `crond` | Read states, expired invites and sessions, event starts, clean-up | No |
| `web`, `caddy` | The app; HTTPS and the way to every service | No |
| `january` | Link previews | It takes 5 MB, so it stays |
| `pushd` | Notifications while the app is closed | It takes 4 MB, so it stays |
| `livekit`, `voice-ingress` | Voice, video and screen sharing | They take 20 MB, so they stay |
| `gifbox` | GIFs, with a Tenor key | Off until `./zrzur gifs on` |

## Systems

| System | State |
| --- | --- |
| Linux, x86-64 | What it is made for. CI installs it there on every change. |
| Windows with Docker Desktop, in Git Bash | Tested: install, use, backup, restore, update, rollback. Data is kept in Docker volumes, because MongoDB cannot use a folder shared from Windows. |
| macOS with Docker Desktop | Prepared, not tested. On Apple silicon Docker emulates x86-64 for Zrzur's images. |
| ARM: Raspberry Pi, ARM servers | Not yet. MongoDB, Valkey, RabbitMQ, the storage, Caddy and LiveKit exist for ARM, Zrzur's own nine images do not. The installer looks for them, so it will work once they are published. MongoDB then needs ARMv8.2: a Raspberry Pi 5, not a Pi 4. |
