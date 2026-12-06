## ADDED Requirements

### Requirement: WebGL context loss permits restoration
A WebGL canvas owned by Heaps SHALL allow the browser to restore its context after context loss.

#### Scenario: Browser reports context loss
- **WHEN** the browser delivers `webglcontextlost` to the canvas
- **THEN** the event's default action is prevented so the browser can restore the context

### Requirement: A restored WebGL context resumes rendering
When the browser restores a running application's WebGL context, Heaps SHALL recover rendering resources before the next frame.

#### Scenario: Textured drawing through a render target
- **GIVEN** the app draws a retained texture through a render target before losing the context
- **WHEN** the browser restores the context
- **THEN** the same draw produces the same pixels without WebGL errors

### Requirement: A restored WebGL context notifies the app
Heaps SHALL call the running app's context-lost hook once for each WebGL context restoration.

#### Scenario: First recovered frame
- **WHEN** the browser restores the app's WebGL context
- **THEN** the app receives the hook before the first recovered frame
