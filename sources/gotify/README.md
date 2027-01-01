# Gotify

Sends what Belay did to your phone through your own [Gotify](https://gotify.net) server. It is written in plain shell with `jq`, in about twenty lines: no language is special for Belay.

## Settings

```yaml
plugins:
  gotify:
    settings: { server: "https://push.example.org", priority: 5 }
    secrets: { token: /etc/belay/secrets/gotify-token }
```

| Setting | Meaning | Default |
| --- | --- | --- |
| `server` | The address of Gotify | |
| `priority` | How loud, from 0 to 10. When all updates are stopped, it is always 10 | `5` |
| `token` | A secret: the token of an application. In Gotify, open *Apps* and create one for Belay. It can send messages and nothing else | |

The events it passes on are listed in [plugin.yml](plugin.yml). While Gotify is down, Belay tries again for three days.

## Try it

```sh
belay plugin test gotify
belay plugin run gotify event --set server=https://push.example.org --secret token=./token.txt --text "Hello from Belay"
```
