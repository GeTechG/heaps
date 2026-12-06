# Design

## Context

The JS driver already suppresses rendering while WebGL is lost. Once the context becomes available again, the browser's GL state and resources must be recreated. The native reset path already resets driver caches and calls engine recovery, which rebuilds shared buffers and makes retained textures available for reallocation.

## Decisions

- Listen on the driver's canvas for loss and restoration. Prevent the loss event's default action and reset on restoration, when the context can accept GL operations again.
- Reuse the reset path for program, binding and framebuffer state. Restore WebGL extension state and keep desktop GL initialization under its existing native guard.
- Run the engine recovery callback after the driver reset. During recovery, skip GL deletion of handles from the lost context. The engine and app repopulate render targets and other generated content.
- Verify the normal draw path in Chromium by warming a textured scene and an offscreen target before the loss and comparing the pixels after restoration. Use the browser GL error state and the app hook count to check recovery.
