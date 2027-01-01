# Plugins for Belay

[Belay](https://github.com/joel/belay-next) keeps self-hosted services up to date, and brings the old version and its data back when an update goes wrong. Plugins teach it more: where to find versions, how to tell that a service
really works, whom to tell, and what to warn about.

**[Look around in the showroom](https://joel.github.io/belay-plugins/)**

```sh
belay plugin search notes         # or look at the page "Plugins" of your Belay
belay plugin show grafana
belay plugin add grafana
```

This repository is the registry behind it: a list of plugins, signed, with the exact files of every version. Every Belay knows its address and its key. You can have [a registry of your own](https://joel.github.io/belay-next/plugins/private/)
beside it, for plugins that are nobody else's business.

## Bring your plugin

Your plugin stays in your repository, and stays yours. Here it gets an entry: one small file for each version.

1. [Write it](https://joel.github.io/belay-next/plugins/). `belay plugin new my-idea` starts with one that works.
2. `belay plugin test my-idea` until nothing is red.
3. Push it to a public repository.
4. `belay plugin publish my-idea` checks once more what others would see, and prints a link. The link opens the change to this repository with everything filled in.
5. The checks run, and a person looks at it. After the merge it is in the showroom within some minutes.

**A new version** is the same again, from step 2. Raise `version` in `plugin.yml` first. Nothing that was published ever changes.

**What we look at:** is it useful, is it honest about what it does, does it ask for no more than it needs, and does its README say what it does not do? A plugin runs without a network, without files and without your secrets, so we do not have to
ask whether it would take over a server.

## What the labels mean

| | |
| --- | --- |
| **ours** | written by the people who make Belay |
| **read** | a person who did not write it has read exactly these files |
| **checked** | the machine ran all tests and compared the files. Nobody has read them |

There are no stars and no numbers of downloads. Belay fetches the whole list and searches it on your server, so nobody knows what you look for, and we could only guess.

## Something wrong with a plugin?

If it does harm, please write as [SECURITY.md](SECURITY.md) says. A harmful version is marked, and every Belay stops starting it within a day. For a fault, open an issue in the repository of the plugin; the showroom links to it.

## In here

| | |
| --- | --- |
| `plugins/NAME/VERSION.yml` | the entry of one version: where its files are, and their hash |
| `sources/` | the files of the plugins that are ours |
| `stopped.yml` | what must not run any more, and why |
| branch `published` | the signed list and the archives, made by a machine after each merge |
| [docs/keeping.md](docs/keeping.md) | how this registry is kept: reviews, the key, and what to do when something is wrong |
