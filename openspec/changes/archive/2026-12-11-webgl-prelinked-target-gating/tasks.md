# Tasks

## 1. Gate prelinked WebGL helpers out of non-prelinked native builds

- [x] 1.1 Narrow `#if (sys || heaps_webgl_prelinked)` to `#if (eval || heaps_webgl_prelinked)` in `hxsl/SharedShader.hx` and gate the optional `?unrollLoops` loop-unrolling override in `makeInstance` with `#if (eval || heaps_webgl_prelinked)` — checked by building a minimal HashLink app without `-D heaps_webgl_prelinked` and verifying `webSource`, `webKey`, `getWebKey`, and `Sha256` are absent from the `.hl` output and by running `tests/ShaderEvictTest.hx`.
- [x] 1.2 Gate `Cache.encodeOutput()`, the JSON-encoded output key + `s.webKey` assignment in `Cache.getLinkShader()`, and `Cache.compileShaderStack()` with `#if (eval || heaps_webgl_prelinked)` in `hxsl/Cache.hx` while using a lossless structural lookup key for in-memory caching and preserving default desktop linker names in the `#else` branch — checked by confirming `encodeOutput` and `compileShaderStack` are absent from an ordinary `-hl` build, checking nested output constants and distinct vertex outputs on ordinary JS, and running `haxe all.hxml` and `tests/ShaderEvictTest.hx`.
- [x] 1.3 Gate `RuntimeShaderData.glInputNames` in `hxsl/RuntimeShader.hx` with `#if (eval || heaps_webgl_prelinked)`, gate `WebShaderLibrary`'s implementation body with `#if (eval || heaps_webgl_prelinked)`, and gate `WebShaderLibraryBuilder` with `#if (eval || (sys && heaps_webgl_prelinked))` in `hxsl/WebShaderLibrary.hx` — checked by running `haxe all.hxml`, compiling `.serena/lsp.hxml --no-output`, and confirming `glInputNames` is absent from an ordinary `-hl` build.

## 2. Verify eval baking, HashLink opt-in baking, and browser regression checks

- [x] 2.1 Update `tests/WebGLPrelinkedShaderTest.hx` and `tests/webgl-prelinked-shaders.mjs` so the runner verifies ordinary `-hl` omission of prelinked symbols/strings, `eval` (`--run`) baking without extra defines, HashLink `-hl -D heaps_webgl_prelinked` opt-in baking (including execution and variant resolution when `hl` is available), and all WebGL 1/2 dynamic and strict browser checks — checked by running `node tests/webgl-prelinked-shaders.mjs`.
- [x] 2.2 Run the repository checks from `AGENTS.md` (`bash .github/scripts/check-commit-kinds-test.sh`, `bash .github/scripts/check-commit-kinds.sh origin/master..HEAD`, `bash openspec/check.sh`, `haxe all.hxml`) and verify all pass cleanly.

## Workflow follow-up

- Sync the delta spec to `openspec/specs/webgl-2d-prelinked-shaders/spec.md` and archive `webgl-prelinked-target-gating` as the final commit of the branch.
- Run a cross-model review of the whole branch diff and address findings until clean.
- Rebase onto current `master` if needed, re-run checks, merge into `master`, push, clean up, and mark HPS-67 done.
