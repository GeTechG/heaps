# Proposal

## Why

On eval, `LocalFileSystem` can fail to open an existing absolute directory when the main module lives elsewhere. The constructor tries to resolve a path composed with the main module's directory first, and eval raises an error when that composed path does not exist.

## What Changes

- Resolve an existing absolute directory directly when constructing `LocalFileSystem`.
- Add an eval regression test that opens the working directory from a main module in a different directory.

## Capabilities

### New Capabilities

- `local-filesystem` covers how `LocalFileSystem` opens a supplied filesystem root.

### Modified Capabilities

## Impact

The change affects root selection in `hxd.fs.LocalFileSystem` and adds a standalone test under `tests/`.
