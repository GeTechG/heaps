# Proposal

## Why

An offset 2D camera can lose its entire view when viewport clipping is enabled. The scissor must cover the same region of the target as the camera's viewport.

## What Changes

- Keep a clipped camera's scissor aligned with its viewport, including after a scene resize.
- Cover rendering inside and outside an offset viewport with a two-camera regression.

## Capabilities

### Modified Capabilities

- `scene-viewport`: Define where each camera can render when viewport clipping is enabled.

## Impact

The change affects camera scissor setup in `h2d.Camera` and `h2d.RenderContext`, with regression coverage in `tests/SceneViewportTest.hx`.
