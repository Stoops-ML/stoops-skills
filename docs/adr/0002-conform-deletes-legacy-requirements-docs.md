# Conform deletes legacy requirements docs

Once every Area is reviewed, `/conform` deletes the repo's legacy requirements docs, with the user's explicit approval. Requirements then become the only description of what the system does. Two things keep the trace intact without the files. First, every `Source:` drawn from a doc is pinned to the commit it was read at (`<path> @ <sha>`), so `git show` still recovers the text. Second, Legacy IDs stay on the requirements as aliases. Before anything is deleted, each section no requirement covers becomes an ADR, a `proposed` requirement, or an explicit discard, so nothing is lost silently. The docs go because they describe behaviour nobody maintains anymore, and leaving them beside the Requirements invites a reader or an agent to trust the wrong one.

## Considered Options

- **Keep the docs**: the trace stays a plain file path, but two descriptions of the system then sit side by side, one of them stale.
- **Archive them to another path**: the stale text stays readable in the tree, so the risk of trusting it remains. It also means rewriting every `Source:` to the new path, which breaks the append-only rule anyway.
- **Delete with bare `Source:` paths**: every link drawn from a doc would point at nothing, and no check would notice.

## Consequences

- Appending ` @ <sha>` to an existing bare doc `Source:` is the one allowed edit to that append-only attribute. The v4→v5 upgrade relies on it.
- The user can decline and keep the docs (`kept`). Conform only deletes after an explicit yes.
