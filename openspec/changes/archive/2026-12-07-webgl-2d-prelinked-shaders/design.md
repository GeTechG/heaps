# Design

## Context

`OutputShader.compileShaders` applies specialization and prepends the output stage for both retained draws and fullscreen effects. `GlDriver.selectShader` accepts GLSL in `RuntimeShaderData.code` and still constructs a GLSL emitter for compilation and attribute lookup. The desktop cache baker targets platform-specific formats and uses system file APIs.

## Goals / Non-Goals

The library covers finite retained 2D shader variants, including fullscreen effects used by 2D filters. The driver still compiles, links, and locates bindings on each WebGL context. The scope ends at the Heaps bake and load APIs and their browser fixture.

## Decisions

- Put the library contract and its offline bake entry in `hxsl/WebShaderLibrary.hx`. Reuse the HXSL compiler for declared stacks on the host. Keep offline entry points out of strict browser builds and keep the desktop cache format independent.
- Derive lookup from the ordered shader identities, priorities, and resolved specialization bits after resetting channel allocation. Include the generated pass output, vertex output, link mode, and GLSL ES 100 or 300 profile. The real base shader contributes its state through the same specialization mechanism as other stages. Use source content for shader identity and symbolic paths for globals so separate processes can agree without sharing allocation order.
- Export both GLSL stages with one emitter per pair. Store driver input names alongside the logical vertex inputs in `RuntimeShaderData`. Reconstruct the regular stage bindings for globals, parameters, samplers, buffers, and inputs. Intern driver programs by GLSL and driver-visible layout while keeping the parameter sources associated with each variant. In particular, the lookup key for a declaration does not depend on runtime numeric shader ids, global ids, or uniform values.
- Add a browser build define for strict lookup. Keep specialization tokens available for the 2D renderer's existing batch checks. Arrange the strict entry points so the Eval and link pipeline and GLSL emitter are absent from the release build. The ordinary build remains the route for projects with unbounded variants or shader source changes at runtime.
- Use one driver program creation path for selection and explicit preparation. It caches per context and allows preparation before the draw loop begins. The initial API can synchronously finish GL work at a caller-chosen loading point, including on devices without `KHR_parallel_shader_compile`. Measure remaining first draw cost separately from the driver's compile and link calls.

## Risks / Trade-offs

- A project needs to declare every reachable specialization, including late scenes, filter passes, and programmatically generated finite stacks. An instrumented run can help discover examples. The manifest and missing-variant diagnostics make coverage explicit.
- An asset built from changed shader source, output rules, or incompatible metadata needs a new bake. A versioned format plus exact lookup prevents stale variants from silently being used. Compare the complete deployed size because a large program set can outweigh the compiler bytes removed.
- The driver may defer some work until a draw. Measure cold and prepared runs on fresh browser contexts and keep timing results separate from pixel readback. Rebuild program handles after context restoration from the retained library.

## Migration Plan

Bake and install the library before first draw, then enable the strict build define. Keep the ordinary dynamic build available for projects that cannot enumerate their shader variants.
