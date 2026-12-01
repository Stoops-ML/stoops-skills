# 11: Plugin distribution

Type: grilling
Status: resolved
Blocked by: None

## Question

How is the stoops-skills plugin named, versioned and installed, so the Spec can fill in the README's Install section (left as a placeholder by "User guide outline and diagram" (10))?

- **Name**: the plugin name and its skill namespace (e.g. `stoops-skills:conform`), and whether `/conform` and `/whats-next` keep those names.
- **Install route**: a marketplace (its own, or a `.claude-plugin/marketplace.json` in this repo) vs a local path install. Note: there's no git remote yet.
- **Dependency on mattpocock-skills**: how the plugin declares it, given that "Claude Code plugin and hook mechanics" (02) found cross-marketplace dependencies need `allowCrossMarketplaceDependenciesOn`. Also, which version of Matt's skills it pins or allows.
- **Versioning**: how the plugin's version is set and bumped, and what a version bump means for repos already conformed (ties into `/conform` re-runs upgrading the conventions, from "Conform skill flow" (06)).

## Answer

Settled in a grilling session on 2026-12-01. Every recommendation was accepted.

**Name.** The plugin is `stoops-skills`. Its skills keep the names `conform` and `whats-next`, so they're invoked as `/stoops-skills:conform` and `/stoops-skills:whats-next`. Neither name clashes with any of mattpocock-skills' 27 skills, so the README uses the short forms `/conform` and `/whats-next`.

**Install route.** This repo is both the plugin and its own marketplace: `.claude-plugin/marketplace.json` lists the single plugin `stoops-skills`. Install with:

1. `/plugin marketplace add <owner>/<repo>` (a local path works until a remote exists)
2. `/plugin install stoops-skills@stoops-skills`

The README's Install section shows the GitHub form with an `<owner>/<repo>` placeholder, plus the local-path form and `claude --plugin-dir <matt> --plugin-dir <ours>` for development. We don't use a separate marketplace repo while there's only one plugin.

**Dependency on mattpocock-skills.** `plugin.json` declares `"dependencies": ["mattpocock-skills@claude-plugins-official"]` with no version. `marketplace.json` lists `"allowCrossMarketplaceDependenciesOn": ["claude-plugins-official"]`, so installing stoops-skills pulls in Matt's plugin automatically. There's no version pin, because ranges resolve against `mattpocock-skills--v<x>` git tags that Matt isn't known to publish. The README states "tested with mattpocock-skills 1.3.1" instead.

**Versioning.** There are two separate versions:

- **Plugin version**: semver `version` in `plugin.json`, bumped by hand at each release. Users stay on a version until it's bumped.
- **Conventions format version**: the `vN` in the `<!-- stoops-skills:format vN -->` marker. It changes only when the installed conventions change: the `CLAUDE.md` section, the README format part, or the `CODING_STANDARDS.md` `## Requirements` section.

A conformed repo needs action only when the format version moves. Re-running `/conform` compares the repo's marker with the plugin's format version and upgrades only when the repo is behind. A plugin bump that leaves the conventions alone (skill wording, a hook fix) needs nothing from conformed repos: the hook ships inside the plugin and updates with it. A format change means at least a minor plugin bump, and the release notes tell users to re-run `/conform`.

**Amends "Conform skill flow" (06).** Where 06 says conform acts "if the plugin's version has changed" (the `CODING_STANDARDS.md` diff-and-ask), read it as "if the conventions format version has changed".
