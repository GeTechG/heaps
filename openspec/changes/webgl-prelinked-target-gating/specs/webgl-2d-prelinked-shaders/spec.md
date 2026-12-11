# Spec Delta

## ADDED Requirements

### Requirement: Non-prelinked native builds omit WebGL prelinking support

Ordinary native builds without the prelinked WebGL build flag SHALL omit WebGL shader library baking, prelinked variant identity, output-key encoding, and prelinked input-name metadata, and SHALL NOT retain raw shader source text for prelinked hashing. Offline baking SHALL remain available on the Haxe `eval` interpreter without extra flags and on compiled `sys` targets that opt in with the prelinked WebGL build flag.

#### Scenario: Ordinary HashLink build
- **WHEN** a HashLink application is compiled without the prelinked WebGL build flag
- **THEN** the compiled bytecode excludes prelinked shader identity, SHA-256 hashing, output-key encoding, and library builder helpers, and shaders do not retain raw serialized source text for WebGL key generation

#### Scenario: Offline baking on eval
- **WHEN** an offline shader baker runs on the Haxe `eval` interpreter without extra prelinked build flags
- **THEN** it produces the deterministic prelinked shader library and resolves its variants normally

#### Scenario: Opt-in baking on a compiled sys target
- **WHEN** a compiled `sys` target such as HashLink builds an offline baker with the prelinked WebGL build flag enabled
- **THEN** it can declare variants, export the deterministic shader library, and resolve variants normally
