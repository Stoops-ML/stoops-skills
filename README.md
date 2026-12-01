# stoops-skills

A Claude Code plugin that adds a spec-driven workflow, where the documented Requirements always match the code, on top of [mattpocock-skills](https://github.com/mattpocock/skills).

## Install

Add this repo as a marketplace, then install the plugin from it:

```
/plugin marketplace add <owner>/<repo>
/plugin install stoops-skills@stoops-skills
```

Before the repo is on GitHub, add the marketplace from a local clone instead:

```
/plugin marketplace add /path/to/stoops-skills
```

Installing stoops-skills pulls in mattpocock-skills automatically. It isn't pinned to a version, so Matt's updates keep arriving. stoops-skills is tested with mattpocock-skills 1.3.1.

mattpocock-skills comes from the official `claude-plugins-official` marketplace, which Claude Code normally adds for you. If the install warns that the dependency couldn't be installed, add that marketplace and install again:

```
/plugin marketplace add anthropics/claude-plugins-official
/plugin install stoops-skills@stoops-skills
```

The skills are `/conform` and `/whats-next`. Their full names are `/stoops-skills:conform` and `/stoops-skills:whats-next`.

### Developing the plugin

Load the plugin straight from a checkout, next to mattpocock-skills:

```
claude --plugin-dir /path/to/mattpocock-skills --plugin-dir /path/to/stoops-skills
```

If mattpocock-skills is already installed and enabled, `claude --plugin-dir /path/to/stoops-skills` is enough.
