"use strict";
(() => {
  const WORDS = window.WORDS, $ = (id) => document.getElementById(id);
  const ORDER = Object.keys(WORDS.en.s), HOUR = 60, STALE = 5 * 60_000;
  // "30 days" is said only when there are 30 days of checks (data-since: the day they began)
  const MONTH = Date.now() - Date.parse(document.body.dataset.since) > 30 * 86_400_000;
  const pick = () => {
    let saved = null;
    try { saved = localStorage.getItem("lang"); } catch {}
    const asked = [new URLSearchParams(location.search).get("lang"), saved, ...(navigator.languages || [])];
    for (const tag of asked) {
      if (!tag) continue;
      if (WORDS[tag]) return tag;
      const short = tag.split("-")[0].toLowerCase();
      if (short === "zh") return "zh-Hans";
      if (WORDS[short]) return short;
    }
    return "en";
  };
  let lang = pick(), data = null, failed = false;
  const uptime = {};
  const fill = (text, values) => text.replace(/\{(\w)\}/g, (_, k) => values[k]);

  // One missed answer is no outage: down means the last two checks failed.
  const stateOf = (results, now) => {
    const last = results.at(-1);
    if (!last || now - Date.parse(last.timestamp) > STALE) return "none";
    if (!last.success && (results.length < 2 || !results.at(-2).success)) return "down";
    return results.slice(-10).filter((r) => !r.success).length > (last.success ? 2 : 0) ? "shaky" : "ok";
  };

  const el = (tag, cls, text) => {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined) e.textContent = text;
    return e;
  };

  function draw() {
    const w = WORDS[lang];
    document.documentElement.lang = lang;
    document.documentElement.dir = lang === "ar" ? "rtl" : "ltr";
    for (const e of document.querySelectorAll("[data-t]")) if (e.id !== "headline") e.textContent = w[e.dataset.t];
    // "Zrzur Status", in Arabic the other way round: "حالة زرزور"
    const name = el("b", "", lang === "ar" ? "زرزور" : "Zrzur");
    $("brand").replaceChildren(...(lang === "ar" ? [w.status, " ", name] : [name, " ", w.status]));
    document.title = $("brand").textContent;
    if (!data && !failed) { $("headline").textContent = w.loading; return; }

    const now = Date.now(), list = data || [];
    const states = list.map((s) => stateOf(s.results || [], now));
    const all = !list.length || states.includes("none") && !states.includes("down") ? "stale"
      : states.includes("down") ? "down" : states.includes("shaky") ? "shaky" : "ok";
    $("headline").textContent = w[all + "Title"];
    $("sub").textContent = w[all + "Sub"];
    $("chip-text").textContent = w[all + "Chip"];
    $("chip").className = `chip ${all}`;
    $("chip").hidden = false;
    $("bird").hidden = all !== "ok";

    document.querySelector(".list").hidden = !list.length;
    const percent = new Intl.NumberFormat(lang, { style: "percent", maximumFractionDigits: 2, numberingSystem: "latn" });
    $("rows").replaceChildren(...list.map((s, i) => {
      const results = (s.results || []).slice(-HOUR), state = states[i], names = w.s[s.name] || [s.name, ""];
      const li = el("li", state), name = el("div", "name");
      name.append(el("i", "dot"), el("span", "", names[0]));
      const bars = el("div", "bars");
      bars.setAttribute("role", "img");
      bars.setAttribute("aria-label", fill(w.bars, { n: results.filter((r) => r.success).length, m: results.length }));
      for (let k = results.length; k < HOUR; k++) bars.append(el("i"));
      for (const r of results) bars.append(el("i", r.success ? "ok" : "down"));
      const nums = el("div", "nums");
      nums.append(el("span", "", w[{ ok: "up", down: "downWord", shaky: "shaky", none: "unknown" }[state]]));
      if (uptime[s.key] !== undefined && MONTH) nums.append(el("span", "", fill(w.days, { n: percent.format(Math.floor(uptime[s.key] * 1e4) / 1e4) })));
      const side = el("div", "side");
      side.append(bars, nums);
      li.append(name, el("div", "what", names[1]), side);
      return li;
    }));
    const newest = Math.max(0, ...list.map((s) => Date.parse(s.results?.at(-1)?.timestamp) || 0));
    $("checked").textContent = newest ? fill(w.checked, { t: new Intl.DateTimeFormat(lang === "en" ? "en-GB" : lang, { hour: "2-digit", minute: "2-digit", day: "numeric", month: "long", numberingSystem: "latn" }).format(newest) }) : "";
  }

  async function load() {
    try {
      const r = await fetch("/api/v1/endpoints/statuses?page=1&pageSize=60", { signal: AbortSignal.timeout(10_000) });
      if (!r.ok) throw new Error(String(r.status));
      const place = (e) => { const i = ORDER.indexOf(e.name); return i < 0 ? ORDER.length : i; };
      data = (await r.json()).sort((a, b) => place(a) - place(b));
      failed = false;
    } catch { failed = true; }
    draw();
  }
  async function loadUptime() {
    await Promise.all((data || []).map(async (s) => {
      try {
        const r = await fetch(`/api/v1/endpoints/${encodeURIComponent(s.key)}/uptimes/30d`, { signal: AbortSignal.timeout(10_000) });
        const n = r.ok ? Number((await r.text()).trim()) : NaN;
        if (n >= 0 && n <= 1) uptime[s.key] = n;
      } catch {}
    }));
    draw();
  }

  for (const [tag, w] of Object.entries(WORDS)) {
    const o = el("option", "", w._);
    o.value = tag; o.lang = tag; o.selected = tag === lang;
    $("lang").append(o);
  }
  $("lang").addEventListener("change", (e) => {
    lang = e.target.value;
    try { localStorage.setItem("lang", lang); } catch {}
    draw();
  });
  draw();
  load().then(loadUptime);
  setInterval(() => { if (!document.hidden) load(); }, 30_000);
  setInterval(() => { if (!document.hidden) loadUptime(); }, 600_000);
  document.addEventListener("visibilitychange", () => { if (!document.hidden) load(); });
})();
