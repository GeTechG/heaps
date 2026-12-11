# Design

## Context

See `proposal.md` for motivation. Prelinked WebGL 2D shader support (introduced in `webgl-2d-prelinked-shaders`) currently uses `#if (sys || heaps_webgl_prelinked)` in `hxsl/SharedShader.hx`, `hxsl/Cache.hx`, and `hxsl/WebShaderLibrary.hx`, uses `#if sys` for `WebShaderLibraryBuilder`, calls `Cache.encodeOutput()` and `haxe.Json.stringify()` unconditionally in `Cache.getLinkShader()`, and declares `RuntimeShaderData.glInputNames` unconditionally. Because HashLink defines `sys`, ordinary `-hl` builds retain these fields, methods, stdlib dependencies (`haxe.crypto.Sha256`, `haxe.io.FPHelper`, `haxe.Json`), and raw shader source strings in `SharedShader.webSource`.

Meanwhile, `h2d/RenderContext.hx`, `h3d/impl/GlDriver.hx`, and `h3d/pass/OutputShader.hx` already restrict all strict browser runtime behavior to `#if (js && heaps_webgl_prelinked)`.

## Goals / Non-Goals

**Goals:**
- Remove all prelinked WebGL shader bytecode and runtime `webSource` memory retention from ordinary native/HashLink builds (`-hl` without `-D heaps_webgl_prelinked`).
- Keep offline baking on `eval` (`haxe ... --run ...`) working with no extra defines.
- Allow compiled `sys` targets (e.g. `-hl`) to opt into offline baking via `-D heaps_webgl_prelinked` without triggering any browser-only strict disables (which require `js && heaps_webgl_prelinked`).
- Keep `all.hxml` and `.serena/lsp.hxml` compiling cleanly on all targets without breaking unconditional `import hxsl.WebShaderLibrary;` in cross-target files.

**Non-Goals:**
- Changing the packed WebGL shader library format (`VERSION = 1`), key encoding, or runtime behavior on strict or ordinary WebGL browser builds.
- Changing desktop shader cache (`CacheFile` / `CacheFile2`) formats or default link shader names.

## Decisions

1. **Gate identity, output encoding, loop-unrolling override, and `glInputNames` with `#if (eval || heaps_webgl_prelinked)`**
   - In `hxsl/SharedShader.hx`: guard `webSource`, `webKey`, `webSource = src`, `getWebKey()`, `applyChanges()` re-serialization, and the optional `?unrollLoops` parameter/branch in `makeInstance()`.
   - In `hxsl/Cache.hx`: guard `encodeOutput()`, the JSON-encoded output key + `s.webKey` assignment in `getLinkShader()`, and `compileShaderStack()`. In the `#else` branch of `getLinkShader()`, compute a lossless structural in-memory lookup key (`outputKey` / `writeOutputKey` via `StringBuf`) so deeply nested `Output` constants never collide when `Std.string` truncates on JS, while preserving exact legacy `fragmentKey` linker names for `createLinkShader` when `vertexOutputName == "output.position"`.
   - In `hxsl/RuntimeShader.hx`: guard `RuntimeShaderData.glInputNames`.
   - Alternative considered: relying on `-dce full`. Rejected because Heaps and HashLink apps default to `-dce std`, and even under `-dce full`, `SharedShader.new` writes `webSource` and `Cache.getLinkShader` calls `encodeOutput` unconditionally so DCE cannot eliminate them.

2. **Gate `WebShaderLibrary` body with `#if (eval || heaps_webgl_prelinked)` and `WebShaderLibraryBuilder` with `#if (eval || (sys && heaps_webgl_prelinked))`**
   - Keeping the `WebShaderProfile` enum abstract and empty `class WebShaderLibrary` shell visible outside `#if (eval || heaps_webgl_prelinked)` keeps `all.hxml`, `.serena/lsp.hxml`, and cross-profile `import hxsl.WebShaderLibrary;` compiling cleanly while preventing half-functional `WebShaderLibrary.load()` calls (without `glInputNames` or `resolve()`) on targets that did not opt in.
   - Gating `WebShaderLibraryBuilder` with `#if (eval || (sys && heaps_webgl_prelinked))` keeps `eval` (`--run`) baking working out of the box and gives compiled `sys` targets a clean opt-in flag (`-D heaps_webgl_prelinked`).

## Risks / Trade-offs

- [Compiled `sys` bakers outside `eval` that omit `-D heaps_webgl_prelinked` fail to compile] → Documented as an intentional opt-in contract; `--run` on `eval` (the standard Heaps offline bake invocation) is unaffected, and compiled `sys` bakers pass `-D heaps_webgl_prelinked` without triggering any `js && heaps_webgl_prelinked` runtime disables.
- [Code inside `#if (eval || heaps_webgl_prelinked)` is not type-checked by default `all.hxml`] → Covered by `tests/webgl-prelinked-shaders.mjs`, which exercises `eval` baking, compiled `-hl -D heaps_webgl_prelinked` baking, ordinary `-hl` omission checks, and both strict and ordinary JS WebGL 1/2 runs.
