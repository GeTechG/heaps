# webgl1-texture-allocation Specification

## Purpose

Keep ordinary textured browser scenes usable when the engine selects a WebGL 1 context.

## Requirements

### Requirement: Draw with RGBA textures on the WebGL 1 fallback

When the browser supplies a WebGL 1 context in place of WebGL 2, the engine SHALL allocate and draw with an RGBA 2D texture without a texture-related GL error.

#### Scenario: Bitmap upload

- **WHEN** the engine uploads a bitmap to an RGBA texture and draws it on the fallback context
- **THEN** the draw shows the uploaded bitmap

#### Scenario: Pixel upload

- **WHEN** the engine uploads RGBA pixels to a texture and draws it on the fallback context
- **THEN** the draw shows the uploaded pixels

#### Scenario: Mip levels

- **WHEN** the engine allocates a power-of-two RGBA texture with a full mip chain on the fallback context
- **THEN** each mip level accepts a pixel upload at its own dimensions

#### Scenario: Optional depth textures are unavailable

- **WHEN** the fallback context does not provide `WEBGL_depth_texture` and the scene draws a 2D bitmap
- **THEN** the bitmap still draws without a GL error
