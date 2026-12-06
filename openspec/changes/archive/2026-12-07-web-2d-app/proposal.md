# Proposal

## Why

`hxd.App` constructs a 3D scene and renders it every frame, even when the application draws exclusively in 2D. That makes the 3D scene graph reachable in small web builds.

## What Changes

- Add `hxd.App2D` as an opt-in entry point for applications using the retained 2D scene.
- Share startup, 2D rendering, input, and engine lifecycle between the two entries.
- Compare matching web builds and check 2D behavior across both entries.

## Capabilities

### New Capabilities

- `web-2d-app` covers the 2D entry point and its web build boundary.

### Modified Capabilities

## Impact

The new entry point uses the current engine, driver, and 2D scene. Existing `hxd.App` subclasses continue to use the same scenes and lifecycle hooks.
