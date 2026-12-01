# 11: Plugin distribution

Type: grilling
Status: open
Blocked by: None

## Question

How is the stoops-skills plugin named, versioned and installed, so the Spec can fill in the README's Install section (left as a placeholder by "User guide outline and diagram" (10))?

- **Name**: the plugin name and its skill namespace (e.g. `stoops-skills:conform`), and whether `/conform` and `/whats-next` keep those names.
- **Install route**: a marketplace (its own, or a `.claude-plugin/marketplace.json` in this repo) vs a local path install. Note: there's no git remote yet.
- **Dependency on mattpocock-skills**: how the plugin declares it, given that "Claude Code plugin and hook mechanics" (02) found cross-marketplace dependencies need `allowCrossMarketplaceDependenciesOn`. Also, which version of Matt's skills it pins or allows.
- **Versioning**: how the plugin's version is set and bumped, and what a version bump means for repos already conformed (ties into `/conform` re-runs upgrading the conventions, from "Conform skill flow" (06)).
