# Syncing from box-plugin

This repo is the box plugin listed in the Claude plugin directory. The directory rescans this repo on every commit to `main`, so it changes rarely and only through a PR.

The box skill (`skills/box/SKILL.md`) and the MCP config (`.mcp.json`) come from the marketplace plugin, [`claude-code/` in simular-ai/box-plugin](https://github.com/simular-ai/box-plugin/tree/main/claude-code), with directory-only edits kept in `sync/directory.patch`:

- no "unless the user names that file" exception for secrets when moving files;
- no Chrome sign-in import hint: the user signs in themselves in the box's live view.

## Before a resubmission

1. `sync/sync.sh` (or `sync/sync.sh <box-plugin ref>`) writes the synced files into the working tree. It never commits.
2. Move the other `@simular-ai/box@X.Y.Z` pins in this repo (README.md) to the version the script prints, and bump `version` in `.claude-plugin/plugin.json`.
3. Read `git diff`, then open a PR. CI checks the plugin, the pins and the sync.

## When the patch no longer applies

Upstream changed text next to a directory-only edit. Run `sync/sync.sh --check` to see the failure, take the upstream file, make the directory-only edits in `skills/box/SKILL.md` by hand, then run `sync/sync.sh --make-patch` to rewrite `sync/directory.patch`. `sync/sync.sh --check` should then report "In sync". Commit both files in one PR.

## Drift check

CI runs `sync/sync.sh --check` on every PR, on pushes to `main` and every Monday. It only warns: drift is expected between resubmissions, and nothing here changes until someone runs the sync by hand.
