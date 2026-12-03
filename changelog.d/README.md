One fragment per pull request that changes what users install: `changelog.d/<branch-slug>.md`, the release note as its first sentence.
Front matter is optional: `bump: minor|major` (patch by default; minor for a new flowkit subcommand or skill) and `important: security|regression|data-loss|blocker`.
The release folds these into CHANGELOG.md, bumps VERSION and deletes them (docs/GUIDES/RELEASE.md).
