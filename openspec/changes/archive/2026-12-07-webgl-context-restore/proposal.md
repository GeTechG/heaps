# Proposal

## Why

When a browser restores a lost WebGL context, Heaps tries to draw with resources from the previous context. The first recovered frame reports GL errors and the app never receives its reset hook. [MDN WebGL context restoration](https://developer.mozilla.org/en-US/docs/Web/API/HTMLCanvasElement/webglcontextrestored_event)

## What Changes

- Allow browser context restoration and recover the driver's WebGL state and resources before drawing resumes.
- Run the engine's existing recovery sequence so the app receives its reset hook.
- Exercise a forced context loss and restoration in a browser regression test.

## Capabilities

### New Capabilities

### Modified Capabilities

- `gl-context-reset` gains WebGL recovery and restoration behavior.

## Impact

The JavaScript OpenGL driver and the browser regression fixture.
