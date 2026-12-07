# Texture LOD delta

## ADDED Requirements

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
