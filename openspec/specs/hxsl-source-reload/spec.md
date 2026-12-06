# hxsl-source-reload Specification

## Purpose

Let release builds use baked shaders without runtime HXSL authoring code while preserving source reload in authoring builds.

## Requirements

### Requirement: Build without runtime shader source reload

With `-D heaps_no_shader_live_reload`, Heaps SHALL exclude the runtime HXSL source-reload path at compile time.

#### Scenario: Baked shader in a web release

- **WHEN** a full-DCE JavaScript build renders a sprite with a baked shader and has no independent use of shader authoring code
- **THEN** its JavaScript contains no shader source loading, watching, parsing, or checking code from the reload path

#### Scenario: A source path is registered

- **WHEN** an application built with the define registers a local source path and constructs a baked shader
- **THEN** editing that shader's source file does not change the shader in use

### Requirement: Render baked shaders with the release define

With `-D heaps_no_shader_live_reload`, Heaps SHALL compile and render baked shaders through the normal runtime linker with the same output.

#### Scenario: Sprite using a shader class

- **WHEN** the same sprite and shader class are built and rendered with and without the define
- **THEN** the two renders produce identical pixels

### Requirement: Reload source in an authoring build

Without `-D heaps_no_shader_live_reload`, Heaps SHALL continue to reload compatible shader source edits on supported authoring targets.

#### Scenario: Author edits a watched shader

- **WHEN** an authoring build has hscript and registers the shader's local source path before constructing it
- **THEN** changing the shader body in that file updates the next shader instance used for rendering, including when the same constants were used before the edit
