## Why

The JavaScript driver falls back to WebGL 1 when it cannot acquire WebGL 2. Texture allocation still calls a WebGL 2-only entry point, which stops ordinary textured scenes before their first frame.

## What Changes

- Allocate and upload 2D textures using the selected context's texture API.
- Exercise the fallback and the ordinary WebGL 2 path with a regression test.

## Capabilities

### New Capabilities

- `webgl1-texture-allocation` covers texture allocation and upload on the browser's WebGL 1 fallback.

### Modified Capabilities

## Impact

`h3d.impl.GlDriver` on JavaScript and its texture allocation regression test.
