# 06: README and an end-to-end trial

Status: ready-for-agent
Blocked by: 02, 03, 04, 05

## What to build

The README describes the feature, and one trial runs it from start to finish:

- **"Conforming an existing repo"** gains a step for retiring legacy requirements docs. It says when the step is offered, that it waits for an explicit yes, and that it can be declined.
- **"Along the way"** notes that `Source:` entries drawn from a doc are pinned to a commit.
- **The README's line that `Source:` "never points at a file that isn't kept"** is updated to cover pinned doc paths.
- **A full trial** in a fresh `--legacy` scratch repo runs: install, every Area drafted and reviewed, the retire step with the coverage pass, then `/whats-next` before and after the retire.
- **Then** the plugin version is bumped to 0.4.0 in its own commit.

## Acceptance criteria

- [ ] The README has the new step, the pinned `Source:` note and the corrected `Source:` line. `bash tests/templates.test.sh` passes; the wording is checked manually.
- [ ] Full trial:
  - `conform-trial-check.sh --legacy` passes after the install;
  - `conform-rerun-check.sh <repo> <before> retire` passes after the retire step;
  - `/whats-next` recommends `/conform` between the last Area and the retire, and doesn't after (manual).
- [ ] `bash tests/all.sh` passes.
- [ ] The plugin version is 0.4.0, in a commit touching only `plugin.json`.
