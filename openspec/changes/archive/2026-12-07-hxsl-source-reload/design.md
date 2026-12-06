# Design

## Context

`SharedShader` calls its live-reload setup when constructing a baked shader. Even without registered paths, the constructor keeps the source watcher, loader and HXSL checker reachable.

## Decisions

- Use `heaps_no_shader_live_reload` as a release opt-out, consistent with the existing `heaps_no_sound_decode` define. Builds that omit the define retain the existing source-path registration behavior.
- Compile out the reload call, fields, and methods in `SharedShader`. Its constructor still accepts the module argument used by generated shader classes. The shader macro, deserializer and runtime linker continue to run in their existing contexts.
- Invalidate the most recent shader instance when a compatible edit replaces the instance cache, so drawing with the same constants uses the edited shader.
- Scope the define to built-in shader source reload. Explicit use of source utilities and tools can still make their code reachable. Audit the full-DCE JavaScript for each relevant class, including the hscript parser when the library is present.
- Render the same sprite in two release builds in Chromium and use readback to compare pixels. Exercise the local source watcher separately on the interpreter with a pinned hscript checkout.
