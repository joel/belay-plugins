# Forgejo, Gitea and Codeberg

Finds versions, their dates and their notes in the releases of a repository on a [Forgejo](https://forgejo.org) or [Gitea](https://about.gitea.com) server. [Codeberg](https://codeberg.org) is one of them.

## Settings

```yaml
plugins:
  forgejo:
    settings: { server: "https://git.example.org" }
    secrets: { token: /etc/belay/secrets/forgejo-token }
services:
  wiki:
    versions: { forgejo: { repo: team/wiki } }
```

| Setting | Where | Meaning | Default |
| --- | --- | --- | --- |
| `server` | plugin, or a service when it differs there | The address of the server | `https://codeberg.org` |
| `repo` | service | `owner/repository` | |
| `token` | plugin, a secret | Only for private repositories. Create one on the server under *Settings, Applications* with the right to read repositories | none |

The token belongs to the `server` beside it. A service that names another server does not get it.

## Good to know

- It reads the newest 30 releases. Drafts and releases marked as *pre-release* are left out, and so are tags without a plain version number, such as `nightly` or `2.0.0-rc1`.
- `v1.25.0`, `1.25.0` and `wiki-1.25.0` all count as 1.25.0.
- Tags without a release are not seen.

## Try it

```sh
belay plugin test forgejo
belay plugin run forgejo versions --set server=https://gitea.com --set repo=gitea/tea
```
