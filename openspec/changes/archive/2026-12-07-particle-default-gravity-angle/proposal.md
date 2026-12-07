# Proposal

## Why

A programmatically created 2D particle group with its default gravity angle can produce `NaN` positions on the first JavaScript update, leaving its particles invisible.

## What Changes

- Make new particle groups use the zero-angle gravity direction from their first update.

## Capabilities

### New Capabilities

- `h2d-particles` specifies particle motion with the default gravity angle.

### Modified Capabilities

None.

## Impact

The change affects initialization of `h2d.Particles.ParticleGroup`.
