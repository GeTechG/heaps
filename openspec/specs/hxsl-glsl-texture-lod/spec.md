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
