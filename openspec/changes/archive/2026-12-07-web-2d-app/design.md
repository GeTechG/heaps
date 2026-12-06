# Design

## Context

`hxd.App` owns the engine lifecycle. Its setup, scene switching, frame loop, and render methods reference `h3d.scene.Scene`. The 2D render context uses shared material passes and shaders, which are needed in a 2D build.

## Decisions

- Expose `hxd.App2D` as the base for the retained 2D lifecycle. A project opts in by extending it. The type boundary leaves the ordinary `hxd.App` API available in the same compilation.
- Derive `hxd.App` from `hxd.App2D` and keep the 3D scene, its event registration and lifecycle, and the 3D render call in `hxd.App`. Preserve scene registration, frame rendering, and disposal order. Sharing the lifecycle keeps both entries on the same input and engine paths.
- Build one web fixture twice with identical release flags and the entry type as the only mode switch. Compare final minified JavaScript and source-map attribution. Exercise rendering, input, resize, and WebGL restore under both entries and record draw calls and frame intervals from the same browser configuration.

## Risks and trade-offs

- A project can explicitly link 3D features, for example by adding `h2d.Scene3D`. The build check uses a 2D-only fixture to isolate the app entry as a reachability root.
- Frame interval percentiles depend on the browser and host. Record the browser environment and treat the measurements as a comparison for the fixture.
