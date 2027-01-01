# Numbers that may not fall

A service can start, answer and look healthy, and still have lost half of its data. This check reads numbers that the service shows at a JSON address, before the update and after it. When one is lower
afterwards, or is missing, Belay brings the old version and its data back.

## Settings

A service that answers `{"pages": 412, "users": {"total": 7}, "tags": ["a", "b"]}` at `/api/stats`:

```yaml
services:
  wiki:
    check:
      url: http://127.0.0.1:3000/health
      plugins: { numbers: { path: /api/stats, names: "pages, users.total, tags" } }
```

| Setting | Meaning |
| --- | --- |
| `path` | Where the service shows its numbers. It must answer without a login |
| `names` | Which numbers, with commas between them. A dot leads further in. A list counts as its length |

It talks to nobody but the service.

## Good to know

- Choose numbers that only grow, such as documents or users. A number of open tasks or of free space goes down on a good day, and would undo a good update.
- While the service does not answer, or a number is not there yet, the check says *wait*. When the time for starting is over, the update counts as failed.
- Belay compares the numbers; the plugin only reads them.

## Try it

```sh
belay plugin test numbers
belay plugin run numbers check --url http://127.0.0.1:3000 --set path=/api/stats --set names=pages
```
