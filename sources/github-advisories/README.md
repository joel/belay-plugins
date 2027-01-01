# GitHub security advisories

Warns about the security holes that a project has published in its own repository on GitHub, under *Security, Advisories*. Belay compares the versions with the one that runs and the one that comes next, and tells you.

## What it does not do

- It knows only what the project publishes there. An empty answer does not mean that a project is safe.
- It does not ask GitHub's reviewed advisory database, and no CVE list.
- It never updates, stops or delays anything, and it does not say whether you are affected. Belay does that.
- It does not correct careless ranges, with one exception below. Where Belay cannot read one, Belay says that it cannot tell.

## Token

None is needed. Without one GitHub allows **60 requests an hour for your whole address**, and Belay needs some of them itself, for release notes. One service costs one request a day for each 100 advisories, so a few projects with hundreds of them use up much of an hour.

With a token it is 5000. Make a *fine-grained personal access token* with **Public repositories (read-only)** and no other permission, and put it into a file.

## Settings

Nothing to write for a service that has `github:` in `belay.yml`. With a token:

```yaml
plugins:
  github-advisories:
    secrets: { token: /etc/belay/secrets/github-token }
```

| Setting | Where | Meaning | Default |
| --- | --- | --- | --- |
| `repo` | service | `owner/repository` | the `github` of the service |
| `packages` | service | The only packages that are your server. Commas between them, `*` for anything, capitals do not matter | all but the ones below |
| `other_packages` | service | Packages that are not your server | none |
| `token` | plugin, a secret | see above | none |

Some projects need a line:

```yaml
services:
  # Nextcloud publishes in a repository of its own, and its apps have version numbers of their own.
  cloud:
    warnings: { github-advisories: { repo: nextcloud/security-advisories, packages: "*Server*" } }
  # Home Assistant lists its Supervisor and its operating system beside the Core.
  home:
    warnings: { github-advisories: { other_packages: "*Supervisor, *Operating System" } }
  # No warnings for this one.
  notes:
    warnings: { github-advisories: off }
```

## What is left out, and what is changed

An advisory can name several packages. Left out are those that are clearly something else: a name with the word `android`, `ios`, `mobile`, `desktop`, `companion` or `cli` (unless the repository has that word in its name), GitHub Actions, and the Go toolchain, whose versions are not the server's. A package without a name, or with an odd one, stays. An advisory of which nothing is left is left out.

Ranges are passed on as the project wrote them. These changes keep their meaning:

- `a || b` becomes two ranges, `≤` and `≥` become `<=` and `>=`, `a through b` becomes `a - b`.
- A start such as `>= 3.7.0-ea.1` before a plain end becomes `>= 3.7.0`, because Belay 1.1.0 does not know `-ea`.
- No range at all becomes `unknown`.

One change is an interpretation, and it is the only one:

- **A start without an end**, such as `>= 12.0.0` with "patched versions: 12.0.2", gets the end `< 12.0.2`. As written, it would warn about every version to come. With several patched versions, such as `9.2.10, 9.3.4`, the highest is the end, so a patched older line can still be warned about. This trusts the project's "patched versions".

A bare version, such as `10.0.17`, is not turned into "exactly this one": the writer often means "I tested this one". From 1.1.1 on, Belay looks at the patched versions in such a case: whoever runs one as new as all of them is not meant. When one of the packages has no patched version and no end, the plugin names none at all, so that the repair of one does not hide the hole of another.

## Good to know

- Only published advisories count, not withdrawn ones. The newest 300 count, out of at most 800.
- When a page cannot be read, the whole answer is an error, and Belay keeps the last one.
- Comparisons know numbers only. `2.6.x`, `<=latest` or a list with commas for "or" give "cannot tell".

## Try it

```sh
belay plugin test github-advisories
belay plugin run github-advisories warnings --set repo=go-gitea/gitea
```
