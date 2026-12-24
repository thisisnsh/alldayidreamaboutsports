# Infrastructure setup and operations

| Where | What | Set up by |
|---|---|---|
| Cloudflare | the public scores bucket, its domain, caching and firewall | `setup-r2.sh`, `secure_scores.py` |
| Firebase | analytics and crash reports for the apps | by hand, below |
| Google Cloud | the optional [push service](../backend/push/README.md) | `setup-push.sh`, `configure-push-trust.sh` |
| a Mac mini | the [score collector](../backend/scores/README.md) | `backend/scores/scripts/install.sh` |

## 1. Firebase

Two projects, `dreamaboutsports-staging` and `dreamaboutsports-prod`, keep test
builds out of real users' numbers. In the
[Firebase console](https://console.firebase.google.com), register the app (bundle
id `com.thisisnsh.alldaysports`), download `GoogleService-Info.plist` and save it
as `app/Resources/GoogleService-Info-Staging.plist` or
`GoogleService-Info-Production.plist`. See
[`app/README.md`](../app/README.md#real-service-configuration).

## 2. Cloudflare

```sh
CLOUDFLARE_API_TOKEN=<token> \
CLOUDFLARE_ACCOUNT_ID=<account-id> \
CLOUDFLARE_ZONE_ID=<zone-id> \
./setup-r2.sh
```

There is one scores bucket, `alldayidreamaboutsports-scores`, served at
`scores.alldayidreamaboutsports.com`. The score collector is the only writer; give
it an R2 token with Object Read & Write limited to that bucket.

`setup-r2.sh` creates the bucket, attaches the domain, turns off the public
`r2.dev` address, and sets up the Cache Rule, Smart Tiered Cache, rate limit and
request guard. Without the Cloudflare variables it only creates the bucket and
prints the command for the rest.

The apps must read through the custom domain only. An `r2.dev` address would
bypass the cache and firewall.

Cloudflare does not cache JSON by default. The Cache Rule makes these files
cacheable for as long as their own `Cache-Control` says: `v2/live/*` 5 s,
`v2/days/*` 2 min, `v2/catalog.json` 10 min, `logos/*` 30 days. Without it every
app request would reach R2 and cost money. Smart Tiered Cache absorbs the rush
when every copy expires at once.

The same script manages the zone `http_ratelimit` ruleset. Cloudflare may cap
the zone at one rate-limit rule depending on plan, so the setup uses a single
origin-only rule across the scores domain. That protects the expensive path:
cache-busting requests that would otherwise read R2.

| Scope | Limit | Why |
|---|---:|---|
| the scores domain, R2 origin reads only | 200/10s per IP + colo | Counts only origin requests, so cache hits are not penalized |

Override the request limit with `R2_ORIGIN_RATE_LIMIT_REQUESTS_PER_10_SECONDS`.
On Cloudflare Free, the mitigation timeout must stay at 10 seconds.

An R2 custom domain returning `404` usually means the domain is connected but
the requested file has not been uploaded yet: check the score collector.

DNS for `alldayidreamaboutsports.com`: apex → **GitHub Pages** (A records
185.199.108.153/.109/.110/.111). The website lives in this repository's `website/`
directory and is published by `.github/workflows/website-deploy.yml`. `scores.`
points to the R2 custom domain (Cloudflare-proxied).

## 3. Apple (global, once)

The app ships only through the App Store and is signed by Xcode's automatic
signing: no certificates, notarization or signing secrets live in this repo or
in CI. At [developer.apple.com](https://developer.apple.com/account/resources/identifiers/list),
register the explicit App ID `com.thisisnsh.alldaysports` with **Keychain Sharing**.
Push setup is in [backend/push/README.md](../backend/push/README.md). App Store
Connect setup and the archive/upload flow:
[`app/README.md`](../app/README.md#mac-app-store).

## Emergency-stop runbook

The app has no remote switches. It only reads the scores CDN, so the levers are
on our side.

- **Stop new scores and alerts** (keep the app usable): stop the score collector
  with `backend/scores/scripts/uninstall.sh`. The app keeps the last scores and
  says updates are delayed. `install.sh` starts it again.
- **Stop all reads**: enable the prepared firewall rule below. It runs before the
  cache, so cached files are blocked too. Disable the rule to recover.
- **Old builds**: there is no forced update. Only add to the JSON; put a breaking
  change under a new path (e.g. `v3/`).

### Prepared scores emergency block

The zone has a disabled custom rule named **Emergency stop - scores (enable on
budget alert)**, with ref `allday_scores_emergency_stop`. It was created before
the existing request guard and read back with `enabled: false`; preparing it
does not interrupt scores. Its action is **Block** and its expression is:

```text
http.host eq "scores.alldayidreamaboutsports.com"
```

When a budget email arrives, open the `alldayidreamaboutsports.com` zone in
Cloudflare, go to **Security rules → Custom rules**, and enable this named rule.
Keep it before any Skip rules. Confirm an ordinary GET to the production
`/v2/catalog.json` returns 403; cached responses are also blocked. Disable the
rule to restore access after investigating. Never enable it just to test it
against production while the app should remain available.

This rule is a manual stop, not an automatic response to budget emails. Budget
alerts do not cap spending. Keep all public `r2.dev` bucket URLs disabled, since
they bypass zone WAF rules. This block prevents public reads; storage and
uploads still accrue charges. To stop uploads, stop the score collector
(`backend/scores/scripts/uninstall.sh`). Do not delete the scores bucket as an
emergency stop.

## Scores request guard

The scores CDN serves canonical GET/HEAD paths only. Native app requests
need no query string or Origin header. `secure_scores.py` blocks query strings,
cache-fragmenting headers (including Origin), unsupported methods, and unrelated
paths before R2. This deliberately excludes browser cross-origin consumers;
review that policy before exposing a browser API.

Object paths are checked in their original, unnormalized form:
`v2/catalog.json`, `v2/live/{sport}.json`, `v2/days/YYYY-MM-DD/{sport}.json`
(sport: lowercase letters and hyphens) and `logos/{16 hex digits}.png`. Encoded
spellings, nested paths, and other malformed names are rejected. These checks
validate the date format and ranges, not calendar validity or object existence.
The expression uses substring and byte removal rather than a paid regex operator.

Preview without credentials:

```sh
python3 infra/secure_scores.py --plan
python3 -m unittest discover -s infra/test -v
```

Apply with `CLOUDFLARE_ZONE_ID` and a `CLOUDFLARE_API_TOKEN` granting **Zone WAF
Edit** on this zone in your local environment:

```sh
python3 infra/secure_scores.py --apply
```

The script inserts/updates only its managed rule, before skip rules, and reads
it back. Existing emergency blocks and unrelated rules remain intact. Full R2
setup also applies this guard. Verify canonical `/v2/catalog.json` returns 200 and
warms to HIT, while a query variant and an `Origin` header receive 403. Never run a production load test to check this.

This guard is not a global cost cap: distributed traffic and nonexistent files
still need monitoring. Configure Cloudflare R2 operations/billing alerts
for the account, and verify delivery to an operator. The application cannot
verify account billing alerts with its bucket-scoped S3 credentials.
