// Christmas Mad Libs visit tracker + private dashboard (Cloudflare Worker).
//
//   POST /track            the game sends events here (visit, story, share, feedback)
//   GET  /dashboard?key=…  your private dashboard (the key is the DASHBOARD_KEY secret)
//   GET  /api/stats?key=…  the numbers behind the dashboard
//
// needs a D1 database bound as DB and a secret named DASHBOARD_KEY. see README.md.
// no IP addresses are stored: only the rough location Cloudflare provides (city, region, country).

const SCHEMA = `CREATE TABLE IF NOT EXISTS events (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  ts TEXT NOT NULL,
  type TEXT NOT NULL,
  story TEXT, detail TEXT, vid TEXT,
  city TEXT, region TEXT, country TEXT,
  device TEXT, browser TEXT, referrer TEXT
)`;

const TYPES = ["visit", "story", "share", "feedback"];
const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type",
};

let ready = false;
async function init(env) {
  if (!ready) { await env.DB.prepare(SCHEMA).run(); ready = true; }
}

const clip = (v, n = 120) => (typeof v === "string" ? v.slice(0, n) : "");

function device(ua) {
  if (/iPad|Tablet/i.test(ua)) return "tablet";
  if (/Mobi|iPhone|Android/i.test(ua)) return "phone";
  return "computer";
}
function browser(ua) {
  if (/Edg\//.test(ua)) return "Edge";
  if (/CriOS|Chrome\//.test(ua)) return "Chrome";
  if (/FxiOS|Firefox\//.test(ua)) return "Firefox";
  if (/Safari\//.test(ua)) return "Safari";
  return "Other";
}
function sameKey(a, b) {
  if (!a || !b || a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    if (req.method === "OPTIONS") return new Response(null, { headers: CORS });

    if (url.pathname === "/track" && req.method === "POST") {
      await init(env);
      let b = {};
      try { b = JSON.parse(await req.text()); } catch (e) {}
      if (!TYPES.includes(b.type)) return new Response("bad event", { status: 400, headers: CORS });
      const cf = req.cf || {};
      const ua = req.headers.get("user-agent") || "";
      await env.DB.prepare(
        "INSERT INTO events (ts, type, story, detail, vid, city, region, country, device, browser, referrer) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)"
      ).bind(
        new Date().toISOString(), b.type, clip(b.story), clip(b.detail, 40), clip(b.vid, 40),
        cf.city || "", cf.region || "", cf.country || "", device(ua), browser(ua), clip(b.ref, 200)
      ).run();
      return new Response("ok", { headers: CORS });
    }

    if (url.pathname === "/api/stats") {
      if (!sameKey(url.searchParams.get("key") || "", env.DASHBOARD_KEY || "")) {
        return new Response("not found", { status: 404 });
      }
      await init(env);
      const q = sql => env.DB.prepare(sql).all().then(r => r.results);
      const [totals, daily, places, feedback, stories, recent] = await Promise.all([
        q("SELECT type, COUNT(*) AS n, COUNT(DISTINCT vid) AS u FROM events GROUP BY type"),
        q("SELECT substr(ts, 1, 10) AS day, COUNT(*) AS n FROM events WHERE type = 'visit' AND ts >= date('now', '-29 days') GROUP BY day ORDER BY day"),
        q("SELECT city, region, country, COUNT(*) AS n FROM events WHERE type = 'visit' GROUP BY city, region, country ORDER BY n DESC LIMIT 15"),
        q("SELECT detail, COUNT(*) AS n FROM events WHERE type = 'feedback' GROUP BY detail"),
        q("SELECT story, COUNT(*) AS n FROM events WHERE type = 'story' GROUP BY story ORDER BY n DESC"),
        q("SELECT ts, type, story, detail, city, region, country, device, browser, referrer FROM events ORDER BY id DESC LIMIT 100"),
      ]);
      return Response.json({ totals, daily, places, feedback, stories, recent }, { headers: { "Cache-Control": "no-store" } });
    }

    if (url.pathname === "/dashboard") {
      return new Response(DASHBOARD_HTML, {
        headers: { "Content-Type": "text/html; charset=utf-8", "Cache-Control": "no-store", "X-Robots-Tag": "noindex" },
      });
    }

    return new Response("not found", { status: 404, headers: CORS });
  },
};

const DASHBOARD_HTML = `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<meta name="robots" content="noindex">
<title>Mad Libs Visitors</title>
<style>
  :root { color-scheme: light dark; --bg: light-dark(#f6f7f9, #0f1412); --card: light-dark(#fff, #18201d); --ink: light-dark(#14171f, #e8ece9);
    --muted: light-dark(#6b7280, #9aa5a0); --line: light-dark(#e5e7eb, #2a3430); --green: light-dark(#0f5d46, #4cc79b); --red: #d93b3b; }
  * { box-sizing: border-box; min-width: 0; }
  body { margin: 0; background: var(--bg); color: var(--ink); font: 15px/1.5 system-ui, -apple-system, "Segoe UI", sans-serif; }
  .wrap { max-width: 1100px; margin: 0 auto; padding: 24px 16px 48px; }
  header { display: flex; justify-content: space-between; align-items: flex-end; gap: 12px; flex-wrap: wrap; }
  h1 { margin: 0; font-size: clamp(1.5rem, 4vw, 2rem); letter-spacing: -0.02em; }
  .sub { color: var(--muted); margin: 4px 0 0; }
  button { font: inherit; font-weight: 600; background: var(--green); color: #fff; border: none; border-radius: 10px; padding: 10px 16px; min-height: 44px; cursor: pointer; }
  .kpis { display: grid; grid-template-columns: repeat(auto-fit, minmax(140px, 1fr)); gap: 12px; margin-top: 20px; }
  .kpi, .card { background: var(--card); border: 1px solid var(--line); border-radius: 14px; padding: 16px; }
  .kpi .n { font-size: 2rem; font-weight: 800; letter-spacing: -0.02em; line-height: 1.1; }
  .kpi .l { color: var(--muted); font-size: 0.85rem; }
  .grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(320px, 1fr)); gap: 12px; margin-top: 12px; }
  h2 { font-size: 1rem; margin: 0 0 12px; }
  .bars { display: flex; align-items: flex-end; gap: 3px; height: 160px; }
  .bar { flex: 1; background: var(--green); border-radius: 3px 3px 0 0; min-height: 2px; position: relative; }
  .bar:hover::after { content: attr(data-t); position: absolute; bottom: 100%; left: 50%; transform: translateX(-50%); background: var(--ink); color: var(--bg);
    padding: 3px 6px; border-radius: 6px; font-size: 12px; white-space: nowrap; margin-bottom: 4px; }
  .axis { display: flex; justify-content: space-between; color: var(--muted); font-size: 12px; margin-top: 6px; }
  .row { display: grid; grid-template-columns: minmax(0, 1fr) auto; gap: 10px; padding: 7px 0; border-top: 1px solid var(--line); align-items: center; }
  .row:first-of-type { border-top: none; }
  .meter { height: 6px; background: var(--line); border-radius: 3px; margin-top: 4px; }
  .meter i { display: block; height: 100%; background: var(--green); border-radius: 3px; }
  .num { font-variant-numeric: tabular-nums; text-align: right; white-space: nowrap; font-weight: 600; }
  .scroll { overflow-x: auto; }
  table { width: 100%; border-collapse: collapse; font-size: 14px; }
  th, td { text-align: left; padding: 8px 10px; border-top: 1px solid var(--line); white-space: nowrap; }
  th { color: var(--muted); font-weight: 600; border-top: none; }
  .tag { display: inline-block; padding: 1px 8px; border-radius: 999px; font-size: 12px; font-weight: 700; background: var(--line); }
  .tag.visit { background: light-dark(#e8f3ef, #1f3a30); color: var(--green); }
  .tag.share { background: light-dark(#fde8e8, #3a1f1f); color: var(--red); }
  .tag.feedback { background: light-dark(#fff4d6, #3a3220); color: light-dark(#8a4b00, #ffd166); }
  .empty { color: var(--muted); }
  #msg { margin-top: 40px; text-align: center; color: var(--muted); }
</style>
</head>
<body>
<div class="wrap">
  <header>
    <div>
      <h1>Christmas Mad Libs: who's playing</h1>
      <p class="sub" id="updated">loading…</p>
    </div>
    <button id="refresh">Refresh</button>
  </header>
  <div id="msg" hidden></div>
  <div id="content" hidden>
    <div class="kpis" id="kpis"></div>
    <div class="grid">
      <div class="card"><h2>Visits per day (last 30 days)</h2><div class="bars" id="bars"></div><div class="axis" id="axis"></div></div>
      <div class="card"><h2>Where visitors are from</h2><div id="places"></div></div>
    </div>
    <div class="grid">
      <div class="card"><h2>Most played stories</h2><div id="stories"></div></div>
      <div class="card"><h2>Feedback</h2><div id="feedback"></div></div>
    </div>
    <div class="card" style="margin-top:12px"><h2>Recent activity</h2><div class="scroll"><table id="recent"></table></div></div>
  </div>
</div>
<script>
{
  const key = new URLSearchParams(location.search).get("key") || "";
  const esc = s => String(s == null ? "" : s).replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  const place = r => [r.city, r.region, r.country].filter(Boolean).join(", ") || "unknown";
  const label = { visit: "visited", story: "made a story", share: "shared", feedback: "feedback" };

  function rows(list, nameFn) {
    if (!list.length) return '<p class="empty">nothing yet</p>';
    const max = Math.max.apply(null, list.map(r => r.n));
    return list.map(r => '<div class="row"><div>' + esc(nameFn(r)) + '<div class="meter"><i style="width:' + (r.n / max * 100) + '%"></i></div></div><div class="num">' + r.n + '</div></div>').join("");
  }

  async function load() {
    const msg = document.getElementById("msg"), content = document.getElementById("content");
    if (!key) { msg.hidden = false; msg.textContent = "this link is missing its key."; document.getElementById("updated").textContent = ""; return; }
    const res = await fetch("/api/stats?key=" + encodeURIComponent(key));
    if (!res.ok) { msg.hidden = false; msg.textContent = "this link isn't valid."; document.getElementById("updated").textContent = ""; return; }
    const d = await res.json();
    content.hidden = false;
    document.getElementById("updated").textContent = "updated " + new Date().toLocaleString();

    const t = {}; d.totals.forEach(r => { t[r.type] = r; });
    const fb = {}; d.feedback.forEach(r => { fb[r.detail] = r.n; });
    const kpis = [
      [t.visit ? t.visit.n : 0, "visits"],
      [t.visit ? t.visit.u : 0, "unique visitors"],
      [t.story ? t.story.n : 0, "stories made"],
      [t.share ? t.share.n : 0, "shares"],
      [fb["1"] || 0, "👍 thumbs up"],
      [fb["2"] || 0, "👍👍 two thumbs up"]
    ];
    document.getElementById("kpis").innerHTML = kpis.map(k => '<div class="kpi"><div class="n">' + Number(k[0]).toLocaleString() + '</div><div class="l">' + k[1] + '</div></div>').join("");

    const byDay = {}; d.daily.forEach(r => { byDay[r.day] = r.n; });
    const days = [];
    for (let i = 29; i >= 0; i--) { const dt = new Date(Date.now() - i * 864e5); days.push(dt.toISOString().slice(0, 10)); }
    const max = Math.max(1, Math.max.apply(null, days.map(x => byDay[x] || 0)));
    document.getElementById("bars").innerHTML = days.map(x => { const n = byDay[x] || 0; return '<div class="bar" style="height:' + (n / max * 100) + '%" data-t="' + x.slice(5) + ': ' + n + '"></div>'; }).join("");
    document.getElementById("axis").innerHTML = "<span>" + days[0].slice(5) + "</span><span>today</span>";

    document.getElementById("places").innerHTML = rows(d.places, place);
    document.getElementById("stories").innerHTML = rows(d.stories, r => r.story || "unknown");
    document.getElementById("feedback").innerHTML = rows(d.feedback.map(r => ({ n: r.n, name: r.detail === "2" ? "👍👍 two thumbs up" : "👍 thumbs up" })), r => r.name);

    const head = "<tr><th>When</th><th>What</th><th>Story / detail</th><th>Where</th><th>Device</th><th>Came from</th></tr>";
    document.getElementById("recent").innerHTML = head + (d.recent.length ? d.recent.map(r =>
      "<tr><td>" + esc(new Date(r.ts).toLocaleString()) + '</td><td><span class="tag ' + esc(r.type) + '">' + esc(label[r.type] || r.type) + "</span></td><td>" +
      esc([r.story, r.type === "feedback" ? (r.detail === "2" ? "👍👍" : "👍") : r.detail].filter(Boolean).join(" · ")) + "</td><td>" + esc(place(r)) + "</td><td>" +
      esc(r.device + " · " + r.browser) + "</td><td>" + esc(r.referrer ? r.referrer.replace(/^https?:\\/\\//, "").slice(0, 40) : "direct") + "</td></tr>"
    ).join("") : '<tr><td colspan="6" class="empty">no visits yet</td></tr>');
  }

  document.getElementById("refresh").addEventListener("click", load);
  load().catch(() => { const m = document.getElementById("msg"); m.hidden = false; m.textContent = "couldn't load the stats. try refreshing."; });
}
</script>
</body>
</html>`;
