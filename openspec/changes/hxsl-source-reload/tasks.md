# Tasks

## 1. HXSL source reload

- [ ] 1.1 Guard the runtime reload path with the release define. Verify both profiles with `HxslSourceReloadTest` and verify macro-time imports with `HxslMacroCheckTest` under the define.
- [ ] 1.2 Use `HxslSourceReloadTest` to compare full-DCE release JavaScript size, retained source files and rendered pixels in Chromium. Exercise a real source edit with hscript on the interpreter, with and without the define.
- [ ] 1.3 Check the documented build behavior in the HXSL source reload spec using `openspec validate hxsl-source-reload --strict`.
