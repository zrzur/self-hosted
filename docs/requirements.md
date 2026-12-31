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

At rest: server 27.0.2 and app 27.0.3, one or two accounts, a few messages, nobody connected, five minutes after the start. One computer, Docker Desktop on Windows, 10 cores, 12 GB for Docker. Values in MB. "Before" is this repository before `./zrzur`. One measurement each, so differences of a few MB mean nothing.

| Service | Before | Small | Full |
| --- | --- | --- | --- |
| `api` | 76 | 79 | 80 |
| `autumn` | 6 | 9 | 9 |
| `caddy` | 12 | 11 | 11 |
| `crond` | 12 | 12 | 12 |
| `database` | 102 | 125 | 99 |
| `events` | 4 | 4 | 4 |
| `gifbox` | 5 | off | 5 |
| `january` | 5 | 5 | 5 |
| `livekit` | 16 | 16 | 16 |
| `minio` | 74 | 63 | 81 |
| `pushd` | 4 | 4 | 4 |
| `rabbit` | 95 | 76 | 88 |
| `redis` | 6 | 6 | 6 |
| `voice-ingress` | 5 | 5 | 5 |
| `web` | 61 | 30 | 38 |
| **All** | **486** | **444** | **463** |

This is the memory that the programs themselves hold (`anon` and `kernel` in the control group of each container, and what was swapped out). `docker stats`, and the sum in `./zrzur status`, also count files that Linux keeps in memory while there is room for them: the same servers showed between 490 and 820 MB there, a different number each time.

What the small size changes is mostly how far memory can grow, not where it starts: MongoDB's cache is limited to 256 MB (it takes half of the machine's memory otherwise, once there is enough data), RabbitMQ runs with one scheduler and without its metrics page, the file storage and the API give memory back sooner, the web app runs without `npm` next to it, and the GIF service, which does nothing without a key, does not start. Nothing else is missing.

`./zrzur size full` is for a big community on a big machine.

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
