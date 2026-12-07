# Proposal

## Why

WebGL 1 rejects HXSL vertex shaders that sample an explicit mip level because the generated GLSL calls fragment-only extension functions. This prevents affected shaders from linking during ordinary rendering and prelinked program preparation.

## What Changes

- Emit core GLSL ES 100 vertex LOD builtins for 2D and cube textures.
- Retain the ES 100 fragment extension builtins and the ES 300 core builtin.
- Exercise vertex LOD in both browser compilation paths.

## Capabilities

### New Capabilities

- `hxsl-glsl-texture-lod` covers the GLSL ES emitted for explicit texture LOD sampling.

### Modified Capabilities

## Impact

The HXSL GLSL emitter is shared by the runtime compiler and the WebGL shader baker. The existing WebGL browser fixture covers both paths.
