# scene-viewport Specification

## Purpose
`h2d.Scene` places its viewport in the window once: what is drawn and where the pointer is read agree.

## Requirements

### Requirement: drawing and input share one viewport placement
For `LetterBox` and `Fixed`, `h2d.Scene.checkResize` SHALL place the viewport once per axis, and `offsetX` / `offsetY` SHALL equal the window-pixel position of the scene origin given by `viewportX` / `viewportY`: `offsetX = (viewportX + 1) * engine.width / 2`, and the same for Y. `offsetX` / `offsetY` convert window coordinates to scene coordinates and back; `viewportX` / `viewportY` are the transform the scene is drawn with, which the render zone of `Camera.clipViewport` also follows.

#### Scenario: Pointer over the first drawn scene pixel
- **WHEN** the viewport is centered and the pointer is on the window pixel where the scene origin is drawn
- **THEN** `Camera.screenToCamera` maps it to scene coordinate 0 on that axis

### Requirement: a centered viewport stays on the window pixel grid
For `LetterBox` and `Fixed` with `Center` alignment, the margin before the viewport SHALL be half the free space rounded down to a whole scene pixel, i.e. `floor((engine.width - width * zoom) / (2 * zoom)) * zoom` window pixels (the same for Y), so that scene pixels stay on the window pixel grid for an integer zoom.

#### Scenario: Centered with a margin that is not a whole scene pixel
- **WHEN** the scale mode is `Fixed(320, 180, 6)` with `Center` alignment and the window is 1920 x 1091
- **THEN** the scene is drawn from window Y = 0 and `offsetY` is 0

#### Scenario: Centered with a larger margin
- **WHEN** the scale mode is `Fixed(320, 180, 6)` with `Center` alignment and the window is 1920 x 1107
- **THEN** the scene is drawn from window Y = 12 and `offsetY` is 12

### Requirement: a clipped camera stays within its viewport
With `Camera.clipViewport` enabled, the camera SHALL render only within its configured viewport as placed by the scene's scale mode. The viewport rectangle follows scene resizing and stays fixed as the camera transforms its contents.

#### Scenario: Offset camera in a resized scene
- **GIVEN** a Resize scene with two side-by-side cameras and clipping enabled on the right camera
- **WHEN** the cameras draw content that lies inside and outside the right viewport before and after a resize
- **THEN** the right camera's content is visible inside the right viewport and clipped outside it at both sizes

#### Scenario: Mask on a clipped camera
- **WHEN** an object mask overlaps the edge of a clipped camera's viewport
- **THEN** the masked content is visible only where the mask and the viewport overlap
