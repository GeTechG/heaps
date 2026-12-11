# Proposal

## Why

Ordinary HashLink (`-hl`) builds without `-D heaps_webgl_prelinked` currently compile and retain WebGL prelinking identity, hashing, output-encoding, and baking helpers because `hxsl/SharedShader.hx`, `hxsl/Cache.hx`, and `hxsl/WebShaderLibrary.hx` guard them with `#if (sys || heaps_webgl_prelinked)` or leave them unguarded. Because HashLink defines `sys`, every native HashLink binary pays ~7-8 KiB of extra bytecode and retains raw serialized HXSL source strings in every `SharedShader` instance at runtime even though prelinked WebGL lookup is never used there.

## What Changes

- Gate prelinked WebGL shader identity, output encoding, loop-unrolling override, and vertex GLSL input-name metadata behind `#if (eval || heaps_webgl_prelinked)` so ordinary native/HashLink builds without `-D heaps_webgl_prelinked` omit them and keep zero runtime source retention on `SharedShader`.
- Gate `hxsl.WebShaderLibraryBuilder` behind `#if (eval || (sys && heaps_webgl_prelinked))` so offline baking continues to work on `eval` (`haxe ... --run ...`) with no extra defines, while compiled `sys` targets opt in explicitly via `-D heaps_webgl_prelinked`.
- Extend the prelinked WebGL shader test suite to verify ordinary HashLink omission and compiled `sys` opt-in baking alongside existing `eval` baking and WebGL 1/2 browser checks.

## Capabilities

### New Capabilities

### Modified Capabilities
- `webgl-2d-prelinked-shaders`: Specify that ordinary native builds without `-D heaps_webgl_prelinked` omit prelinked WebGL shader identity, baking, and output-encoding helpers, while offline baking works on `eval` without extra defines and on compiled `sys` targets when `-D heaps_webgl_prelinked` is set.

## Impact

- Affected engine files: `hxsl/SharedShader.hx`, `hxsl/Cache.hx`, `hxsl/RuntimeShader.hx`, `hxsl/WebShaderLibrary.hx`.
- Affected tests: `tests/WebGLPrelinkedShaderTest.hx`, `tests/webgl-prelinked-shaders.mjs`.
- **BREAKING** for compiled `sys` (non-`eval`) offline bakers that instantiate `WebShaderLibraryBuilder` without `-D heaps_webgl_prelinked`: they must pass `-D heaps_webgl_prelinked` (whereas `--run` on `eval` continues to work without extra defines).
