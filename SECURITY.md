# Security

**A plugin that does harm,** or a way around the limits of this registry: please use "Report a vulnerability" under the tab Security of this repository. Nobody else can read it. Say which plugin and version, and what you saw.

**A way out of the locked container, or around the gate for the web:** that is Belay itself. Please report it [there](https://github.com/joel/belay-next/security).

What happens then: a version that does harm is added to `stopped.yml` as `harmful`. Every Belay reads the list once a day, stops starting that version, and tells its owner. Nothing is deleted from anybody's server.

[What a plugin can and cannot do](https://joel.github.io/belay-next/plugins/security/) says where the limits are, and what they do not protect from.
