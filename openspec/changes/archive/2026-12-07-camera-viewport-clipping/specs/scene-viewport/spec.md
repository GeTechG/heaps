# Scene viewport delta

## ADDED Requirements

### Requirement: a clipped camera stays within its viewport
With `Camera.clipViewport` enabled, the camera SHALL render only within its configured viewport as placed by the scene's scale mode. The viewport rectangle follows scene resizing and stays fixed as the camera transforms its contents.

#### Scenario: Offset camera in a resized scene
- **GIVEN** a Resize scene with two side-by-side cameras and clipping enabled on the right camera
- **WHEN** the cameras draw content that lies inside and outside the right viewport before and after a resize
- **THEN** the right camera's content is visible inside the right viewport and clipped outside it at both sizes

#### Scenario: Mask on a clipped camera
- **WHEN** an object mask overlaps the edge of a clipped camera's viewport
- **THEN** the masked content is visible only where the mask and the viewport overlap
