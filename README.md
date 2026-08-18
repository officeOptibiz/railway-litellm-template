# LiteLLM Proxy — Railway Template

One OpenAI-compatible endpoint in front of Anthropic, OpenAI, Google, and 100+ other
providers. Deploys with Postgres for keys/spend tracking and Redis for response caching.

[![Deploy on Railway](https://railway.com/button.svg)](https://railway.com/new/template/REPLACE_ME?utm_medium=integration&utm_source=button&utm_campaign=litellm-proxy)

## What you get

- **One endpoint, many providers** — point any OpenAI SDK at this proxy and switch
  models by name.
- **Virtual API keys** — issue per-user or per-project keys with individual budgets and
  model allowlists, instead of handing out your provider keys.
- **Spend tracking** — every request is logged to Postgres with cost attribution.
- **Response caching** — Redis-backed, 10 minute TTL. Repeated prompts don't hit the
  provider twice.
- **Admin UI** — a full dashboard at `/ui` for keys, usage, logs and cost.

## Setup

After deploying, set at least one provider key as a service variable:

| Variable | Needed for |
| --- | --- |
| `ANTHROPIC_API_KEY` | Claude models |
| `OPENAI_API_KEY` | GPT models |
| `GEMINI_API_KEY` | Gemini models |

Models whose provider key is missing simply aren't served — the proxy still starts, so
you can begin with one provider and add others later.

`LITELLM_MASTER_KEY` is generated for you at deploy time. It is the admin credential:
it unlocks `/ui` and can mint virtual keys. Treat it like a root password — don't ship
it to clients; issue virtual keys instead.

## Admin UI

Open `/ui` on your service domain and log in with:

| Field | Value |
| --- | --- |
| Username | `admin` |
| Password | your `LITELLM_MASTER_KEY` |

From there you can:

- **Virtual Keys** — create keys scoped to specific models with their own budgets, and
  see spend, last-active time and budget reset per key.
- **Playground** — send test requests to any configured model without writing code.
- **Models + Endpoints** — add or edit models at runtime; changes persist in Postgres
  because `store_model_in_db` is enabled.
- **Usage / Logs / Cost Optimization** — per-key and per-model spend, and a request log.
- **Teams / Internal Users** — group keys and set budgets per team.
- **Guardrails / Policies** — content and routing rules applied to requests.

To use your own UI credentials instead of the master key, set `UI_USERNAME` and
`UI_PASSWORD` as service variables.

## Usage

```bash
curl -X POST https://your-service.up.railway.app/chat/completions \
  -H "Authorization: Bearer $LITELLM_MASTER_KEY" \
  -H "Content-Type: application/json" \
  -d '{"model":"claude-sonnet-4-5","messages":[{"role":"user","content":"Hello"}]}'
```

With any OpenAI SDK:

```python
from openai import OpenAI

client = OpenAI(
    base_url="https://your-service.up.railway.app",
    api_key="<your virtual key>",
)

client.chat.completions.create(
    model="claude-sonnet-4-5",
    messages=[{"role": "user", "content": "Hello"}],
)
```

Mint a virtual key with a budget:

```bash
curl -X POST https://your-service.up.railway.app/key/generate \
  -H "Authorization: Bearer $LITELLM_MASTER_KEY" \
  -H "Content-Type: application/json" \
  -d '{"models":["claude-sonnet-4-5"],"max_budget":25,"key_alias":"team-frontend"}'
```

## Adding models

Either edit `config.yaml` in your fork and redeploy, or add models through `/ui` at
runtime — `store_model_in_db` is on, so UI changes persist in Postgres.

To use a config hosted elsewhere, set `LITELLM_CONFIG_URL` to a raw URL; it's fetched
at container start and replaces the baked-in config.

## Configuration notes

- **Redis is optional.** Remove the Redis service and the proxy starts with caching
  disabled rather than failing. Railway's `REDIS_URL` is split into the host/port/password
  fields LiteLLM expects, with or without a password.
- **Healthcheck** is `/health/liveliness`. `/health/readiness` additionally reports
  database connectivity.
- **Image is pinned by digest** so redeploys are reproducible.
- **The proxy binds to `$PORT`** when the platform sets one, falling back to 4000.
  Leave the service's port setting empty so Railway detects it — pinning the domain to a
  different port than the listener returns 502 on every request.

## Branches

The published template deploys the `stable` branch. Day-to-day changes land on `master`
and are merged into `stable` only after a real deploy has been tested, so a push in
progress never reaches people deploying the template.

The LiteLLM image is pinned by digest, so every deploy gets the same version regardless
of what upstream releases later. Bumping it is a deliberate step: test the new image,
then update the digest in the `Dockerfile`.

## Verified

Run locally against Postgres 16 and Redis 7, then deployed on Railway before publishing.

Locally: Prisma migrations apply on first boot, `/health/liveliness` returns 200,
unauthenticated requests are rejected with 401, all six default models are listed, and
virtual key generation writes to Postgres. Also verified with Redis without a password
and with no Redis service at all — the proxy starts either way.

On Railway: migrations apply against Railway Postgres, `/health/readiness` reports
`db: connected`, a real completion round-trips through the proxy, and a repeated prompt
is served from the Redis cache (1216ms uncached, 243ms cached, identical response id).

## License

MIT
