# hxsl-glsl-texture-lod Specification

## Purpose

Keep explicit mip-level sampling in HXSL usable in WebGL shaders generated for each GLSL ES profile.

## Requirements

### Requirement: Explicit texture LOD uses stage-appropriate GLSL ES builtins

HXSL SHALL emit explicit LOD samples of 2D textures and cube maps using the builtins defined for the selected GLSL ES profile and shader stage.

#### Scenario: Vertex sampling in GLSL ES 100

- **WHEN** an HXSL vertex shader samples explicit mip levels in GLSL ES 100
- **THEN** it uses `texture2DLod` for 2D textures and `textureCubeLod` for cube maps, and WebGL 1 can link the program without enabling `EXT_shader_texture_lod` for these samples

#### Scenario: Fragment sampling in GLSL ES 100

- **WHEN** an HXSL fragment shader samples explicit mip levels in GLSL ES 100
- **THEN** it enables `GL_EXT_shader_texture_lod` in the shader source and uses `texture2DLodEXT` for 2D textures and `textureCubeLodEXT` for cube maps

#### Scenario: Sampling in GLSL ES 300

- **WHEN** an HXSL vertex or fragment shader samples explicit mip levels in GLSL ES 300
- **THEN** it uses the core `textureLod` builtin for both sampler types

### Requirement: WebGL 1 activates fragment LOD support

Heaps SHALL make explicit fragment texture LOD available automatically on every WebGL 1 context that supports `EXT_shader_texture_lod`.

#### Scenario: Initial WebGL 1 context

- **WHEN** a supported WebGL 1 context is created
- **THEN** explicit fragment LOD shaders can compile during loading and drawing without an application extension call

#### Scenario: Restored WebGL 1 context

- **WHEN** a supported WebGL 1 context is restored
- **THEN** explicit fragment LOD shaders can compile again, including during strict preparation in the recovery callback

### Requirement: Ordinary single-level copies work without optional fragment LOD

An ordinary Copy of a single-level texture SHALL render on WebGL 1 without `EXT_shader_texture_lod` and SHALL support strict shader preparation.

#### Scenario: Default Copy on a WebGL 1 device without fragment LOD support

- **WHEN** a single-level texture is copied without specifying a source mip, as in Glow
- **THEN** the copy uses the source image, including when drawn using a prelinked program prepared before drawing

#### Scenario: Default Copy after context restoration

- **WHEN** a WebGL 1 context without the extension is restored
- **THEN** the default Copy can be prepared and drawn again

### Requirement: Mipmapped copies retain explicit sampling

On contexts supporting explicit fragment LOD, the Copy pass SHALL sample mipmapped sources at the same explicit level as before, including when a source mip is selected on a driver that supports changing the base level.

#### Scenario: Copy of a mipmapped source into a smaller target

- **WHEN** a mipmapped source with distinct levels is copied into a smaller target
- **THEN** the copied texels come from the base level rather than a level selected by minification

#### Scenario: Copy with a selected source mip

- **WHEN** a copy on WebGL 2 specifies a source mip
- **THEN** the copy samples the requested level
