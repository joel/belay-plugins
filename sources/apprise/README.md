# Apprise

Sends what Belay did through your own [Apprise API](https://github.com/caronc/apprise-api) server. Apprise passes it on to mail, chat, MQTT and a hundred others. Each message has a title that names the service, the sentence of Belay as its body, and a type that fits the news.

## What it does not do

- It does not set up Apprise. Your addresses, with their passwords, stay in Apprise; Belay never sees them.
- It does not log in. An Apprise server that asks for a password does not work.
- It does not tell `version.found` and `update.started`, which would be a lot of messages.
- It cannot send each kind of news to another place. Everything goes to the same key and tags.

## Token

There is none. But whoever knows the server and the key can send through your Apprise, and may be able to read its configuration. Keep the server at home, and choose a key that cannot be guessed.

## Settings

```yaml
# belay.yml
plugins:
  apprise:
    settings: { server: "http://192.0.2.5:8000", key: home, tags: phone }
```

| Setting | Meaning | Default |
| --- | --- | --- |
| `server` | The address of the Apprise API. `http://` works for an address at home | |
| `key` | The configuration key under which Apprise has your addresses | |
| `tags` | Only the addresses with one of these tags, separated by commas. `all` means every address | none |

**Tags matter.** Without `tags`, Apprise sends only to the addresses that have no tag. When all of yours have one, set `tags: all`.

## The messages

| Event | Title starts with | Type |
| --- | --- | --- |
| `update.waiting` | An update waits for you | info |
| `update.installed` | Updated | success |
| `update.refused` | Not updated | warning |
| `update.caught` | Update taken back | warning |
| `service.adopted` | Looked after from now on | success |
| `service.went_back` | Back to the version before | info |
| `service.stayed` | Could not go back | failure |
| `service.not_adopted` | Not looked after, it runs as before | warning |
| `drill.passed` | Fire drill passed | success |
| `drill.failed` | Fire drill failed | warning |
| `look.failing` | Cannot find out the versions | warning |
| `warning.found` | A warning: a known security hole, or the last day of a version | warning |
| `plugin.stopped` | A plugin was taken out of use | warning |
| `updates.halted` | All updates are stopped | failure |
| `updates.resumed` | Updates go on | success |

A title reads like this: `Belay: Update taken back: recipes`.

## When something goes wrong

- **One address fails.** Apprise answers that not all got the message, and does not say which. The plugin does not try again, because the others would get it twice. The message is then lost for the failed address. Keep [Belay's own notifications](https://github.com/joel/belay-next/blob/main/docs/guide/messages.md) for what you must not miss.
- **Apprise does not answer.** Belay tries again for three days. A server that was only slow can get a message twice.

## Try it

This sends a real message:

```sh
belay plugin test apprise
belay plugin run apprise event --set server=http://192.0.2.5:8000 --set key=home --event update.caught --text "Only a test"
```
