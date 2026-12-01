# 01: Plugin skeleton and single-plugin marketplace

**What to build:** This repo becomes an installable Claude Code plugin, `stoops-skills`, and also its own single-plugin marketplace. A user can add the marketplace from a local path, run `/plugin install stoops-skills@stoops-skills`, and get mattpocock-skills pulled in automatically. A developer can also load the plugin with `claude --plugin-dir`. Two placeholder skills, `conform` and `whats-next`, are invocable as `/conform` and `/whats-next`; their behaviour comes in later tickets. The README gets its Install section.

Spec: `.scratch/spec-driven-workflow/spec.md` (Plugin and packaging; User guide § Install; user stories 1–6).

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] The plugin manifest names the plugin `stoops-skills`, has a semver plugin version, and declares `mattpocock-skills@claude-plugins-official` as an unversioned dependency
- [ ] The marketplace manifest lists the one plugin and sets `allowCrossMarketplaceDependenciesOn: ["claude-plugins-official"]`
- [ ] Adding the marketplace from a local path and installing `stoops-skills@stoops-skills` in a fresh Claude Code session succeeds, and mattpocock-skills ends up installed too
- [ ] `claude --plugin-dir <this repo>` loads the plugin
- [ ] `/conform` and `/whats-next` both resolve, and so do `/stoops-skills:conform` and `/stoops-skills:whats-next`, with no clash with Matt's skills
- [ ] The README has the Install section: marketplace add in GitHub `<owner>/<repo>` form and local-path form, the install command, `--plugin-dir` for development, a note that mattpocock-skills is pulled in automatically, and "tested with mattpocock-skills 1.3.1"
