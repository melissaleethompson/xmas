# visit tracker + private dashboard

a small Cloudflare Worker (free plan) that records visits to the game and shows them on a private dashboard.

it records: when, rough location (city, region, country from Cloudflare), device type, browser, which site linked to the game, which story was played, shares and thumbs-up feedback. visitors get a random anonymous id so repeat visits can be counted. it never stores IP addresses or names.

## set it up from a computer (recommended)

```
cd tracker
npx wrangler login
npx wrangler d1 create xmas-tracker      # copy the database_id it prints into wrangler.toml
npx wrangler secret put DASHBOARD_KEY    # type a long random password; this is your dashboard key
npx wrangler deploy                      # prints your worker address
```

## or set it up in the Cloudflare website

1. sign up free at cloudflare.com
2. **Storage & Databases → D1** → create a database named `xmas-tracker`
3. **Workers & Pages → Create → Worker** → name it `xmas-tracker` → deploy → **Edit code** → replace everything with `worker.js` → deploy
4. in the worker's **Settings → Bindings** → add a **D1 database** binding named `DB` pointing at `xmas-tracker`
5. in **Settings → Variables and Secrets** → add a **secret** named `DASHBOARD_KEY` with a long random password

## connect the game

in `index.html`, set `TRACK_URL` to your worker address, for example
`const TRACK_URL = "https://xmas-tracker.yourname.workers.dev";`

## your dashboard

`https://xmas-tracker.yourname.workers.dev/dashboard?key=YOUR_DASHBOARD_KEY`

anyone without the key sees "this link isn't valid". don't share that link.
