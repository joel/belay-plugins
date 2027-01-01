# Grafana

Marks each update in your [Grafana](https://grafana.com) graphs, so that you see at once whether a bump in a curve began
with a new version. An update that began and ended is one region.

## Settings

```yaml
plugins:
  grafana:
    settings: { server: "http://192.0.2.5:3000", dashboard: belay }
    secrets: { token: /etc/belay/secrets/grafana-token }
```

| Setting | Meaning |
| --- | --- |
| `server` | The address of Grafana. `http://` works for an address at home |
| `dashboard` | Optional: the UID of the one dashboard that the marks are written on |
| `token` | A secret: a token of a service account |

## The smallest right

Tried with Grafana 13.4 (open source):

| Service account | Result |
| --- | --- |
| role **None**, and **Edit** on one dashboard | enough, with `dashboard` set to it. It can write nowhere else |
| role Viewer | reads, cannot write |
| role Editor | needed without `dashboard`. It can change every dashboard it can see |

So make an empty dashboard just for this, with the UID `belay`, and do this once:

1. Administration, Service accounts: add one with the role *No basic role*, and make a token.
2. On the dashboard: Settings, Permissions: add the service account with *Edit*.

*Edit* is more than writing marks: the token can also change and delete **that dashboard**. Keep nothing on it that you
would miss. No smaller right was found in the open-source Grafana. The plugin also needs to read the marks, which
this right includes.

## Seeing the marks

On any dashboard: Settings, Annotations, add a query with the data source *-- Grafana --*, filtered by **tags** `belay`.
That shows the marks of the `belay` dashboard there too, to everybody who may view it.

| Tag | |
| --- | --- |
| `belay` | every mark of this plugin |
| `service:wiki` | one service |
| `result:installed`, `result:caught`, `result:refused` | how an update ended |
| `result:halted` | going back failed, and all updates are stopped |
| `result:started` | it began, and no end was matched to it |
| `result:went_back` | somebody went back to the version before |
| `belay-event:…` | the id of the event, so that none is written twice |

## What is honest about the time

- A mark stands at the time at which it **happened**, also when it arrives days later.
- A region is made only when the latest mark of the service is an open start, not older than six hours. Then nothing
  else came between them.
- Otherwise there are two separate marks: when the start was lost or arrives after its end, or when the update took
  longer than that. An open start alone means that no end is known, not that the update is still running.
- An event that comes a second time writes nothing. Only if both arrive in the very same moment could two marks appear.
- A region goes from Belay's event that an update started to the event that it ended. It is **not** the time the service was down.

## What it does not do

It deletes nothing, sends no alert and draws no panel. It does not mark versions that were only found, or fire drills.
It looks at the last 100 marks of a service, so an event that is delivered after that many newer ones could be written
twice.

## When it complains

| It says | Do this |
| --- | --- |
| does not accept the token | make a new token for the service account |
| may not write on the dashboard | give the service account *Edit* on it, and check the UID |
| needs the role Editor | set `dashboard`, which is the better way |
| 500, is there a dashboard with the UID | Grafana answers so for a UID that does not exist |

## Try it

```sh
belay plugin test ./grafana
belay plugin run ./grafana event --set server=http://192.0.2.5:3000 --set dashboard=belay --secret token=./token.txt --service wiki --event update.started
```

This writes a real mark.
