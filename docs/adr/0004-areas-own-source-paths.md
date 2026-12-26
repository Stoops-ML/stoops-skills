# Areas own source paths

An Area's source paths, relative to the repo root, are recorded in the requirements README's Area table, and the drift check asks each Area a commit touches to answer for itself. Before this, any area file answered for any source change, so a change to sign-in passed with an edit to the billing requirements. A source file that no Area claims still accepts any area file, because denying it would block scaffolding and ordinary new files; review flags new unclaimed files instead.

To keep the paths current, a commit is denied when it removes the last file an Area path matches, or moves a file out of an Area to an unclaimed path, without updating the table. A file that is moved and heavily rewritten in one commit can slip past the second rule.

## Considered Options

- **Keep any area file answering**: nothing to keep current, but the check can't tell whether the right requirements were looked at.
- **Require every source file to have an Area**: closes the fallback, but refuses ordinary commits.
