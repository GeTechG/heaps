# Design

## Context

Ordinary shader compilation and strict preparation both use the current WebGL context. Extension activation is per context and must happen before the application recovery callback can prepare programs again.

## Decisions

- Enable the WebGL 1 fragment LOD extension in the driver's shared extension initialization. This covers normal draws, preparation before the first frame, and restored contexts. WebGL 2 has core fragment LOD.
- Make the Copy shader's default specialization use regular sampling. Select explicit LOD at the shared render entry point for sources with multiple levels. Level zero is the only selectable level on a single-level source. This covers direct pass rendering and copies made through the target helpers. A single-level texture has only its base image, so the default Copy can use portable sampling. Separate specializations let the baker emit only the programs declared for a target.
- Keep the driver's existing source base-level handling. The explicit Copy continues to sample level zero relative to that base.

## Migration

Rebake strict libraries that include Copy. Bake the default Copy for the single-level path. For capable targets, set `copy.shader.explicitLod = true` before declaring copies that use mipmapped sources with multiple levels.
