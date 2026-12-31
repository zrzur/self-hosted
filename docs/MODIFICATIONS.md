# Modifications

This file records the changes Zrzur made to the upstream software, as required by
section 5(a) of the GNU Affero General Public License. Upstream: stoatchat/self-hosted at
`9af5e9063a8d1311477b7d2f24f5764ffe3e1cd1` (2026-10-06). Latest summary: 2026-11-07.

Size of the change against that commit, before publication cleaning: 43 files changed, 1578 insertions(+), 673 deletions(-).

- Images, hosts and defaults changed to Zrzur; upstream images removed; versions pinned.
- Added `compose.local.yml`, `production/` deployment scripts and edge checks.
- 2026-12-31: one-command installer (`install.sh`, `zrzur`), the small size, the relay, storage in
  Docker volumes, lighter health checks, one voice port for new installations.

Individual files generally carry no upstream header, so this file is the record of changes.
Git history was not carried over; this repository starts with a single initial commit.
