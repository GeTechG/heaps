# Tasks

## 1. Camera viewport clipping

- [x] 1.1 Extend the viewport spec and add a two-camera regression that checks scissor placement across a resize, movement of the camera, intersecting masks, and restoration after the camera pass. Verify the spec with strict OpenSpec validation and run `SceneViewportTest` against the original implementation to reproduce the offset.
- [x] 1.2 Project the camera clip in the parent view and scope it to the camera and target. Verify with `SceneViewportTest` and the pinned `all.hxml` build.

## Workflow follow-up

- Verify, sync and archive this change in the final branch commit, then cross-review and run the repository checks on the landing tree.
