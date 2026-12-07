# Design

## Context

`GlslOut` selects texture builtins from the target profile and sampler type. It also knows the stage of the shader being compiled. The WebGL driver and offline baker both use this emitter.

## Goals

Select the correct ES 100 LOD builtin at emission time and verify that the resulting vertex shader links through either WebGL compilation path.

## Decisions

- Use the emitter's existing stage flag inside the ES 100 LOD cases so the driver and baker produce the same source.
- Extend the existing browser fixture with a vertex LOD program that samples both sampler types. Draw it with WebGL 1 and WebGL 2 through the ordinary and prelinked paths. Check the fragment LOD source separately to keep the vertex linking check independent of extension availability.

## Verification

The browser runner checks that no code enables the LOD extension during the vertex regression. The ES 100 fragment source check verifies both extension builtins and the directive. The ES 300 source check verifies core builtin calls.
