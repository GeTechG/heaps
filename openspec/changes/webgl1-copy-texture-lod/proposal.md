# Proposal

## Why

The Copy pass used by Glow requires explicit fragment LOD even for single-level textures. WebGL 1 rejects the shader unless the application manually activates an optional extension, which also breaks strict shader preparation.

## What Changes

- Enable fragment LOD on WebGL 1 at context initialization and restoration when the extension is available.
- Allow ordinary single-level copies to draw and prepare in strict builds without the extension.
- Preserve explicit LOD for copies that use mip levels on capable contexts.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `hxsl-glsl-texture-lod` covers WebGL 1 extension activation and the Copy pass's single-level and mipmapped behavior.

## Impact

The WebGL driver, fullscreen Copy shader, and WebGL prelinked browser tests change. Strict libraries declaring mipmapped or explicitly selected source mip copies bake the explicit Copy specialization.
