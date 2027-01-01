# npm

Finds the version that a package on [npmjs.com](https://www.npmjs.com) has in one of its channels. npm calls a channel a *dist-tag*; most packages have `latest`, and some have `stable` or `next`.

## Settings

```yaml
services:
  some-app:
    versions: { npm: { package: some-app, channel: stable } }
```

| Setting | Meaning | Default |
| --- | --- | --- |
| `package` | The name of the package. One with an `@` needs quotes: `"@team/some-app"` | |
| `channel` | The channel | `latest` |

It talks to `registry.npmjs.org` and needs no account.

## Good to know

- It answers with one version, the newest of the channel. npm has no release notes, and the day of the release is only in a file that can be many megabytes, so both are left out. The waiting time
  counts from the day on which Belay first saw the version in any case.
- A channel that holds something like `3.0.0-beta.1` is reported as an error, because Belay compares plain numbers only.

## Try it

```sh
belay plugin test npm
belay plugin run npm versions --set package=left-pad
```
