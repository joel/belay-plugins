# Prometheus

Holds an update to a question in PromQL: "the error rate is under 1 %", "every instance is up", "the last backup is
younger than 26 hours". Belay asks before an update, on the copy and after the update. When a number is not what you
asked for, the update does not go in, or the old version comes back.

## Read this first: Prometheus does not know the copy

Before an update, Belay tries it on a copy of your service. Prometheus does not scrape that copy. The question that is
asked there is answered with the numbers of the **real** service, which still runs the old version.

- A yes on the copy proves **nothing** about the new version. Only the check after the real update does.
- When the real service is already wrong, the rehearsal fails, and no update goes in until it is right again.
- Right after the update, Prometheus may still show samples from before it, until it has scraped again. A range such as
  `[5m]` mixes the old and the new version. A yes can be that old.
- While Prometheus is down, the answer is unknown, and unknown is never a yes. Updates wait, and one that is being
  checked just then is taken back.

## Settings

```yaml
plugins:
  prometheus:
    settings: { server: "http://192.0.2.5:9090" }
    # Only when Prometheus wants a login:
    # secrets: { authorization: /etc/belay/secrets/prometheus-authorization }
services:
  wiki:
    check:
      url: http://127.0.0.1:3000/health
      plugins: { prometheus: { query: 'min(up{job="wiki"})', must: "== 1" } }
```

| Setting | Meaning | Default |
| --- | --- | --- |
| `server` | The address of Prometheus. `http://` works for an address at home | |
| `query` | A query that gives numbers of one moment. Write it **without** the comparison | |
| `must` | `<`, `<=`, `>`, `>=`, `==` or `!=`, and a number. No `%`: 1 % is `0.01` | |
| `moments` | `before`: ask only before an update. `always`: also on the copy and after it | `always` |
| `otherwise` | What a wrong number means: `wait` or `broken` | `wait` |

The plugin asks one query for each service.

**Use `moments: before` for everything that has nothing to do with the new version**, such as a fresh backup or a working line to the internet. Then a wrong number holds the update back. Without it, a backup that gets too old in the minutes
after an update would take a good version back.

## Three queries that work

| You want | `query` | `must` |
| --- | --- | --- |
| errors under 1 % | `(sum(rate(http_requests_total{job="wiki",code=~"5.."}[5m])) or vector(0)) / sum(rate(http_requests_total{job="wiki"}[5m]))` | `< 0.01` |
| every instance up | `up{job="wiki"}` | `== 1` |
| a backup younger than 26 hours | `time() - backup_last_success_timestamp_seconds{job="wiki"}`, with `moments: before` | `< 93600` |

The metric names are examples. Use your own.

## What the answer means

- **ok**: the query gave numbers, and **every** one is as `must` says.
- **wait**: one is not, or there is no data, or a number is `NaN`. Belay asks again until the service had enough time.
- **broken**: one is not, and you wrote `otherwise: broken`. Missing data is never "broken".

Use `broken` with care. Directly after a start, Prometheus often still says that the service is down, and `broken`
does not give it the time to notice.

## Usual mistakes

- **The comparison in the query.** `up == 1` drops the instances that are down, and what is left looks well. The
  plugin refuses it: write `up` and `must: "== 1"`. It does not look inside brackets, where `count(up == 1)` is
  meant so, and `(up == 1)` would slip through.
- **No errors yet.** A counter for errors often does not exist before the first error. Without `or vector(0)` the
  query has no data, and the check waits for ever.
- **Nobody is there.** Without any request the rate is 0 divided by 0, and the check waits. If your service is idle
  at night, update it by day, or count something that is always there.
- **A range at the end**, such as `up[5m]`. Wrap it: `min_over_time(up[5m])`.
- **A job that has gone.** `up{job="wikki"}` has no data, so the check waits. It never passes by mistake.

## What it does not do

It writes nothing, makes no alerts and draws nothing. It sends Belay no numbers to compare before and after, because an
error rate may fall on a good day. It cannot tell whether it is asked about the copy.

## The login

Prometheus has no rights to give: whoever may log in may read everything, and with some flags more. So give this
plugin a login that only reaches the query API, for example through a proxy that allows `GET /api/v1/query` and nothing
else. The secret file holds the whole header value: `Basic ` and the base64 of `user:password`, or `Bearer ` and a token.

## Try it

```sh
belay plugin test ./prometheus
belay plugin run ./prometheus check --url http://127.0.0.1:3000 --set server=http://127.0.0.1:9090 --set 'query=up' --set 'must=== 1'
```
