# Design

## Context

The camera viewport is expressed in the parent view, while object masks use the current object's scene coordinates. Camera entry currently projects both through the camera transform. Camera exit and render-target switches must restore the appropriate scissor.

## Decisions

- Project the viewport before activating the camera transform. Round shared edges to the same pixel on odd-sized targets. Keep that scissor in target pixels for the duration of the camera pass.
- Combine object and viewport scissors on the same target. Keep object render zones in their existing coordinate space for masks and input.
- Suspend the camera scissor while drawing into another target and restore it on return. Restore the previous render zone when the camera pass ends.

## Risks

- A leaked scissor can clip another camera or target. The regression checks the rectangle installed for each pass and the scissor restored after nested clipping and camera exit.
