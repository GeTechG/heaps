# Tasks

## 1. Offline library

- [ ] 1.1 Add a versioned library and explicit declaration API for both WebGL profiles. In the offline fixture, bake in fresh processes and compare bytes across declaration order, duplicate declarations, and different uniform values. Verify that changing the source, stack, priorities, constants, base state, output, or profile changes lookup identity.
- [ ] 1.2 Export GLSL and binding metadata together and reconstruct stage binding records from the library. Round-trip a fixture with live globals, texture samplers, and vertex inputs and check binding names and parameter indices across a different global allocation order.
- [ ] 1.3 Document the declaration and load API in its public Haxe comments. Run the fixture's documented bake command for GLSL ES 100 and 300.

## 2. Browser selection and preparation

- [ ] 2.1 Resolve shader variants through the normal 2D and fullscreen output paths. Exercise a missing and a stale declaration and assert that the diagnostic identifies the requested variant. Keep a dynamic build fixture that can select the undeclared stack.
- [ ] 2.2 Share driver programs across identical driver bindings and GLSL while preserving each variant's parameter sources. Compare sampled pixels from independently animated shader instances and textures, and assert shared program creation counts.
- [ ] 2.3 Add explicit WebGL program preparation with context-local reuse. Verify prepare, first draw, and context restoration by counting driver compile/link calls and checking restored pixels. Document the load and recovery sequence on the public API.
- [ ] 2.4 Compare app output for textured batching, stacked materials, particles, and filters in stock and strict browser builds on both profiles. Check pixel parity, draw calls, shader switches, and WebGL errors.

## 3. Release comparison

- [ ] 3.1 Run the reproducible minified A/B with identical release flags and check strict source maps for the absence of Eval, linker, splitter, DCE, and GLSL generation. Report raw and Brotli JavaScript and program data size with the deployed totals.
- [ ] 3.2 Compare dynamic, strict cold, and strict prepared runs on the same browser and profile. Record the per-program first-use timings, loading preparation time, draw calls, shader switches, and frame p95/p99. Document the runner command, browser and GPU configuration, sample size, and observed limitations with the results.

## Workflow follow-up

- Follow AGENTS.md for the cross-review, archive, exact-tree checks, and delivery.
