# Vikunja tasks

Puts a task on your [Vikunja](https://vikunja.io) list when Belay needs you.

| Belay says | The task |
| --- | --- |
| an update waits for your decision | is made, or takes the newer version as its title |
| that version, or a later one, is installed | gets a comment and is ticked off |
| you skipped the version | gets a comment that says so and is ticked off |
| that version was refused, or came back | gets a comment and stays open |
| going back failed, or all updates stopped | a task of its own is made |
| the service is repaired after a stop | that task is ticked off |

## Settings

```yaml
# belay.yml
plugins:
  vikunja-tasks:
    settings: { server: "https://tasks.example.org", project: 3 }
    secrets: { token: /etc/belay/secrets/vikunja-token }
```

`server` is the address without `/api`. `project` is the number in the address of the project (`/projects/3`).

## The token

In Vikunja, under Settings, API Tokens, give exactly these rights (named here as the API names them: `tasks` and
`tasks_comments`). Each one is needed:

| Group | Rights |
| --- | --- |
| Tasks | read all, create, update |
| Task comments | read all, create |

Vikunja tokens cannot be limited to one project: this one can read and change every task that its user can. To keep
it small, make a Vikunja user for Belay, share one project with it (read and write), and make the token there.
Tokens expire. When it does, Belay keeps trying an event for about three days, then gives it up.

Tested with Vikunja 2.9.1. It changes tasks through `/api/v2`, which older versions may not have.

## Good to know

- It needs Belay 1.1 or newer, which knows `update.skipped` and `service.stayed`.
- One open task for each service that waits, and one for each service that needs you.
- The line "Belay belay:wiki; event:…" in the description is how the task is found again. Leave it there.
- No task is made for updates that go in by themselves, or that fail without ever having waited.
- A task for a going back that failed is yours to tick off: nothing tells the plugin that you repaired it. Only a stop of
  all updates has such an event.
- Belay says nothing when you update a service by hand or take it out of `belay.yml`. Tick the task off yourself.
- If an end reaches Vikunja before "waiting" does (Vikunja was away), the task stays open.
- A task that you ticked off gets no later comment. One that you delete can come back when Belay repeats the event.
- Moving a task to another project hides it from the plugin.
- A stop of all updates that names no service writes nothing. It does not replace `notify` of Belay.

## Try it

```sh
belay plugin test ./vikunja-tasks
```
