# Keeping this registry

For the people who may merge. It is also an example for a registry of your own, because nothing here is special: the commands are the ones that everybody has.

## A proposal

1. The check runs without a key and without the right to write. It fetches the files at the commit, compares their hash, runs `belay plugin test`, and shows **what the plugin may do, and what it wants more than the version before**. Read that
   first, in the summary of the check.
2. The one who proposes must be the owner of the repository that the files come from, or somebody who published a version of this plugin before. The check says when that is not so. Ask then.
3. Read the files. Most plugins are a hundred lines. Does it do what it says? Is each host needed? Does a right come back in the address? Would you understand its errors at night?
4. When you have read exactly this version, add `review: read` to its entry before you merge. If you only looked at the check, leave it out. It then says "checked", which is the truth.
5. Merge. The list is made, signed and published by the workflow `publish`.

A name belongs to who brought it first. Choose against a name that could be taken for an official one, such as `telegram-official`.

## Something does harm

```sh
belay registry stop . NAME 1.3.0 --level harmful --why "It sends the names of all services to its author." --link https://…
```

Commit and push to `main`. Every Belay has it within a day. `withdrawn` is for versions that are only bad: they stay where they are, with a note.

## The key

The list is signed with the secret `REGISTRY_KEY` of the environment `signing`, which only `main` can use. Nobody can read it back from there. The owner keeps a second key away from GitHub. Every Belay trusts both from the start.

- **Lost?** Put the second key into the secret. Everything goes on. Make a new second key, and bring it into the next release of Belay.
- **Stolen?** The same, and quickly. Then release a Belay that does not know the stolen key any more, and say so to everybody: until they update, the thief can sign lists for them, if they can also bring them to the address of this registry.

## Every week

The workflow signs the list again, so that it does not expire. GitHub switches such plans off when nothing happens in a repository for 60 days. If that happens, press "Enable workflow". Until then an old list only takes away the
button in the page of Belay; installed plugins go on, and the command still works after a question.
