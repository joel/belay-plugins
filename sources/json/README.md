# JSON address

Reads the versions that are out, or the version that runs, from any address that answers with JSON. You say where to look with a few words such as `releases.*` and `tag_name`.

## What it does not do

- It sends no token and no password. The address must answer without a login.
- It asks one address once. No second page, no `POST`.
- It does not filter, cut or calculate. A number such as `app-1.2.0` stays unread.
- It reads no release notes.

## Token

None. It only reads the address that you write.

## Paths

Names with dots between them. A number takes that place in a list, from 0. `*` means every entry, of a list or of an object. That is all. A name that holds a dot cannot be written.

| Path | Takes |
| --- | --- |
| `version` | the field `version` |
| `releases.0.version` | the version of the first release |
| `releases.*` | every release |
| `"*"` | every entry, when the whole answer is a list. Keep the quotes |

## Settings

Each service has its own.

| Setting | For | Meaning |
| --- | --- | --- |
| `address` | both | The address. A `/` at its end is removed |
| `list` | versions | Where the entries are. Without it, the whole answer is one entry |
| `version` | versions | Where the number is in an entry. Without it, the name of the entry when that is a number, and else the entry itself |
| `date` | versions | Where the date is in an entry |
| `link` | versions | Where a web page about it is in an entry |
| `number` | running | Where the number is in the answer |

## Three examples

**A list.** The answer is `{"releases": [{"tag": "v2.10.0", "released": "2026-12-20"}]}`:

```yaml
services:
  wiki:
    versions: { json: { address: "https://example.org/api/releases", list: "releases.*", version: tag, date: released } }
```

**The versions are the names.** The answer is `{"releases": {"1.5.0": {"date": "2026-12-01"}, "1.4.0": {}}}`:

```yaml
services:
  photos:
    versions: { json: { address: "https://example.org/index.json", list: "releases.*", date: date } }
```

**A single latest.** The answer is `{"version": "4.2", "notes_url": "https://example.org/notes/4.2"}`:

```yaml
services:
  recipes:
    versions: { json: { address: "https://example.org/latest.json", version: version, link: notes_url } }
```

**What runs**, for a service that Belay only watches. The answer is `{"system": {"firmware": "7.16.2 (stable)"}}`:

```yaml
services:
  router:
    mode: watch
    running: { plugin: { json: { address: "http://192.0.2.7/api/info", number: system.firmware } } }
    versions: { json: { address: "https://example.org/firmware.json", version: version } }
```

## Good to know

- A version has one to four numbers, such as `1.2.0` or `v2026.12`. Entries such as `3.0.0-rc1` and `nightly` are left out.
- A running number may end in `+something` or ` (something)`, which is cut off.
- A date is `2026-12-20` or `2026-12-20T10:00:00Z`, with a time zone when there is a time. A day alone counts as midnight UTC. The date is only shown.
- It takes the highest 1000 versions.
- An empty list is reported as an error, and Belay keeps what it knew.
- A redirect to another server is not followed.

## Try it

```sh
belay plugin test json
belay plugin run json versions --set address=https://example.org/api/releases --set 'list=releases.*' --set version=tag
belay plugin run json running --set address=http://192.0.2.7/api/info --set number=system.firmware
```
