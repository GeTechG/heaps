# Proposal

## Why

Constructing a baked shader currently makes the HXSL live-reload code reachable even in a web game that never registers source paths. This pulls authoring code into release JavaScript.

## What Changes

- Add a build define that removes the runtime HXSL source-reload path.
- Preserve normal shader compilation, baked shader loading, and runtime shader linking under the define.
- Keep live reload available to authoring builds that register source paths.

## Capabilities

### New Capabilities

- `hxsl-source-reload` covers the release switch and runtime reloading from registered source paths.

### Modified Capabilities

## Impact

The switch applies to shader reload in `hxsl.SharedShader`. Verification covers a rendered WebGL sprite in a full-DCE JavaScript build and file watching in a local authoring build.
