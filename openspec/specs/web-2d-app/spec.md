# web-2d-app Specification

## Purpose

Give retained 2D web applications an entry point that can ship without the dormant 3D scene graph.

## Requirements

### Requirement: The 2D entry leaves the 3D scene graph unreferenced

`hxd.App2D` SHALL run a retained `h2d.Scene` without creating, registering, or rendering an implicit 3D scene.

#### Scenario: A small web release links only the 2D entry

- **WHEN** a small `hxd.App2D` application for the web builds with full dead code elimination and uses only 2D scene features
- **THEN** its JavaScript omits the 3D scene graph, camera, lights, and 3D render passes while retaining shared rendering infrastructure

### Requirement: The 2D entry uses the normal 2D lifecycle

The 2D scene of `hxd.App2D` SHALL use the same startup, input, update, resize, rendering, and disposal lifecycle as the 2D scene of `hxd.App`.

#### Scenario: Multiple 2D viewports

- **WHEN** the same layered scene with multiple 2D viewports runs under either entry and its window is resized
- **THEN** it draws the same pixels in the same order and delivers pointer events to the same targets

#### Scenario: WebGL is restored

- **WHEN** the WebGL context is lost and restored during 2D rendering
- **THEN** the 2D entry resumes rendering with recovered buffers, textures, render targets, and shaders

### Requirement: The ordinary entry supports both scenes

`hxd.App` SHALL preserve its existing 2D and 3D scene APIs and render its 3D scene before its 2D scene.

#### Scenario: An existing subclass uses both scenes

- **WHEN** a subclass of `hxd.App` uses its 3D scene and a 2D overlay
- **THEN** both scenes are available during initialization and the overlay draws after the 3D scene
