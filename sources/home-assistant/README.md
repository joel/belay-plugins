# Home Assistant

Tells [Home Assistant](https://www.home-assistant.io) what Belay did: as a notification in its sidebar, or as an event for your own automations. It also reads Home Assistant's **update entities**, so that you can watch the firmware of a device, or an add-on, in Belay.

## What it does not do

- It never installs an update. It does not press the button of an update entity.
- It knows only the newest version that Home Assistant knows, not the ones in between, and of its notes only a short summary.
- It does not find the entities for you. You write one for each service.

## Token

A long-lived access token. In Home Assistant, open your profile, then *Security*, then *Long-lived access tokens*. The token can do everything that its user can, so make a user of its own.

A user without administrator rights is enough for notifications and for reading update entities. With `send: event`, Home Assistant may want the user to be an administrator.

## Settings

```yaml
plugins:
  home-assistant:
    settings: { server: "http://192.0.2.5:8123", send: notification }
    secrets: { token: /etc/belay/secrets/home-assistant-token }
services:
  router:
    title: Router
    mode: watch
    versions: { home-assistant: { entity: update.router_firmware } }
    running: { plugin: { home-assistant: { entity: update.router_firmware } } }
```

For notifications alone, leave `services` out.

| Setting | Where | Meaning | Default |
| --- | --- | --- | --- |
| `server` | plugin | The address of Home Assistant. `http://` works for an address at home | |
| `send` | plugin | `notification` or `event` | `notification` |
| `entity` | service | An update entity, as under *Developer tools*, *States* | none |
| `token` | plugin, a secret | See above | |

## Update entities

The plugin reads `installed_version` as what runs, and `latest_version` with `release_url` and `release_summary` as what is out.

A version has one to four numbers, such as `7.16.2` or `v2026.12`. Some devices and add-ons say `1.2.3-1`, `2.0.0b1` or `0x00000012`. Belay cannot compare those, and the service shows an error that names the version.

## As an event

With `send: event`, Home Assistant gets `belay_event` with `id`, `type`, `service` and `text`:

```yaml
# An automation in Home Assistant
triggers:
  - trigger: event
    event_type: belay_event
    event_data: { type: update.caught }
actions:
  - action: notify.notify
    data: { message: "{{ trigger.event.data.text }}" }
```

The types are listed in [plugin.yml](plugin.yml). Belay can send an event twice, always with the same `id`.

## Good to know

- There is one notification for each service. News about a service replaces what was there.
- While Home Assistant is down, Belay tries again for three days.

## Try it

```sh
belay plugin test home-assistant
belay plugin run home-assistant versions --set server=http://192.0.2.5:8123 --set entity=update.router_firmware --secret token=./token.txt
belay plugin run home-assistant event --set server=http://192.0.2.5:8123 --secret token=./token.txt
```
