# Proposal

## Why

Heaps currently specializes, links, optimizes, and emits 2D shaders in the browser, even when an application knows its complete set of variants at export time. Prelinking GLSL can reduce the code shipped with a finite 2D application and move part of the first-use work to export time.

## What Changes

- Add an offline API to declare and bake 2D WebGL programs with the bindings needed by the ordinary renderer.
- Add an opt-in strict browser build that resolves declared variants from the baked library and diagnoses missing variants. Applications with unbounded shader stacks can use the ordinary dynamic build.
- Let applications prepare baked programs during loading and prepare them again after WebGL context restoration.
- Measure the minified JavaScript and program data together, and compare first-use cost, draw calls, shader switches, and frame times.

## Capabilities

### New Capabilities

- `webgl-2d-prelinked-shaders` covers offline declarations, strict runtime lookup, and WebGL program preparation for retained 2D rendering.

### Modified Capabilities

None.

## Impact

The change touches the HXSL cache and stage metadata, the 2D output selection path, and the WebGL driver. The engine fixture covers the exporter and browser consumer in this repository. Sprout export integration is tracked separately in SPR-848.
