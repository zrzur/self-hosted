# The status page (status.zrzur.com)

Says whether Zrzur works right now, in seven languages. It runs on the voice server, apart from the
main one, so it is still there when the main server is not.

| File | What it is |
|---|---|
| `status.yml` | The nine checks (Gatus), once a minute, the way visitors go |
| `compose.status.yml` | The service `status`, 96 MB at most |
| `status.caddy` | `import status-page` inside the site block: the page, and two read-only answers of Gatus; all else is 404 or 405 |
| `site/` | The page: no build, nothing from outside |

- "Down" needs two failed checks in a row; no check for five minutes is shown as "unknown", never as fine.
- The chat check asks to resume a session that never was and waits for the refusal: no sign-in, nothing read or written.
- Set `data-since` in `site/index.html` to the day the checks began: "30 days" appears only after 30 days.
- The records are in the volume `status` and can be lost without harm.
