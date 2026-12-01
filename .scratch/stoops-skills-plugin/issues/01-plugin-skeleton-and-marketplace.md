# 01: Plugin skeleton and single-plugin marketplace

**What to build:** This repo becomes an installable Claude Code plugin, `stoops-skills`, and also its own single-plugin marketplace. A user can add the marketplace from a local path, run `/plugin install stoops-skills@stoops-skills`, and get mattpocock-skills pulled in automatically. A developer can also load the plugin with `claude --plugin-dir`. Two placeholder skills, `conform` and `whats-next`, are invocable as `/conform` and `/whats-next`; their behaviour comes in later tickets. The README gets its Install section.

Spec: `.scratch/spec-driven-workflow/spec.md` (Plugin and packaging; User guide § Install; user stories 1–6).

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] The plugin manifest names the plugin `stoops-skills`, has a semver plugin version, and declares `mattpocock-skills@claude-plugins-official` as an unversioned dependency
- [x] The marketplace manifest lists the one plugin and sets `allowCrossMarketplaceDependenciesOn: ["claude-plugins-official"]`
- [x] Adding the marketplace from a local path and installing `stoops-skills@stoops-skills` in a fresh Claude Code session succeeds, and mattpocock-skills ends up installed too
- [x] `claude --plugin-dir <this repo>` loads the plugin
- [x] `/conform` and `/whats-next` both resolve, and so do `/stoops-skills:conform` and `/stoops-skills:whats-next`, with no clash with Matt's skills
- [x] The README has the Install section: marketplace add in GitHub `<owner>/<repo>` form and local-path form, the install command, `--plugin-dir` for development, a note that mattpocock-skills is pulled in automatically, and "tested with mattpocock-skills 1.3.1"

## Notes from implementation

- Checked with `claude plugin validate` and a fresh `CLAUDE_CONFIG_DIR`. The install pulls in mattpocock-skills 1.3.1 only when the `claude-plugins-official` marketplace is already added. Without it, the install completes but the plugin fails to load, so the README tells users to add that marketplace if the dependency warning appears.
- The placeholder skills set `disable-model-invocation: true` so Claude doesn't pick a do-nothing skill on its own. Tickets 05–09 should decide whether the real skills stay user-only.
- The manifest descriptions leave out the drift check until the hook ships (tickets 02–04).
- `plugin.json` has no `license`, because the repo has no LICENSE file. That only matters for a submission to the official plugin directory.
