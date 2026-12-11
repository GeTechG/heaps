# webgl-2d-prelinked-shaders Specification

## Purpose

Allow retained 2D web applications to ship specialized GLSL and bindings for a finite set of shader variants and prepare those programs before drawing.

## Requirements

### Requirement: WebGL shader declarations produce a reproducible library

The offline baker SHALL produce deterministic paired GLSL stages and binding metadata for explicitly declared variants. A declaration identifies the ordered shader stack, shader specialization, base 2D shader state, pass output, and GLSL ES profile. Uniform values SHALL stay outside variant identity.

#### Scenario: Equivalent inputs in a different order

- **WHEN** the baker receives the same declarations in a different order, including a duplicate with different uniform values
- **THEN** it produces the same library with one entry for the duplicate variant

#### Scenario: Distinct specializations and output profiles

- **WHEN** declarations differ in shader implementation, stack order, priority, specialization bits, base shader state, output stage, or GLSL ES profile
- **THEN** lookup preserves the distinct variants even when some can share a driver program

### Requirement: The strict browser build resolves declared variants

An opt-in strict WebGL 2D build SHALL select declared variants without shipping HXSL evaluation, linking, splitting, dead-code elimination, or GLSL generation. An undeclared variant SHALL report the requested stack, specialization, output, and profile.

#### Scenario: Matching library installed before drawing

- **WHEN** the application draws with a declared shader variant and the matching GLSL ES profile
- **THEN** it uses the prelinked stages and the normal engine draw path

#### Scenario: Missing draw variant

- **WHEN** the application first requests an undeclared stack, specialization, output, or profile
- **THEN** it reports a diagnostic that identifies the missing declaration

#### Scenario: Open-ended shader stacks

- **WHEN** an application builds with the ordinary WebGL profile and creates shader stacks dynamically
- **THEN** those stacks compile through the normal HXSL path

### Requirement: Prelinked programs use live bindings in the normal renderer

Prelinked variants SHALL preserve the normal renderer's uniform updates, texture bindings, draw calls, and shader batching for the same scene. Variants with identical GLSL and driver bindings SHALL share a WebGL program in a context while retaining their own runtime parameter mappings.

#### Scenario: Animated material on shared programs

- **WHEN** two material instances share a program and animate their uniform values independently
- **THEN** each draw uses its own live values and bindings while keeping the program shared

#### Scenario: Particle and filter passes

- **WHEN** a retained 2D scene draws particles and filters covered by the library
- **THEN** it matches the ordinary build's pixels, draw calls, and shader switches for the same sequence

### Requirement: Prelinked programs can be prepared before drawing

The application SHALL be able to prepare the installed GLSL programs on the active WebGL context during loading. A context restoration SHALL permit those programs to be prepared again and drawn using their library data.

#### Scenario: Explicit preparation before first use

- **WHEN** the application successfully prepares a declared program before its first draw
- **THEN** the first draw reuses the compiled and linked program in that context

#### Scenario: Restored context

- **WHEN** WebGL restores a lost context and the application draws a declared variant again
- **THEN** it uses a program created in the restored context and renders with recovered bindings

### Requirement: Non-prelinked native builds omit WebGL prelinking support

Ordinary native builds without the prelinked WebGL build flag SHALL omit WebGL shader library baking, prelinked variant identity, output-key encoding, and prelinked input-name metadata, and SHALL NOT retain raw shader source text for prelinked hashing. Offline baking SHALL remain available on the Haxe `eval` interpreter without extra flags and on HashLink builds that opt in with the prelinked WebGL build flag.

#### Scenario: Ordinary HashLink build

- **WHEN** a HashLink application is compiled without the prelinked WebGL build flag
- **THEN** the compiled bytecode excludes prelinked shader identity, SHA-256 hashing, output-key encoding, and library builder helpers, and shaders do not retain raw serialized source text for WebGL key generation

#### Scenario: Offline baking on eval

- **WHEN** an offline shader baker runs on the Haxe `eval` interpreter without extra prelinked build flags
- **THEN** it produces the deterministic prelinked shader library and resolves its variants normally

#### Scenario: Opt-in baking on HashLink

- **WHEN** a HashLink offline baker is compiled with the prelinked WebGL build flag enabled
- **THEN** it compiles, exports the deterministic shader library, and resolves its declared variants normally
