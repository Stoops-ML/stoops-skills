# 08: Installed text and format version

**What to build:** The text `/conform` installs describes a monorepo, so that Matt's skills write Specs, tickets, blockers and requirements where the board and the checks look for them. See `.scratch/monorepo/spec.md`.

**Blocked by:** 03, 06, 07

**Status:** ready-for-agent

- [ ] Requirements first: no change, since this repo has no Requirements files
- [ ] The installed instructions say a Feature confined to one Component keeps its Spec, tickets and stories file there, and a cross-Component one at the root
- [ ] They give the one written form of a blocker in another Feature
- [ ] They say which Component's Requirements behaviour goes in, including behaviour that spans Components
- [ ] The README template has a root form, with the format, conventions and version marker, and a Component form holding only the Area table
- [ ] The coding standards text matches
- [ ] The format version goes up, with fixtures of the previous version kept for the templates suite
- [ ] A re-run upgrades a root-only install to the new text (checked by the conform re-run trial script)
- [ ] The glossary's Stories file entry agrees
- [ ] `bash tests/all.sh --since <base>` passes
